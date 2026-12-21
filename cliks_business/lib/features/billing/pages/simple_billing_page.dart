import 'dart:math' as math;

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
            padding: EdgeInsets.fromLTRB(
              isCompact ? 14 : 20,
              isCompact ? 12 : 20,
              isCompact ? 14 : 20,
              isCompact ? 116 : 24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(state, isCompact: isCompact),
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

  Widget _buildHeader(SimpleBillingState state, {bool isCompact = false}) {
    if (_showRecordsView) {
      return SizedBox(
        width: double.infinity,
        child: Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.receiptText, size: 13, color: Color(0xFF15803D)),
                    SizedBox(width: 6),
                    Text(
                      'BILLING MODULE',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF15803D),
                        letterSpacing: 0.7,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Billing Records',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'View, search, and manage all your submitted customer bills.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
              ],
            ),
            ElevatedButton.icon(
              onPressed: () => setState(() => _showRecordsView = false),
              icon: const Icon(LucideIcons.plus, size: 15),
              label: const Text(
                'Create New Bill',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF14532D),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
      );
    }

    if (isCompact) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF14532D), Color(0xFF0F3D21)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF14532D).withValues(alpha: 0.22),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.sparkles, size: 11, color: Color(0xFFBBF7D0)),
                      SizedBox(width: 5),
                      Text(
                        'QUICK COUNTER',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                    ),
                    child: Text(
                      'Cart: ₹${_formatInr(state.grandTotal)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFBBF7D0),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Text(
              'Simple Billing',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              'Quick-pick products, enter quantities, and generate receipts in seconds.',
              style: TextStyle(
                fontSize: 11.5,
                color: Colors.white.withValues(alpha: 0.82),
              ),
            ),
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _pillActionButton(
                    icon: LucideIcons.pauseCircle,
                    label: 'Held Bills (${state.heldCarts.length})',
                    bg: const Color(0xFFFEF3C7),
                    border: const Color(0xFFFDE68A),
                    fg: const Color(0xFF92400E),
                    onTap: _openHeldBillsModal,
                  ),
                  const SizedBox(width: 8),
                  _pillActionButton(
                    icon: LucideIcons.pauseCircle,
                    label: 'Hold Cart',
                    bg: Colors.white.withValues(alpha: 0.16),
                    border: Colors.white.withValues(alpha: 0.28),
                    fg: Colors.white,
                    onTap: _openHoldCartDialog,
                  ),
                  const SizedBox(width: 8),
                  _pillActionButton(
                    icon: LucideIcons.rotateCcw,
                    label: 'Clear Cart',
                    bg: const Color(0xFFFEF2F2),
                    border: const Color(0xFFFECACA),
                    fg: const Color(0xFFDC2626),
                    onTap: _confirmAndClearCart,
                  ),
                  const SizedBox(width: 8),
                  _pillActionButton(
                    icon: LucideIcons.receiptText,
                    label: 'Past Records (${state.records.length})',
                    bg: Colors.white,
                    border: Colors.white,
                    fg: const Color(0xFF0F172A),
                    onTap: () {
                      setState(() => _showRecordsView = true);
                      ref.read(simpleBillingProvider.notifier).loadRecords();
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      child: Wrap(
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
      ),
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
            Expanded(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.user, size: 12, color: Color(0xFF64748B)),
                  SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      'CUSTOMER (OPTIONAL)',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.4),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: 6),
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
                onPressed: () =>
                    ref.read(simpleBillingProvider.notifier).addBlankCustomRow(),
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
              constraints: const BoxConstraints(maxHeight: 260),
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
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          itemCount: state.products.length,
                          separatorBuilder: (_, _) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
                          itemBuilder: (_, idx) {
                            final p = state.products[idx];
                            final priceStr = '₹${p.sellingPrice.toStringAsFixed(2)}';
                            return InkWell(
                              onTap: () {
                                final err = ref.read(simpleBillingProvider.notifier).addProductToCart(p);
                                if (err != null) {
                                  _showSnack(err, isError: true);
                                } else {
                                  _productSearchCtrl.clear();
                                  setState(() => _showProductSearchResults = false);
                                }
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 4,
                                            crossAxisAlignment: WrapCrossAlignment.center,
                                            children: [
                                              Text(
                                                p.name,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w800,
                                                  color: Color(0xFF0F172A),
                                                ),
                                              ),
                                              if (p.category.trim().isNotEmpty)
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: const Color(0xFFF1F5F9),
                                                    borderRadius: BorderRadius.circular(5),
                                                  ),
                                                  child: Text(
                                                    p.category,
                                                    style: const TextStyle(
                                                      fontSize: 10.5,
                                                      fontWeight: FontWeight.w600,
                                                      color: Color(0xFF475569),
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            'SKU: ${p.sku.isEmpty ? 'N/A' : p.sku}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          priceStr,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF0F172A),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Stock: ${p.stockQuantity}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFF15803D),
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
    final hasItems = state.cart.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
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
                    Flexible(
                      child: Text(
                        'Items in Bill (${state.cart.length})',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (state.heldCarts.isNotEmpty)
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
                      bg: hasItems ? const Color(0xFFECFDF5) : const Color(0xFFF8FAFC),
                      border: hasItems ? const Color(0xFFA7F3D0) : const Color(0xFFE2E8F0),
                      fg: hasItems ? const Color(0xFF047857) : const Color(0xFF94A3B8),
                      onTap: hasItems ? _openHoldCartDialog : () {},
                    ),
                    _pillActionButton(
                      icon: LucideIcons.trash2,
                      label: 'Clear Cart',
                      bg: hasItems ? const Color(0xFFFEF2F2) : const Color(0xFFF8FAFC),
                      border: hasItems ? const Color(0xFFFECACA) : const Color(0xFFE2E8F0),
                      fg: hasItems ? const Color(0xFFDC2626) : const Color(0xFF94A3B8),
                      onTap: hasItems ? _confirmAndClearCart : () {},
                    ),
                    if (hasItems)
                      _pillActionButton(
                        icon: LucideIcons.plus,
                        label: 'Add Row',
                        bg: Colors.white,
                        border: const Color(0xFFE2E8F0),
                        fg: const Color(0xFF0F172A),
                        onTap: () =>
                            ref.read(simpleBillingProvider.notifier).addBlankCustomRow(),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (!hasItems)
            CustomPaint(
              painter: _DashedRoundedRectPainter(
                color: const Color(0xFFCBD5E1),
                radius: 14,
              ),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 38),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const Icon(LucideIcons.shoppingBag, size: 20, color: Color(0xFF16A34A)),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Your Bill is Empty',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                    ),
                    const SizedBox(height: 6),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: const Text(
                        'Search for items above, scan a barcode using camera or scanner gun, tap a popular item, or add a custom row to begin.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: Color(0xFF64748B), height: 1.45),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      children: [
                        ElevatedButton.icon(
                          onPressed: _openBarcodeScanModal,
                          icon: const Icon(LucideIcons.camera, size: 15),
                          label: const Text(
                            'Scan Barcode',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF14532D),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () =>
                              ref.read(simpleBillingProvider.notifier).addBlankCustomRow(),
                          icon: const Icon(LucideIcons.plus, size: 15, color: Color(0xFF0F172A)),
                          label: const Text(
                            'Add Custom Item',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                          ),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.white,
                            side: const BorderSide(color: Color(0xFFE2E8F0)),
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, box) {
                final isCompactRows = box.maxWidth < 680;
                return Column(
                  children: [
                    if (!isCompactRows) ...[
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      const SizedBox(height: 10),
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
                    ],
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: state.cart.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, idx) {
                        final item = state.cart[idx];
                        return _EditableSimpleBillRow(
                          key: ValueKey('bill_row_${idx}_${item.productId ?? 'custom'}'),
                          item: item,
                          isCompact: isCompactRows,
                          onUpdateDetails: ({String? name, double? rate}) {
                            ref.read(simpleBillingProvider.notifier).updateItemDetails(
                                  idx,
                                  name: name,
                                  rate: rate,
                                );
                          },
                          onUpdateQty: (newQty) {
                            final err = ref.read(simpleBillingProvider.notifier).updateItemQty(idx, newQty);
                            if (err != null) _showSnack(err, isError: true);
                          },
                          onRemove: () => ref.read(simpleBillingProvider.notifier).removeItem(idx),
                        );
                      },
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

    final metricsSection = Wrap(
      spacing: 32,
      runSpacing: 12,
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
    );

    final saveBtn = ElevatedButton.icon(
      onPressed: (!hasItems || state.isSubmitting) ? null : _handleSaveAndPrint,
      icon: const Icon(LucideIcons.checkCircle2, size: 16),
      label: Text(
        state.isSubmitting ? 'Saving Bill...' : 'Save & Print Bill',
        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: hasItems ? Colors.white : const Color(0xFF4B7C5C),
        disabledBackgroundColor: const Color(0xFF4B7C5C),
        foregroundColor: hasItems ? const Color(0xFF14532D) : Colors.white70,
        disabledForegroundColor: Colors.white70,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF135029),
        borderRadius: BorderRadius.circular(14),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          if (box.maxWidth < 640) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                metricsSection,
                const SizedBox(height: 14),
                saveBtn,
              ],
            );
          }
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(child: metricsSection),
              const SizedBox(width: 16),
              saveBtn,
            ],
          );
        },
      ),
    );
  }

  String _formatRecordDate(SimpleBillingRecordModel r) {
    if (r.formattedDate.trim().isNotEmpty) return r.formattedDate.trim();
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final d = r.billDate.toLocal();
    final hour12 = d.hour == 0 ? 12 : (d.hour > 12 ? d.hour - 12 : d.hour);
    final ampm = d.hour >= 12 ? 'pm' : 'am';
    final min = d.minute.toString().padLeft(2, '0');
    return '${d.day} ${months[d.month - 1]} ${d.year}, ${hour12.toString().padLeft(2, '0')}:$min $ampm';
  }

  Future<void> _confirmAndDeleteRecord(SimpleBillingRecordModel r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Billing Record'),
        content: Text('Delete #${r.billNo} permanently?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626), foregroundColor: Colors.white),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      try {
        await ref.read(simpleBillingProvider.notifier).deleteRecord(r.id);
        _showSnack('Record #${r.billNo} deleted');
      } catch (e) {
        _showSnack('Failed to delete record: $e', isError: true);
      }
    }
  }

  Future<void> _confirmAndClearAllRecords() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear All Records'),
        content: const Text('Are you sure you want to clear all billing records?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626), foregroundColor: Colors.white),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      try {
        await ref.read(simpleBillingProvider.notifier).clearAllRecords();
        _showSnack('All billing records cleared');
      } catch (e) {
        _showSnack('Failed to clear records: $e', isError: true);
      }
    }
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
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final maxW = box.maxWidth;
            final cols = maxW >= 820 ? 3 : (maxW >= 520 ? 2 : 1);
            final cardWidth = cols == 1 ? maxW : (maxW - (14 * (cols - 1))) / cols;
            return Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                _kpiCard(
                  width: cardWidth,
                  label: 'TOTAL BILLS ISSUED',
                  value: '${summary.totalBills}',
                  icon: LucideIcons.receiptText,
                  iconBg: const Color(0xFFECFDF5),
                  iconColor: const Color(0xFF15803D),
                ),
                _kpiCard(
                  width: cardWidth,
                  label: 'TOTAL ITEMS SOLD',
                  value: '${summary.totalItemsSold}',
                  icon: LucideIcons.shoppingBag,
                  iconBg: const Color(0xFFEFF6FF),
                  iconColor: const Color(0xFF2563EB),
                ),
                _kpiCard(
                  width: cardWidth,
                  label: 'TOTAL BILLING REVENUE',
                  value: '₹${_formatInr(summary.totalBillingRevenue)}',
                  icon: LucideIcons.fileText,
                  iconBg: const Color(0xFFDCFCE7),
                  iconColor: const Color(0xFF15803D),
                  isHighlighted: true,
                ),
              ],
            );
          },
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
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, box) {
                  final isNarrow = box.maxWidth < 560;
                  final searchField = TextField(
                    controller: _recordsSearchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search by customer name, bill ID, or product...',
                      hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                      prefixIcon: const Icon(LucideIcons.search, size: 16, color: Color(0xFF94A3B8)),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      isDense: true,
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
                        borderSide: const BorderSide(color: Color(0xFF15803D)),
                      ),
                    ),
                  );
                  final clearBtn = InkWell(
                    onTap: filtered.isEmpty ? null : _confirmAndClearAllRecords,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFECACA)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.trash2, size: 14, color: Color(0xFFDC2626)),
                          SizedBox(width: 6),
                          Text(
                            'Clear All Records',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFDC2626)),
                          ),
                        ],
                      ),
                    ),
                  );

                  if (isNarrow) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        searchField,
                        const SizedBox(height: 10),
                        Align(alignment: Alignment.centerRight, child: clearBtn),
                      ],
                    );
                  }
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      SizedBox(width: math.min(380, box.maxWidth * 0.55), child: searchField),
                      const SizedBox(width: 12),
                      clearBtn,
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              if (state.isLoadingRecords && state.records.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 36),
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
                LayoutBuilder(
                  builder: (context, box) {
                    final tableWidth = math.max(box.maxWidth, 980.0);
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: tableWidth,
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              decoration: const BoxDecoration(
                                color: Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.vertical(top: Radius.circular(10)),
                                border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
                              ),
                              child: const Row(
                                children: [
                                  Expanded(
                                    flex: 14,
                                    child: Text('BILLING ORDER #', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.4)),
                                  ),
                                  Expanded(
                                    flex: 16,
                                    child: Text('CUSTOMER NAME', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.4)),
                                  ),
                                  Expanded(
                                    flex: 16,
                                    child: Text('DATE & TIME', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.4)),
                                  ),
                                  Expanded(
                                    flex: 24,
                                    child: Text('PRODUCTS SUMMARY', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.4)),
                                  ),
                                  Expanded(
                                    flex: 11,
                                    child: Text('TOTAL QUANTITY', textAlign: TextAlign.center, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.4)),
                                  ),
                                  Expanded(
                                    flex: 12,
                                    child: Text('GRAND TOTAL', textAlign: TextAlign.right, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.4)),
                                  ),
                                  SizedBox(
                                    width: 250,
                                    child: Text('ACTIONS', textAlign: TextAlign.center, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.4)),
                                  ),
                                ],
                              ),
                            ),
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: filtered.length,
                              separatorBuilder: (_, _) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
                              itemBuilder: (_, idx) {
                                final r = filtered[idx];
                                final dtStr = _formatRecordDate(r);
                                return Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      Expanded(
                                        flex: 14,
                                        child: Text(
                                          '#${r.billNo}',
                                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF15803D)),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 16,
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              r.customerName,
                                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                                            ),
                                            if (r.customerPhone.isNotEmpty)
                                              Text(
                                                r.customerPhone,
                                                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                              ),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        flex: 16,
                                        child: Text(
                                          dtStr,
                                          style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 24,
                                        child: r.items.isEmpty
                                            ? const Text('-', style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)))
                                            : Wrap(
                                                spacing: 6,
                                                runSpacing: 6,
                                                children: r.items
                                                    .map(
                                                      (item) => Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                        decoration: BoxDecoration(
                                                          color: const Color(0xFFF1F5F9),
                                                          borderRadius: BorderRadius.circular(6),
                                                          border: Border.all(color: const Color(0xFFE2E8F0)),
                                                        ),
                                                        child: Text(
                                                          '${item.name} (${item.qty})',
                                                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                                                        ),
                                                      ),
                                                    )
                                                    .toList(),
                                              ),
                                      ),
                                      Expanded(
                                        flex: 11,
                                        child: Text(
                                          '${r.totalQty}',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 12,
                                        child: Text(
                                          '₹${_formatInr(r.grandTotal)}',
                                          textAlign: TextAlign.right,
                                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Color(0xFF15803D)),
                                        ),
                                      ),
                                      SizedBox(
                                        width: 250,
                                        child: Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          alignment: WrapAlignment.center,
                                          crossAxisAlignment: WrapCrossAlignment.center,
                                          children: [
                                            InkWell(
                                              onTap: r.items.isEmpty
                                                  ? null
                                                  : () {
                                                      ref.read(simpleBillingProvider.notifier).reBillRecord(r);
                                                      setState(() => _showRecordsView = false);
                                                      _showSnack('Loaded #${r.billNo} into active bill');
                                                    },
                                              borderRadius: BorderRadius.circular(8),
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFF0FDF4),
                                                  borderRadius: BorderRadius.circular(8),
                                                  border: Border.all(color: const Color(0xFFBBF7D0)),
                                                ),
                                                child: const Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Icon(LucideIcons.refreshCw, size: 12, color: Color(0xFF15803D)),
                                                    SizedBox(width: 5),
                                                    Text('Re-Bill', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF15803D))),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            InkWell(
                                              onTap: () => _openReceiptPreview(r),
                                              borderRadius: BorderRadius.circular(8),
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFF0FDF4),
                                                  borderRadius: BorderRadius.circular(8),
                                                  border: Border.all(color: const Color(0xFFBBF7D0)),
                                                ),
                                                child: const Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Icon(LucideIcons.eye, size: 12, color: Color(0xFF15803D)),
                                                    SizedBox(width: 5),
                                                    Text('Details', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF15803D))),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            InkWell(
                                              onTap: () => _confirmAndDeleteRecord(r),
                                              borderRadius: BorderRadius.circular(8),
                                              child: Container(
                                                padding: const EdgeInsets.all(7),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFFEF2F2),
                                                  borderRadius: BorderRadius.circular(8),
                                                  border: Border.all(color: const Color(0xFFFECACA)),
                                                ),
                                                child: const Icon(LucideIcons.trash2, size: 13, color: Color(0xFFEF4444)),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _kpiCard({
    required double width,
    required String label,
    required String value,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    bool isHighlighted = false,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: isHighlighted ? null : Colors.white,
        gradient: isHighlighted
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFECFDF5), Color(0xFFDCFCE7)],
              )
            : null,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isHighlighted ? const Color(0xFFBBF7D0) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: isHighlighted ? const Color(0xFF15803D) : const Color(0xFF64748B),
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 14, color: iconColor),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: isHighlighted ? const Color(0xFF15803D) : const Color(0xFF0F172A),
              letterSpacing: -0.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _EditableSimpleBillRow extends StatefulWidget {
  final SimpleBillingCartItemModel item;
  final bool isCompact;
  final void Function({String? name, double? rate}) onUpdateDetails;
  final ValueChanged<int> onUpdateQty;
  final VoidCallback onRemove;

  const _EditableSimpleBillRow({
    super.key,
    required this.item,
    required this.isCompact,
    required this.onUpdateDetails,
    required this.onUpdateQty,
    required this.onRemove,
  });

  @override
  State<_EditableSimpleBillRow> createState() => _EditableSimpleBillRowState();
}

class _EditableSimpleBillRowState extends State<_EditableSimpleBillRow> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _rateCtrl;
  final FocusNode _nameFocus = FocusNode();
  final FocusNode _rateFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.item.name);
    _rateCtrl = TextEditingController(
      text: widget.item.rate == 0
          ? ''
          : (widget.item.rate % 1 == 0
              ? widget.item.rate.toStringAsFixed(0)
              : widget.item.rate.toStringAsFixed(2)),
    );
  }

  @override
  void didUpdateWidget(covariant _EditableSimpleBillRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_nameFocus.hasFocus && widget.item.name != _nameCtrl.text) {
      _nameCtrl.text = widget.item.name;
    }
    if (!_rateFocus.hasFocus) {
      final expected = widget.item.rate == 0
          ? ''
          : (widget.item.rate % 1 == 0
              ? widget.item.rate.toStringAsFixed(0)
              : widget.item.rate.toStringAsFixed(2));
      final parsedCurrent = double.tryParse(_rateCtrl.text.trim()) ?? 0.0;
      if ((parsedCurrent - widget.item.rate).abs() > 0.001) {
        _rateCtrl.text = expected;
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _rateCtrl.dispose();
    _nameFocus.dispose();
    _rateFocus.dispose();
    super.dispose();
  }

  String _formatInr(double value) {
    return '₹${value.toStringAsFixed(2)}';
  }

  Widget _buildDescriptionField() {
    return SizedBox(
      height: 40,
      child: TextField(
        controller: _nameCtrl,
        focusNode: _nameFocus,
        onChanged: (val) => widget.onUpdateDetails(name: val),
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: Color(0xFF0F172A),
        ),
        decoration: InputDecoration(
          hintText: 'Product Name (e.g. Toor Dal / Basmati Rice)',
          hintStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w400,
            color: Color(0xFF94A3B8),
          ),
          filled: true,
          fillColor: Colors.white,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
            borderSide: const BorderSide(color: Color(0xFF15803D), width: 1.4),
          ),
        ),
      ),
    );
  }

  Widget _buildRateField() {
    final unitLabel = widget.item.unit.trim().isEmpty ? 'Unit' : widget.item.unit.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 40,
          child: TextField(
            controller: _rateCtrl,
            focusNode: _rateFocus,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (val) {
              final parsed = double.tryParse(val.trim()) ?? 0.0;
              widget.onUpdateDetails(rate: parsed < 0 ? 0.0 : parsed);
            },
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
            decoration: InputDecoration(
              prefixText: '₹ ',
              prefixStyle: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF64748B),
              ),
              hintText: '0.00',
              hintStyle: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: Color(0xFF94A3B8),
              ),
              suffixIcon: const Padding(
                padding: EdgeInsets.only(right: 8),
                child: Icon(
                  LucideIcons.crown,
                  size: 14,
                  color: Color(0xFFD97706),
                ),
              ),
              suffixIconConstraints: const BoxConstraints(minWidth: 24, minHeight: 24),
              filled: true,
              fillColor: Colors.white,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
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
                borderSide: const BorderSide(color: Color(0xFF15803D), width: 1.4),
              ),
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          'per $unitLabel',
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: Color(0xFF64748B),
          ),
        ),
      ],
    );
  }

  Widget _buildStepper() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _stepBtn(
          icon: LucideIcons.minus,
          onTap: () => widget.onUpdateQty(widget.item.qty - 1),
        ),
        Container(
          width: 40,
          height: 32,
          margin: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Text(
            '${widget.item.qty}',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
          ),
        ),
        _stepBtn(
          icon: LucideIcons.plus,
          onTap: () => widget.onUpdateQty(widget.item.qty + 1),
        ),
      ],
    );
  }

  Widget _stepBtn({required IconData icon, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Icon(icon, size: 14, color: const Color(0xFF334155)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalText = _formatInr(widget.item.lineTotal);
    if (widget.isCompact) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFCFDFE),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: _buildDescriptionField()),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: widget.onRemove,
                  tooltip: 'Remove item',
                  icon: const Icon(LucideIcons.trash2, size: 17, color: Color(0xFF94A3B8)),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _buildRateField()),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _buildStepper(),
                    const SizedBox(height: 6),
                    Text(
                      totalText,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF15803D),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFCFDFE),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 5,
            child: _buildDescriptionField(),
          ),
          const SizedBox(width: 14),
          Expanded(
            flex: 3,
            child: _buildRateField(),
          ),
          const SizedBox(width: 14),
          Expanded(
            flex: 3,
            child: Center(child: _buildStepper()),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Flexible(
                  child: Text(
                    totalText,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF15803D),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: widget.onRemove,
                  borderRadius: BorderRadius.circular(8),
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(
                      LucideIcons.trash2,
                      size: 16,
                      color: Color(0xFF94A3B8),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedRoundedRectPainter extends CustomPainter {
  final Color color;
  final double radius;

  const _DashedRoundedRectPainter({
    required this.color,
    this.radius = 14,
  });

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
    const dashWidth = 6.0;
    const dashSpace = 4.0;

    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final len = math.min(dashWidth, metric.length - distance);
        canvas.drawPath(metric.extractPath(distance, distance + len), paint);
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRoundedRectPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.radius != radius;
  }
}

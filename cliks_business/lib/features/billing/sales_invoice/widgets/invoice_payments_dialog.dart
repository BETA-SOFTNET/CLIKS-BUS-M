import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/sales_invoice_models.dart';
import '../providers/sales_invoice_state_provider.dart';

class InvoicePaymentsDialog extends ConsumerStatefulWidget {
  final SalesInvoiceModel invoice;

  const InvoicePaymentsDialog({super.key, required this.invoice});

  static Future<void> show(BuildContext context, SalesInvoiceModel invoice) {
    return showDialog<void>(
      context: context,
      builder: (_) => InvoicePaymentsDialog(invoice: invoice),
    );
  }

  @override
  ConsumerState<InvoicePaymentsDialog> createState() =>
      _InvoicePaymentsDialogState();
}

class _InvoicePaymentsDialogState extends ConsumerState<InvoicePaymentsDialog> {
  final _amountCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String _mode = 'UPI';
  DateTime _paymentDate = DateTime.now();
  String? _formError;
  String? _loadError;

  static const _modes = ['Cash', 'UPI', 'Bank', 'Card', 'Cheque'];

  @override
  void initState() {
    super.initState();
    if (widget.invoice.balanceDue > 0) {
      _amountCtrl.text = widget.invoice.balanceDue.toStringAsFixed(2);
    }
    Future.microtask(_load);
  }

  Future<void> _load() async {
    try {
      await ref
          .read(salesInvoiceStateProvider.notifier)
          .loadPaymentsForInvoice(widget.invoice.id);
      if (mounted) setState(() => _loadError = null);
    } catch (e) {
      if (mounted) setState(() => _loadError = e.toString());
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _refCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitPayment(SalesInvoiceModel currentInv) async {
    final amt = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
    if (amt <= 0) {
      setState(() => _formError = 'Enter a valid payment amount greater than 0.');
      return;
    }
    if (amt > currentInv.balanceDue + 0.01 && currentInv.balanceDue > 0) {
      setState(
        () => _formError =
            'Amount cannot exceed balance due (${formatIndianCurrency(currentInv.balanceDue)}).',
      );
      return;
    }

    setState(() => _formError = null);
    try {
      await ref.read(salesInvoiceStateProvider.notifier).addInvoicePayment(
            invoice: currentInv,
            amount: amt,
            paymentMode: _mode,
            paymentDate: formatIsoDate(_paymentDate),
            referenceNo: _refCtrl.text.trim(),
            notes: _notesCtrl.text.trim(),
          );
      if (!mounted) return;
      _amountCtrl.clear();
      _refCtrl.clear();
      _notesCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Recorded ${formatIndianCurrency(amt)} payment for ${currentInv.invoiceNumber}.',
          ),
          backgroundColor: const Color(0xFF166534),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _formError = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(salesInvoiceStateProvider);
    final currentInv = state.invoices
            .where((i) => i.id == widget.invoice.id)
            .firstOrNull ??
        widget.invoice;
    final payments = state.paymentsByInvoice[currentInv.id] ?? const [];
    final isLoading = state.loadingPaymentsIds.contains(currentInv.id);
    final isSubmitting = state.busyInvoiceIds.contains(currentInv.id);

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 680),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      LucideIcons.history,
                      size: 18,
                      color: Color(0xFF047857),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Payments — ${currentInv.invoiceNumber}',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${currentInv.customerName} • Balance Due: ${formatIndianCurrency(currentInv.balanceDue)}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.refreshCw, size: 16),
                    onPressed: isLoading ? null : _load,
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.x, size: 18),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Summary Strip
                    Row(
                      children: [
                        _kpiMini(
                          'GRAND TOTAL',
                          formatIndianCurrency(currentInv.grandTotal),
                          const Color(0xFF0F172A),
                        ),
                        const SizedBox(width: 8),
                        _kpiMini(
                          'PAID',
                          formatIndianCurrency(currentInv.amountPaid),
                          const Color(0xFF15803D),
                        ),
                        const SizedBox(width: 8),
                        _kpiMini(
                          'BALANCE DUE',
                          formatIndianCurrency(currentInv.balanceDue),
                          currentInv.balanceDue > 0
                              ? const Color(0xFFDC2626)
                              : const Color(0xFF15803D),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Add Payment Section if eligible
                    if (!currentInv.isPaid && !currentInv.isCancelled) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'RECORD PAYMENT',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF334155),
                              ),
                            ),
                            const SizedBox(height: 10),
                            if (_formError != null) ...[
                              Text(
                                _formError!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFFDC2626),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _amountCtrl,
                                    keyboardType: const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    decoration: _deco('Amount (₹)'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: DropdownButtonFormField<String>(
                                    value: _mode,
                                    isExpanded: true,
                                    decoration: _deco('Mode'),
                                    items: _modes
                                        .map(
                                          (m) => DropdownMenuItem(
                                            value: m,
                                            child: Text(m),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (v) {
                                      if (v != null) setState(() => _mode = v);
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _refCtrl,
                                    decoration: _deco('Reference No. / UTR'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: InkWell(
                                    onTap: () async {
                                      final picked = await showDatePicker(
                                        context: context,
                                        initialDate: _paymentDate,
                                        firstDate: DateTime(2020),
                                        lastDate: DateTime(2100),
                                      );
                                      if (picked != null && mounted) {
                                        setState(() => _paymentDate = picked);
                                      }
                                    },
                                    child: InputDecorator(
                                      decoration: _deco('Payment Date'),
                                      child: Text(
                                        formatDateDisplay(_paymentDate),
                                        style: const TextStyle(fontSize: 13),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _notesCtrl,
                              decoration: _deco('Notes (Optional)'),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: isSubmitting
                                    ? null
                                    : () => _submitPayment(currentInv),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF047857),
                                  foregroundColor: Colors.white,
                                ),
                                icon: isSubmitting
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(LucideIcons.check, size: 15),
                                label: Text(
                                  isSubmitting
                                      ? 'Recording...'
                                      : 'Save Payment',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    const Text(
                      'PAYMENT HISTORY',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (isLoading && payments.isEmpty)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else if (_loadError != null && payments.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _loadError!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF991B1B),
                          ),
                        ),
                      )
                    else if (payments.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: const Text(
                          'No recorded payments found for this invoice.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                        ),
                      )
                    else
                      ...payments.map(
                        (p) => Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${p.paymentMode} • ${p.paymentDate.isEmpty ? '—' : p.paymentDate}',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                    if (p.referenceNo.isNotEmpty || p.notes.isNotEmpty)
                                      Text(
                                        [
                                          if (p.referenceNo.isNotEmpty) 'Ref: ${p.referenceNo}',
                                          if (p.notes.isNotEmpty) p.notes,
                                        ].join(' • '),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Text(
                                formatIndianCurrency(p.amount),
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF15803D),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kpiMini(String label, String val, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF64748B),
              ),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                val,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _deco(String label) {
    return InputDecoration(
      labelText: label,
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
    );
  }
}

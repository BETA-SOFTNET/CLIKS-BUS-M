import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/sales_invoice_models.dart';
import '../providers/sales_invoice_state_provider.dart';

export 'challan_verification_modal.dart';
export 'dispatch_challan_modal.dart';
export 'eway_bill_modal.dart';
export 'invoice_templates_dialog.dart';

export 'sales_return_dialog.dart';

/// 2. Generate GST e-Invoice Modal (`POST /compliance/einvoice/generate`)
class GenerateEInvoiceDialog extends ConsumerStatefulWidget {
  final SalesInvoiceModel? initialInvoice;

  const GenerateEInvoiceDialog({super.key, this.initialInvoice});

  static Future<void> show(
    BuildContext context, {
    SalesInvoiceModel? initialInvoice,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => GenerateEInvoiceDialog(initialInvoice: initialInvoice),
    );
  }

  @override
  ConsumerState<GenerateEInvoiceDialog> createState() =>
      _GenerateEInvoiceDialogState();
}

class _GenerateEInvoiceDialogState extends ConsumerState<GenerateEInvoiceDialog> {
  SalesInvoiceModel? _selectedInvoice;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedInvoice = widget.initialInvoice;
    Future.microtask(() {
      if (mounted) {
        ref.read(salesInvoiceStateProvider.notifier).ensureCatalogsLoaded();
      }
    });
  }

  Future<void> _submit() async {
    final inv = _selectedInvoice;
    if (inv == null) {
      setState(() => _error = 'Please select an eligible sales invoice.');
      return;
    }
    setState(() => _error = null);
    try {
      final rec = await ref
          .read(salesInvoiceStateProvider.notifier)
          .generateEInvoice(inv);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            rec.irn.isNotEmpty
                ? 'e-Invoice IRN generated: ${rec.irn}'
                : 'e-Invoice request confirmed by backend.',
          ),
          backgroundColor: const Color(0xFF166534),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(salesInvoiceStateProvider);
    final profile = state.businessProfile;
    final eligible = state.invoices
        .where((i) => !i.isCancelled && !i.hasEInvoice)
        .toList();
    if (_selectedInvoice == null && eligible.isNotEmpty) {
      _selectedInvoice = eligible.first;
    }
    final isBusy = _selectedInvoice != null &&
        state.busyInvoiceIds.contains('irn:${_selectedInvoice!.id}');

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Generate GST e-Invoice',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Authenticate B2B invoices and generate IRN & Signed QR Code via IRP',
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
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'SENDER (FROM)',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      (profile?.businessName ?? '').isNotEmpty
                          ? profile!.businessName
                          : 'Configured in Business Profile',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if ((profile?.gstin ?? '').isNotEmpty)
                      Text(
                        'GSTIN: ${profile!.gstin}',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (_error != null) ...[
                Text(
                  _error!,
                  style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12),
                ),
                const SizedBox(height: 8),
              ],
              if (eligible.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'No eligible non-IRN invoices found in the current account/branch.',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                  ),
                )
              else
                DropdownButtonFormField<String>(
                  value: eligible.any((e) => e.id == _selectedInvoice?.id)
                      ? _selectedInvoice!.id
                      : eligible.first.id,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Select Eligible Invoice *',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: eligible
                      .map(
                        (i) => DropdownMenuItem(
                          value: i.id,
                          child: Text(
                            '${i.invoiceNumber} — ${i.customerName} (${formatIndianCurrency(i.grandTotal)})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (id) {
                    setState(() {
                      _selectedInvoice =
                          eligible.where((i) => i.id == id).firstOrNull;
                    });
                  },
                ),
              if (_selectedInvoice != null) ...[
                const SizedBox(height: 10),
                Text(
                  'Buyer GSTIN: ${_selectedInvoice!.customerGstin.isEmpty ? 'Not specified' : _selectedInvoice!.customerGstin} • Subtotal ${formatIndianCurrency(_selectedInvoice!.subtotal)} • Tax ${formatIndianCurrency(_selectedInvoice!.taxTotal)}',
                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: (isBusy || eligible.isEmpty) ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6D28D9),
                    foregroundColor: Colors.white,
                  ),
                  child: Text(
                    isBusy
                        ? 'Authenticating IRN...'
                        : 'Generate / Authenticate e-Invoice',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 3. Sales Return Details Modal (`View Details` action in Sales Returns table)
class SalesReturnDetailsDialog extends StatelessWidget {
  const SalesReturnDetailsDialog({super.key, required this.ret, this.warrantyPeriod});

  final SalesReturnModel ret;
  final String? warrantyPeriod;

  static Future<void> show(BuildContext context, SalesReturnModel ret, {String? warrantyPeriod}) {
    return showDialog<void>(
      context: context,
      builder: (_) => SalesReturnDetailsDialog(ret: ret, warrantyPeriod: warrantyPeriod),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPending = ret.status.toUpperCase() == 'PENDING';
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF1F2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      LucideIcons.rotateCcw,
                      color: Color(0xFFE11D48),
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ret.returnNumber,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          ret.isWarranty ? 'Warranty Claim Details' : 'Credit Note & Customer Return Details',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.x, size: 18),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    _detailRow('Customer / Client', ret.customerName.isEmpty ? '—' : ret.customerName),
                    if (ret.isWarranty) ...[
                      _detailRow('Claim type', ret.claimLabel),
                      _detailRow('Serial / IMEI', ret.serialNumber.isEmpty ? '—' : ret.serialNumber),
                      _detailRow('Warranty period', warrantyPeriod?.isNotEmpty == true
                          ? warrantyPeriod! : ret.warrantyPeriod.isEmpty ? '—' : ret.warrantyPeriod),
                    ],
                    if (ret.refundStatus.isNotEmpty) _detailRow('Refund status', ret.refundStatus),
                    if (ret.inspectionStatus.isNotEmpty) _detailRow('Inspection', ret.inspectionStatus),
                    _detailRow(
                      'Original Invoice',
                      ret.invoiceNumber.isEmpty ? '—' : ret.invoiceNumber,
                    ),
                    _detailRow(
                      'Return Date',
                      formatDateDisplay(DateTime.tryParse(ret.returnDate)?.toLocal(), ret.returnDate),
                    ),
                    _detailRow(
                      'Refund / Credit Amount',
                      formatIndianCurrency(ret.totalAmount),
                    ),
                    _detailRow(
                      'Reason',
                      ret.reason.isEmpty ? '—' : ret.reason,
                    ),
                    if (ret.warehouseName.trim().isNotEmpty)
                      _detailRow('Assigned Warehouse', ret.warehouseName.trim()),
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Status',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isPending
                                  ? const Color(0xFFFEF3C7)
                                  : const Color(0xFFDCFCE7),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              ret.status.isEmpty ? '—' : ret.status,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: isPending
                                    ? const Color(0xFFB45309)
                                    : const Color(0xFF166534),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (ret.items.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text(
                  'RETURNED ITEMS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF475569),
                  ),
                ),
                const SizedBox(height: 8),
                ...ret.items.map(
                  (item) => Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.all(10),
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
                                item.name,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                'Qty: ${item.qty.toStringAsFixed(item.qty == item.qty.roundToDouble() ? 0 : 2)} • Rate: ${formatIndianCurrency(item.rate)}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          formatIndianCurrency(item.total),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

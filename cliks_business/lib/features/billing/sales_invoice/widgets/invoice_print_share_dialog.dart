import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/sales_invoice_models.dart';

class InvoicePrintPreviewDialog extends StatelessWidget {
  final SalesInvoiceModel invoice;
  final BusinessProfileSummary? profile;

  const InvoicePrintPreviewDialog({
    super.key,
    required this.invoice,
    this.profile,
  });

  static Future<void> show(
    BuildContext context, {
    required SalesInvoiceModel invoice,
    BusinessProfileSummary? profile,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) =>
          InvoicePrintPreviewDialog(invoice: invoice, profile: profile),
    );
  }

  Widget? _buildQrWidget() {
    final qr = (invoice.qrCode ?? '').trim();
    if (qr.isEmpty) return null;
    if (qr.startsWith('data:image/') && qr.contains('base64,')) {
      try {
        final b64 = qr.split('base64,').last.trim();
        final bytes = base64Decode(b64);
        return Image.memory(bytes, width: 88, height: 88, fit: BoxFit.contain);
      } catch (_) {}
    }
    return QrImageView(
      data: qr,
      version: QrVersions.auto,
      size: 88,
      backgroundColor: Colors.white,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sellerName = (profile?.businessName ?? '').isNotEmpty
        ? profile!.businessName
        : 'Registered Business';
    final qrWidget = _buildQrWidget();

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 720),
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
                  const Icon(LucideIcons.printer, size: 18, color: Color(0xFF0F172A)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Tax Invoice — ${invoice.invoiceNumber}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      final summary =
                          'Invoice: ${invoice.invoiceNumber}\nCustomer: ${invoice.customerName}\nDate: ${formatDateDisplay(invoice.invoiceDate, invoice.rawInvoiceDate)}\nGrand Total: ${formatIndianCurrency(invoice.grandTotal)}\nBalance Due: ${formatIndianCurrency(invoice.balanceDue)}${invoice.hasEInvoice ? '\nIRN: ${invoice.irn}' : ''}';
                      Clipboard.setData(ClipboardData(text: summary));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Invoice summary copied to clipboard.'),
                        ),
                      );
                    },
                    icon: const Icon(LucideIcons.copy, size: 14),
                    label: const Text('Copy Summary'),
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
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                sellerName,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if ((profile?.gstin ?? '').isNotEmpty)
                                Text(
                                  'GSTIN: ${profile!.gstin}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: Color(0xFF475569),
                                  ),
                                ),
                              if ((profile?.address ?? '').isNotEmpty)
                                Text(
                                  profile!.address,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        ?qrWidget,
                      ],
                    ),
                    const Divider(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'BILL TO',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              Text(
                                invoice.customerName,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (invoice.customerGstin.isNotEmpty)
                                Text(
                                  'GSTIN: ${invoice.customerGstin}',
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                              if (invoice.customerEmail.isNotEmpty)
                                Text(
                                  invoice.customerEmail,
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'Date: ${formatDateDisplay(invoice.invoiceDate, invoice.rawInvoiceDate)}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            Text(
                              'Due: ${formatDateDisplay(invoice.dueDate, invoice.rawDueDate)}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            Text(
                              'Status: ${invoice.displayStatus}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (invoice.hasEInvoice) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FDF4),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFBBF7D0)),
                        ),
                        child: Text(
                          'IRN: ${invoice.irn} • Ack: ${invoice.ackNo ?? '—'} (${invoice.ackDate ?? '—'})',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF166534),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    if (invoice.items.isNotEmpty) ...[
                      const Text(
                        'LINE ITEMS',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF475569),
                        ),
                      ),
                      const SizedBox(height: 6),
                      ...invoice.items.map(
                        (item) => Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(8),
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
                                      'HSN: ${item.hsnCode.isEmpty ? '—' : item.hsnCode} • ${item.qty} ${item.unit} × ${formatIndianCurrency(item.rate)} (GST ${item.gstRate.toStringAsFixed(0)}%)',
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
                    const Divider(height: 20),
                    _row('Subtotal', formatIndianCurrency(invoice.subtotal)),
                    _row('Tax Total (GST)', formatIndianCurrency(invoice.taxTotal)),
                    _row(
                      'Grand Total',
                      formatIndianCurrency(invoice.grandTotal),
                      bold: true,
                    ),
                    _row('Amount Paid', formatIndianCurrency(invoice.amountPaid)),
                    _row(
                      'Balance Due',
                      formatIndianCurrency(invoice.balanceDue),
                      bold: true,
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

  Widget _row(String l, String r, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            l,
            style: TextStyle(
              fontSize: bold ? 13.5 : 12,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
          Text(
            r,
            style: TextStyle(
              fontSize: bold ? 14.5 : 12,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

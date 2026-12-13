import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../data/account_provider.dart';
import '../models/sales_invoice_models.dart';
import '../providers/sales_invoice_state_provider.dart';

class InvoiceTemplateSpec {
  final String id;
  final String name;
  final String subtitle;
  final Color primaryColor;
  final Color tintColor;
  final bool boxedGrid;
  final bool segmentedHeader;

  const InvoiceTemplateSpec({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.primaryColor,
    required this.tintColor,
    this.boxedGrid = false,
    this.segmentedHeader = false,
  });
}

const List<InvoiceTemplateSpec> kInvoiceTemplates = [
  InvoiceTemplateSpec(
    id: 'premium_corporate',
    name: 'Premium Corporate',
    subtitle: 'Sleek Navy Enterprise',
    primaryColor: Color(0xFF1E3A8A),
    tintColor: Color(0xFFEFF6FF),
  ),
  InvoiceTemplateSpec(
    id: 'bold_amethyst',
    name: 'Bold Amethyst',
    subtitle: 'Creative Digital Studio',
    primaryColor: Color(0xFF9333EA),
    tintColor: Color(0xFFFAF5FF),
  ),
  InvoiceTemplateSpec(
    id: 'emerald_eco_mint',
    name: 'Emerald Eco-Mint',
    subtitle: 'Organic Minimal Luxe',
    primaryColor: Color(0xFF15803D),
    tintColor: Color(0xFFF0FDF4),
    segmentedHeader: true,
  ),
  InvoiceTemplateSpec(
    id: 'executive_standard',
    name: 'Executive Standard',
    subtitle: 'Clean Compliance',
    primaryColor: Color(0xFFDB2777),
    tintColor: Color(0xFFFDF2F8),
  ),
  InvoiceTemplateSpec(
    id: 'modern_pro',
    name: 'Modern Pro',
    subtitle: 'Minimalist Sans-Serif',
    primaryColor: Color(0xFF10B981),
    tintColor: Color(0xFFECFDF5),
  ),
  InvoiceTemplateSpec(
    id: 'master_box_grid',
    name: 'Master Box Grid',
    subtitle: 'Heavy Accounting',
    primaryColor: Color(0xFF0F172A),
    tintColor: Color(0xFFF8FAFC),
    boxedGrid: true,
  ),
  InvoiceTemplateSpec(
    id: 'classic_tax_ledger',
    name: 'Classic Tax Ledger',
    subtitle: 'Traditional Audit Grid',
    primaryColor: Color(0xFF334155),
    tintColor: Color(0xFFF1F5F9),
    boxedGrid: true,
  ),
  InvoiceTemplateSpec(
    id: 'royal_indigo',
    name: 'Royal Indigo',
    subtitle: 'Enterprise GST Format',
    primaryColor: Color(0xFF4338CA),
    tintColor: Color(0xFFEEF2FF),
  ),
  InvoiceTemplateSpec(
    id: 'amber_boutique',
    name: 'Amber Boutique',
    subtitle: 'Warm Retail Showcase',
    primaryColor: Color(0xFFD97706),
    tintColor: Color(0xFFFFFBEB),
  ),
  InvoiceTemplateSpec(
    id: 'teal_horizon',
    name: 'Teal Horizon',
    subtitle: 'Modern Logistics Print',
    primaryColor: Color(0xFF0D9488),
    tintColor: Color(0xFFF0FDFA),
    segmentedHeader: true,
  ),
  InvoiceTemplateSpec(
    id: 'monochrome_sharp',
    name: 'Monochrome Sharp',
    subtitle: 'Thermal & Laser Ready',
    primaryColor: Color(0xFF18181B),
    tintColor: Color(0xFFF4F4F5),
  ),
];

InvoiceTemplateSpec findInvoiceTemplate(String id) {
  for (final t in kInvoiceTemplates) {
    if (t.id == id || t.name.toLowerCase() == id.toLowerCase()) return t;
  }
  return kInvoiceTemplates.first;
}

String amountToIndianWords(double amount) {
  final rounded = amount.abs().round();
  if (rounded == 0) return 'RUPEES ZERO ONLY.';
  const ones = [
    '',
    'ONE',
    'TWO',
    'THREE',
    'FOUR',
    'FIVE',
    'SIX',
    'SEVEN',
    'EIGHT',
    'NINE',
    'TEN',
    'ELEVEN',
    'TWELVE',
    'THIRTEEN',
    'FOURTEEN',
    'FIFTEEN',
    'SIXTEEN',
    'SEVENTEEN',
    'EIGHTEEN',
    'NINETEEN',
  ];
  const tens = [
    '',
    '',
    'TWENTY',
    'THIRTY',
    'FORTY',
    'FIFTY',
    'SIXTY',
    'SEVENTY',
    'EIGHTY',
    'NINETY',
  ];

  String twoDigits(int n) {
    if (n < 20) return ones[n];
    final t = tens[n ~/ 10];
    final o = ones[n % 10];
    return o.isEmpty ? t : '$t $o';
  }

  String threeDigits(int n) {
    if (n < 100) return twoDigits(n);
    final h = ones[n ~/ 100];
    final rem = n % 100;
    return rem == 0 ? '$h HUNDRED' : '$h HUNDRED ${twoDigits(rem)}';
  }

  var n = rounded;
  final parts = <String>[];
  final crore = n ~/ 10000000;
  n %= 10000000;
  final lakh = n ~/ 100000;
  n %= 100000;
  final thousand = n ~/ 1000;
  n %= 1000;
  if (crore > 0) parts.add('${threeDigits(crore)} CRORE');
  if (lakh > 0) parts.add('${twoDigits(lakh)} LAKH');
  if (thousand > 0) parts.add('${twoDigits(thousand)} THOUSAND');
  if (n > 0) parts.add(threeDigits(n));
  return 'RUPEES ${parts.join(' ')} ONLY.';
}

/// Choose Invoice Template Dialog (11 unique layouts + live preview sheet).
class InvoiceTemplatesDialog extends ConsumerStatefulWidget {
  const InvoiceTemplatesDialog({super.key, this.onClose});

  final VoidCallback? onClose;

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const InvoiceTemplatesDialog(),
    );
  }

  @override
  ConsumerState<InvoiceTemplatesDialog> createState() =>
      _InvoiceTemplatesDialogState();
}

class _InvoiceTemplatesDialogState
    extends ConsumerState<InvoiceTemplatesDialog> {
  late String _selectedId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedId = ref.read(salesInvoiceStateProvider).activeTemplateId;
    Future.microtask(() {
      if (mounted) {
        ref.read(salesInvoiceStateProvider.notifier).ensureCatalogsLoaded();
      }
    });
  }

  void _close() {
    if (widget.onClose != null) {
      widget.onClose!();
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _saveTemplate() async {
    setState(() => _saving = true);
    final spec = findInvoiceTemplate(_selectedId);
    await ref
        .read(salesInvoiceStateProvider.notifier)
        .setActiveTemplate(spec.id);
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Active invoice template set to ${spec.name}.'),
        backgroundColor: const Color(0xFF0F172A),
      ),
    );
    _close();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(salesInvoiceStateProvider);
    final account = ref.watch(activeAccountProvider);
    final selectedSpec = findInvoiceTemplate(_selectedId);
    final screenW = MediaQuery.of(context).size.width;
    final isNarrow = screenW < 760;

    final rawBusiness = (state.businessProfile?.businessName ?? '').trim();
    final signatoryEntity = (rawBusiness.isNotEmpty
            ? rawBusiness
            : (account.name.trim().isNotEmpty
                ? account.name.trim()
                : 'YOUR BUSINESS'))
        .toUpperCase();

    final sampleInv = state.invoices
        .where((i) => !i.isCancelled && i.grandTotal > 0 && i.grandTotal < 1e12)
        .firstOrNull;
    final subtotal = sampleInv?.subtotal ?? 15000.0;
    final gst = sampleInv?.taxTotal ?? 2700.0;
    final total = sampleInv?.grandTotal ?? (subtotal + gst);

    final gridPane = GridView.builder(
      shrinkWrap: isNarrow,
      physics: isNarrow
          ? const NeverScrollableScrollPhysics()
          : const BouncingScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: screenW < 420 ? 1 : 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: screenW < 420 ? 2.1 : 1.18,
      ),
      itemCount: kInvoiceTemplates.length,
      itemBuilder: (context, idx) {
        final tpl = kInvoiceTemplates[idx];
        final selected = tpl.id == selectedSpec.id;
        return InkWell(
          onTap: () => setState(() => _selectedId = tpl.id),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color:
                    selected ? const Color(0xFF1E3A8A) : const Color(0xFFE2E8F0),
                width: selected ? 2 : 1,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: const Color(0xFF1E3A8A).withValues(alpha: 0.08),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Stack(
              children: [
                Column(
                  children: [
                    Expanded(child: _TemplateThumbnail(spec: tpl)),
                    const SizedBox(height: 8),
                    Text(
                      tpl.name,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tpl.subtitle,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 9.5,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
                if (selected)
                  const Positioned(
                    top: 0,
                    right: 0,
                    child: CircleAvatar(
                      radius: 10,
                      backgroundColor: Color(0xFF1E3A8A),
                      child: Icon(
                        LucideIcons.check,
                        size: 12,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );

    final previewPane = Container(
      width: double.infinity,
      padding: EdgeInsets.all(isNarrow ? 14 : 20),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Center(
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.all(isNarrow ? 16 : 22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: selectedSpec.boxedGrid
                ? Border.all(color: selectedSpec.primaryColor, width: 1.5)
                : Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Accent header bar + entity identity
              Container(
                width: double.infinity,
                height: 5,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: selectedSpec.primaryColor,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          signatoryEntity,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: selectedSpec.primaryColor,
                          ),
                        ),
                        if ((state.businessProfile?.gstin ?? '').isNotEmpty)
                          Text(
                            'GSTIN: ${state.businessProfile!.gstin}',
                            style: const TextStyle(
                              fontSize: 10,
                              color: Color(0xFF64748B),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: selectedSpec.tintColor,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      sampleInv?.invoiceNumber ?? 'TAX INVOICE',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: selectedSpec.primaryColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1, color: Color(0xFFE2E8F0)),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(
                    child: Text(
                      'Amount (Tax Excl.)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: Color(0xFF475569)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      formatIndianCurrency(subtotal, forceDecimals: true),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(
                    child: Text(
                      'Calculated GST',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: Color(0xFF475569)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      formatIndianCurrency(gst, forceDecimals: true),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Divider(height: 1, color: Color(0xFFE2E8F0)),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(
                    child: Text(
                      'Total Balance',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      formatIndianCurrency(total, forceDecimals: true),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: selectedSpec.primaryColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: selectedSpec.primaryColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    const Text(
                      'AMOUNT IN WORDS',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: Colors.white70,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      amountToIndianWords(total),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: const Text(
                  'Digital Signature',
                  style: TextStyle(fontSize: 10, color: Color(0xFF94A3B8)),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                height: 1.5,
                color: const Color(0xFF0F172A),
              ),
              const SizedBox(height: 8),
              const Text(
                'AUTHORIZED SIGNATORY',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF0F172A),
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'FOR $signatoryEntity',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 9.5,
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960, maxHeight: 740),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 14, 14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF1F2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      LucideIcons.layoutGrid,
                      size: 18,
                      color: Color(0xFFE11D48),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Choose Invoice Template',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Select the visual design for generated PDF and physical prints. Select one of 11 unique layouts.',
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
                    onPressed: _close,
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            // Body
            Flexible(
              child: isNarrow
                  ? SingleChildScrollView(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          gridPane,
                          const SizedBox(height: 16),
                          previewPane,
                        ],
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(flex: 46, child: gridPane),
                          const SizedBox(width: 20),
                          Expanded(
                            flex: 54,
                            child: SingleChildScrollView(child: previewPane),
                          ),
                        ],
                      ),
                    ),
            ),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            // Footer
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton(
                  onPressed: _saving ? null : _saveTemplate,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F172A),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    _saving ? 'Saving...' : 'Set as Active Template',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TemplateThumbnail extends StatelessWidget {
  const _TemplateThumbnail({required this.spec});

  final InvoiceTemplateSpec spec;

  @override
  Widget build(BuildContext context) {
    if (spec.boxedGrid) {
      return Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: spec.primaryColor, width: 1),
        ),
        child: Column(
          children: [
            Container(
              height: 14,
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: spec.primaryColor)),
              ),
            ),
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border(
                          right: BorderSide(color: spec.primaryColor),
                        ),
                      ),
                    ),
                  ),
                  const Expanded(child: SizedBox()),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (spec.segmentedHeader)
            Row(
              children: [
                Expanded(
                  flex: 6,
                  child: Container(height: 4, color: spec.primaryColor),
                ),
                const SizedBox(width: 4),
                Expanded(
                  flex: 4,
                  child: Container(height: 4, color: spec.primaryColor.withValues(alpha: 0.6)),
                ),
              ],
            )
          else
            Container(
              height: 4,
              width: double.infinity,
              decoration: BoxDecoration(
                color: spec.primaryColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          const SizedBox(height: 6),
          Expanded(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: spec.tintColor,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Row(
                children: [
                  Container(
                    width: 4,
                    decoration: BoxDecoration(
                      color: spec.primaryColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(height: 5, width: 42, color: Colors.black12),
                        const SizedBox(height: 4),
                        Container(height: 4, width: 64, color: Colors.black12),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

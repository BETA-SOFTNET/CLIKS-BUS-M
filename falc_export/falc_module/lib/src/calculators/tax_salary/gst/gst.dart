import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../../models/calculators.dart';

CalcResult calculateGst(Map<String, double> v) {
  final amount = v['amount']!;
  final slab = v['gst'] ?? 18;
  final isInclusive = (v['mode'] ?? 0) >= 0.5;
  final base = isInclusive ? amount / (1 + slab / 100) : amount;
  final tax = base * slab / 100;
  final total = base + tax;
  final slabStr = slab % 1 == 0 ? slab.toStringAsFixed(0) : slab.toStringAsFixed(2);
  final modeLabel = isInclusive ? 'GST Inclusive' : 'GST Exclusive';

  return CalcResult(
    [
      CalcValue('Total Amount (Incl. GST)', total),
      CalcValue('Base Amount (Excl. GST)', base),
      CalcValue('Total GST', tax),
      CalcValue('CGST / SGST (Each)', tax / 2),
    ],
    explanation: 'Mode: $modeLabel at $slabStr% GST.',
  );
}

final gstDefinition = CalculatorDefinition(
  id: 'gst',
  title: 'GST Calculator',
  description:
      'Calculate GST-inclusive and GST-exclusive amounts with CGST/SGST split.',
  category: CalculatorCategory.taxSalary,
  icon: LucideIcons.receipt,
  fields: [
    amount('amount', 'Amount', min: 0.01),
    select(
      'gst',
      'GST Slab (%)',
      const [
        CalcOption(0, '0%'),
        CalcOption(5, '5%'),
        CalcOption(12, '12%'),
        CalcOption(18, '18%'),
        CalcOption(28, '28%'),
      ],
      initial: '18',
    ),
    select(
      'mode',
      'Calculation Mode',
      const [
        CalcOption(0, 'Add GST (Exclusive)'),
        CalcOption(1, 'Remove GST (Inclusive)'),
      ],
      initial: '0',
    ),
  ],
  calculate: calculateGst,
  assumptions: 'Mode: GST Exclusive at 18% GST.',
);
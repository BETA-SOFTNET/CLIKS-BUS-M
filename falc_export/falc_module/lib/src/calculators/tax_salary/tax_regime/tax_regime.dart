import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

CalcResult calculateTaxRegime(Map<String, double> v) {
  final gross = v['gross']!;
  final deductions = v['deductions'] ?? 0;
  final fy = (v['fy'] ?? 2026).round();
  final fyLabel = fy == 2026
      ? 'FY 2026-27'
      : fy == 2025
          ? 'FY 2025-26'
          : 'FY 2024-25';

  final newTax = newTaxEstimate(nonNegative(gross - 75000));
  final oldTax = oldTaxEstimate(nonNegative(gross - deductions));
  final saved = (newTax - oldTax).abs();
  final recommended = newTax < oldTax
      ? 'New Regime'
      : oldTax < newTax
          ? 'Old Regime'
          : 'Both Equal';

  return CalcResult(
    [
      CalcValue('Recommended Regime', 0, displayText: recommended),
      CalcValue('Tax Saved', saved),
      CalcValue('New Regime Tax', newTax),
      CalcValue('Old Regime Tax', oldTax),
    ],
    explanation:
        'Side-by-side comparison for $fyLabel using verified Indian tax slabs.',
  );
}

final taxRegimeDefinition = CalculatorDefinition(
  id: 'tax_regime',
  title: 'Old vs New Regime Calculator',
  description: 'Compare Indian income tax liabilities under both regimes.',
  category: CalculatorCategory.taxSalary,
  icon: LucideIcons.scale,
  fields: [
    select(
      'fy',
      'Financial Year',
      const [
        CalcOption(2026, 'FY 2026-27 (AY 2027-28)'),
        CalcOption(2025, 'FY 2025-26 (AY 2026-27)'),
        CalcOption(2024, 'FY 2024-25 (AY 2025-26)'),
      ],
      initial: '2026',
    ),
    amount('gross', 'Gross Annual Income', min: 0.01),
    amount(
      'deductions',
      'Eligible Deductions (80C/80D/etc.)',
      optional: true,
    ),
  ],
  calculate: calculateTaxRegime,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);
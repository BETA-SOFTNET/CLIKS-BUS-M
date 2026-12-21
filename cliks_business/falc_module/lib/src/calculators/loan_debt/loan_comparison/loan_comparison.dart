import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

CalcResult calculateLoanComparison(Map<String, double> v) {
  final p1 = v['p1']!;
  final r1 = v['r1']!;
  final unitA = (v['unitA'] ?? 12).round();
  final m1 = (v['t1']! * unitA).round().clamp(1, 600);

  final p2 = v['p2']!;
  final r2 = v['r2']!;
  final unitB = (v['unitB'] ?? 12).round();
  final m2 = (v['t2']! * unitB).round().clamp(1, 600);

  final emi1 = loanEmi(p1, r1, m1);
  final total1 = emi1 * m1;
  final interest1 = nonNegative(total1 - p1);

  final emi2 = loanEmi(p2, r2, m2);
  final total2 = emi2 * m2;
  final interest2 = nonNegative(total2 - p2);

  final savings = (total1 - total2).abs();
  final better = total1 < total2
      ? 'Loan A'
      : total2 < total1
          ? 'Loan B'
          : 'Equal';

  return CalcResult(
    [
      CalcValue('Better Option', 0, displayText: better),
      CalcValue('Total Savings', savings),
      CalcValue('Loan A EMI', emi1),
      CalcValue('Loan B EMI', emi2),
    ],
    breakdown: [
      CalcValue('Loan A Tenure', m1.toDouble(), displayText: '$m1 months'),
      CalcValue('Loan B Tenure', m2.toDouble(), displayText: '$m2 months'),
      CalcValue('Loan A Total Interest', interest1),
      CalcValue('Loan B Total Interest', interest2),
      CalcValue('Loan A Total Repayment', total1),
      CalcValue('Loan B Total Repayment', total2),
    ],
    explanation:
        'Compares total repayment outflow across two reducing-balance loan offers.',
  );
}

final loanComparisonDefinition = CalculatorDefinition(
  id: 'loan_comparison',
  title: 'Loan Comparison Calculator',
  description:
      'Compare two loan offers side by side on EMI and total interest.',
  category: CalculatorCategory.loanDebt,
  icon: LucideIcons.scale,
  fields: [
    amount('p1', 'Loan A Principal', min: 0.01),
    rate('r1', 'Loan A Rate (%)'),
    numeric('t1', 'Loan A Tenure', min: 0.01, max: 600),
    select(
      'unitA',
      'Loan A Tenure Unit',
      const [
        CalcOption(1, 'Months'),
        CalcOption(12, 'Years'),
      ],
      initial: '12',
    ),
    amount('p2', 'Loan B Principal', min: 0.01),
    rate('r2', 'Loan B Rate (%)'),
    numeric('t2', 'Loan B Tenure', min: 0.01, max: 600),
    select(
      'unitB',
      'Loan B Tenure Unit',
      const [
        CalcOption(1, 'Months'),
        CalcOption(12, 'Years'),
      ],
      initial: '12',
    ),
  ],
  calculate: calculateLoanComparison,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);
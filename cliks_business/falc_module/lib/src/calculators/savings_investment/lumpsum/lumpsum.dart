
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

CalcResult calculateLumpsum(Map<String, double> values) {
  final principal = values['principal']!;
  final annualReturn = values['return']!;
  final years = values['years']!;

  final futureValue = principal *
      power(1 + annualReturn / 100, years);

  final estimatedGrowth = futureValue - principal;

  return CalcResult(
    [
      CalcValue('Estimated Maturity Value', futureValue),
      CalcValue('Invested Amount', principal),
      CalcValue('Estimated Returns', estimatedGrowth),
    ],
    explanation:
        'Market-linked returns are projected assuming annual compounding.',
  );
}

final lumpsumDefinition = CalculatorDefinition(
  id: 'lumpsum',
  title: 'Lumpsum Calculator',
  description:
      'Calculate future value of one-time lumpsum investments.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.piggyBank,
  fields: [
    amount(
      'principal',
      'Lumpsum Amount',
      min: 0.01,
    ),
    rate(
      'return',
      'Expected Return (% p.a.)',
    ),
    count(
      'years',
      'Duration (Years)',
      max: 80,
    ),
  ],
  calculate: calculateLumpsum,
  assumptions:
      'Illustrative growth estimate. Actual returns may vary.',
);

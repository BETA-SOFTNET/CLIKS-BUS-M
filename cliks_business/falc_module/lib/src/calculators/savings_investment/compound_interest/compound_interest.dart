
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

CalcResult calculateCompoundInterest(
  Map<String, double> values,
) {
  final principal = values['principal']!;
  final annualRate = values['rate']!;
  final years = values['years']!;
  final frequency = values['frequency']!;

  final maturityAmount = principal *
      power(
        1 + annualRate / (100 * frequency),
        frequency * years,
      );

  final interestEarned = maturityAmount - principal;

  return CalcResult(
    [
      CalcValue('Total Amount', maturityAmount),
      CalcValue('Principal', principal),
      CalcValue('Compound Interest', interestEarned),
    ],
    explanation:
        'A = P × (1 + r/n)^(n×t) with n = ${frequency.toInt()} compounding periods/year.',
  );
}

final compoundInterestDefinition = CalculatorDefinition(
  id: 'compound_interest',
  title: 'Compound Interest Calculator',
  description:
      'Calculate compound interest across customizable '
      'compounding frequencies.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.trendingUp,
  fields: [
    amount(
      'principal',
      'Principal Amount',
      min: 0.01,
    ),
    rate(
      'rate',
      'Annual Interest Rate (%)',
    ),
    count(
      'years',
      'Years',
      max: 100,
    ),
    select(
      'frequency',
      'Compounding Frequency',
      const [
        CalcOption(1, 'Yearly'),
        CalcOption(2, 'Half-Yearly'),
        CalcOption(4, 'Quarterly'),
        CalcOption(12, 'Monthly'),
      ],
      initial: '4',
    ),
  ],
  calculate: calculateCompoundInterest,
);

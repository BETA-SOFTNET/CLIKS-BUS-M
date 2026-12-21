
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

CalcResult calculateFd(Map<String, double> values) {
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
      CalcValue('Maturity Amount (Guaranteed)', maturityAmount),
      CalcValue('Principal Deposited', principal),
      CalcValue('Total Interest Earned', interestEarned),
    ],
    explanation:
        'Fixed deposit returns compounded ${frequency.toInt()}x/year (before TDS if applicable).',
  );
}

final fdDefinition = CalculatorDefinition(
  id: 'fd',
  title: 'FD Calculator',
  description:
      'Calculate fixed deposit maturity amount and guaranteed interest.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.landmark,
  fields: [
    amount(
      'principal',
      'Deposit Amount',
      min: 0.01,
    ),
    rate(
      'rate',
      'Interest Rate (% p.a.)',
    ),
    count(
      'years',
      'Tenure (Years)',
      max: 40,
    ),
    select(
      'frequency',
      'Compounding',
      const [
        CalcOption(4, 'Quarterly'),
        CalcOption(1, 'Yearly'),
        CalcOption(2, 'Half-Yearly'),
        CalcOption(12, 'Monthly'),
      ],
      initial: '4',
    ),
  ],
  calculate: calculateFd,
  assumptions:
      'Estimated fixed deposit returns before taxes.',
);

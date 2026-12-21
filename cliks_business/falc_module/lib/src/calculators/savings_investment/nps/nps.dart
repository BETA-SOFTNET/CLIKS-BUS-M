
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

CalcResult calculateNps(Map<String, double> values) {
  final monthlyContribution = values['monthly']!;
  final currentAge = values['age']!.toInt();
  final retireAge = values['retireAge']!.toInt();
  final expectedReturn = values['return']!;
  final annuityPct = values['annuityPct']!;

  final years = retireAge - currentAge;
  if (years <= 0) {
    throw const CalculatorValidationException(
      'Retirement age must be greater than current age.',
    );
  }

  final months = years * 12;
  final corpus = futureValueMonthly(
    monthlyContribution,
    expectedReturn,
    months,
  );
  final annuityCorpus = corpus * annuityPct / 100;
  final lumpsumWithdrawal = corpus - annuityCorpus;
  final totalInvested = monthlyContribution * months;

  return CalcResult(
    [
      CalcValue('Estimated NPS Corpus', corpus),
      CalcValue('Lumpsum Withdrawal', lumpsumWithdrawal),
      CalcValue('Annuity Corpus', annuityCorpus),
      CalcValue('Total Invested', totalInvested),
    ],
    explanation:
        'Market-linked NPS projection; minimum 40% annuity allocation at age 60.',
  );
}

final npsDefinition = CalculatorDefinition(
  id: 'nps',
  title: 'NPS Calculator',
  description:
      'Estimate National Pension System corpus, lumpsum and annuity.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.umbrella,
  fields: [
    amount(
      'monthly',
      'Monthly NPS Contribution',
      min: 0.01,
    ),
    count(
      'age',
      'Current Age',
      min: 18,
      max: 70,
    ),
    count(
      'retireAge',
      'Retirement Age',
      min: 19,
      max: 75,
    ),
    rate(
      'return',
      'Expected Return (%)',
    ),
    rate(
      'annuityPct',
      'Annuity Allocation (%)',
      max: 100,
    ),
  ],
  calculate: calculateNps,
  assumptions:
      'Illustrative NPS calculation. Verify applicable NPS rules.',
);

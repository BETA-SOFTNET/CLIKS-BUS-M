
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

CalcResult calculateCagr(Map<String, double> values) {
  final beginningValue = values['start']!;
  final endingValue = values['end']!;
  final years = values['years']!;

  final annualGrowthRate =
      (power(endingValue / beginningValue, 1 / years) - 1) *
      100;

  final absoluteGain = endingValue - beginningValue;

  return CalcResult(
    [
      CalcValue(
        'CAGR %',
        annualGrowthRate,
        type: CalcValueType.percent,
      ),
      CalcValue('Total Growth', absoluteGain),
      CalcValue('Initial Value', beginningValue),
      CalcValue('Final Value', endingValue),
    ],
    explanation: 'CAGR = (Final / Initial)^(1 / Years) - 1.',
  );
}

final cagrDefinition = CalculatorDefinition(
  id: 'cagr',
  title: 'CAGR Calculator',
  description:
      'Calculate annualized compound growth rate of investments.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.trendingUp,
  fields: [
    amount(
      'start',
      'Initial Value',
      min: 0.01,
    ),
    amount(
      'end',
      'Final Value',
      min: 0.01,
    ),
    numeric(
      'years',
      'Duration (Years)',
      min: 0.01,
      max: 100,
    ),
  ],
  calculate: calculateCagr,
);

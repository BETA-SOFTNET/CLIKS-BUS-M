import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../../models/calculators.dart';

CalcResult calculateSimpleInterest(Map<String, double> v) {
final interest=v['principal']!*v['rate']!*v['years']!/100;
  return CalcResult([
    CalcValue('Simple Interest',interest),CalcValue('Total Amount',v['principal']!+interest),
    CalcValue('Principal',v['principal']!),
  ]);
}

final simpleInterestDefinition = CalculatorDefinition(
  id: 'simple_interest',
  title: 'Simple Interest Calculator',
  description: 'Calculate simple interest and total maturity value.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.calculator,
  fields: [
    amount('principal', 'Principal', min: 0.01),
    rate('rate', 'Annual Rate (%)', initial: '8'),
    numeric('years', 'Time (Years)', min: 0.01, max: 100),
  ],
  calculate: calculateSimpleInterest,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);
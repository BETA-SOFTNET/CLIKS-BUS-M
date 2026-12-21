import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

CalcResult calculateSip(Map<String, double> v) {
  final months = v['years']!.toInt() * 12;
  final total = v['monthly']! * months;
  final future = futureValueMonthly(v['monthly']!, v['return']!, months);
  return CalcResult(
    [
      CalcValue('Estimated Maturity Value', future),
      CalcValue('Total Invested', total),
      CalcValue('Estimated Market Returns', nonNegative(future - total)),
    ],
    explanation:
        'Market-linked returns are estimated and not guaranteed; compounded monthly.',
  );
}

final sipDefinition = CalculatorDefinition(
  id: 'sip',
  title: 'SIP Calculator',
  description: 'Calculate estimated future value of monthly SIP investments.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.trendingUp,
  fields: [
    amount('monthly', 'Monthly SIP Amount', min: 0.01),
    rate('return', 'Expected Return (% p.a.)'),
    count('years', 'Duration (Years)', max: 60),
  ],
  calculate: calculateSip,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);
import 'dart:math' as math;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../../models/calculators.dart';

CalcResult calculateRd(Map<String, double> v) {
  final monthly = v['monthly']!;
  final annualRate = v['rate']!;
  final months = v['months']!.toInt();
  final contributed = monthly * months;
  final qRate = annualRate / 400;
  var future = 0.0;
  for (var m = 1; m <= months; m++) {
    future += monthly * math.pow(1 + qRate, 4 * (m / 12));
  }
  return CalcResult(
    [
      CalcValue('Maturity Amount', future),
      CalcValue('Total Deposited', contributed),
      CalcValue('Interest Earned', future - contributed),
    ],
    explanation: 'Indian bank RD standard quarterly compounding model.',
  );
}

final rdDefinition = CalculatorDefinition(
  id: 'rd',
  title: 'RD Calculator',
  description: 'Calculate recurring deposit maturity amount and interest earned.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.piggyBank,
  fields: [
    amount('monthly', 'Monthly Deposit', min: 0.01),
    rate('rate', 'Interest Rate (% p.a.)'),
    count('months', 'Tenure (Months)', max: 600),
  ],
  calculate: calculateRd,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);
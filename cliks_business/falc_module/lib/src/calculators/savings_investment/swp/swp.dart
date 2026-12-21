import 'dart:math' as math;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

CalcResult calculateSwp(Map<String, double> v) {
  final initialCorpus = v['principal']!;
  var balance = initialCorpus;
  var withdrawn = 0.0;
  final months = (v['years']!.toInt() * 12).clamp(1, 1200);
  for (var m = 0; m < months; m++) {
    if (balance <= 0.000001) break;
    balance *= 1 + v['rate']! / 1200;
    final payment = math.min(balance, v['withdraw']!);
    balance = nonNegative(balance - payment);
    withdrawn += payment;
  }
  return CalcResult(
    [
      CalcValue('Remaining Balance', balance),
      CalcValue('Total Withdrawn', withdrawn),
      CalcValue('Initial Corpus', initialCorpus),
    ],
    explanation:
        'Market-linked return assumption; withdrawals happen monthly at end of period.',
  );
}

final swpDefinition = CalculatorDefinition(
  id: 'swp',
  title: 'SWP Calculator',
  description: 'Calculate systematic monthly withdrawals and remaining corpus.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.wallet,
  fields: [
    amount('principal', 'Initial Corpus', min: 0.01),
    amount('withdraw', 'Monthly Withdrawal', min: 0.01),
    rate('rate', 'Expected Return (% p.a.)'),
    count('years', 'Duration (Years)', max: 100),
  ],
  calculate: calculateSwp,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);
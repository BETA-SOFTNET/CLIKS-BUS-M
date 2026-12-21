import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../../models/calculators.dart';

CalcResult calculatePpf(Map<String, double> v) {
  final annual = v['annual']!.clamp(0.0, 150000.0);
  final rate = v['rate']!;
  final years = v['years']!.toInt();

  var corpus = 0.0;
  for (var year = 0; year < years; year++) {
    corpus = (corpus + annual) * (1 + rate / 100);
  }
  final deposits = annual * years;
  return CalcResult(
    [
      CalcValue('PPF Maturity Value', corpus),
      CalcValue('Total Invested', deposits),
      CalcValue('Tax-Free Interest', corpus - deposits),
    ],
    explanation:
        'Max ₹1,50,000/year PPF cap applied; EEE tax-exempt under Indian law.',
  );
}

final ppfDefinition = CalculatorDefinition(
  id: 'ppf',
  title: 'PPF Calculator',
  description:
      'Calculate estimated Public Provident Fund maturity and tax-free returns.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.shieldCheck,
  fields: [
    amount('annual', 'Annual Deposit (Max ₹1.5L)', min: 500, max: 150000),
    rate('rate', 'PPF Interest Rate (% p.a.)'),
    count('years', 'Tenure (Min 15 Years)', min: 15, max: 50),
  ],
  calculate: calculatePpf,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);
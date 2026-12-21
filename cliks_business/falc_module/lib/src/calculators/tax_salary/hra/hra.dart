import 'dart:math' as math;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

CalcResult calculateHra(Map<String, double> v) {
  final salary = v['salary']!;
  final hra = v['hra']!;
  final rent = v['rent']!;
  final isMetro = (v['metro'] ?? 50) == 50;
  final limit = salary * (isMetro ? 0.5 : 0.4);
  final excess = nonNegative(rent - salary * 0.10);
  final exemption = math.min(hra, math.min(excess, limit));
  final taxable = nonNegative(hra - exemption);
  return CalcResult(
    [
      CalcValue('Exempt HRA (Sec 10(13A))', exemption),
      CalcValue('Taxable HRA', taxable),
      CalcValue('Rent Paid - 10% Basic', excess),
      CalcValue(isMetro ? '50% of Basic' : '40% of Basic', limit),
    ],
    explanation:
        'HRA exemption is applicable under the Old Tax Regime as the minimum of the 3 statutory conditions.',
  );
}

final hraDefinition = CalculatorDefinition(
  id: 'hra',
  title: 'HRA Calculator',
  description: 'Calculate eligible Section 10(13A) HRA tax exemption.',
  category: CalculatorCategory.taxSalary,
  icon: LucideIcons.house,
  fields: [
    amount('salary', 'Annual Basic + DA', min: 0.01),
    amount('hra', 'Annual HRA Received'),
    amount('rent', 'Annual Rent Paid'),
    select(
      'metro',
      'City Tier',
      const [
        CalcOption(50, 'Metro (Delhi/Mumbai/Kolkata/Chennai)'),
        CalcOption(40, 'Non-Metro City'),
      ],
      initial: '50',
    ),
  ],
  calculate: calculateHra,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);
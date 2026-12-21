import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

CalcResult calculatePercentage(Map<String, double> v) {
  final a = v['a']!;
  final b = v['b']!;
  final aStr = a % 1 == 0 ? a.toStringAsFixed(0) : a.toString();
  final bStr = b % 1 == 0 ? b.toStringAsFixed(0) : b.toString();
  final percentOf = a * b / 100;
  final asPercentOf = b == 0 ? 0.0 : ratioPct(a, b);

  return CalcResult(
    [
      CalcValue('$aStr% of $bStr', percentOf, type: CalcValueType.decimal),
      CalcValue('$aStr as % of $bStr', asPercentOf, type: CalcValueType.percent),
    ],
    explanation: 'Standard bidirectional percentage calculation.',
  );
}

final percentageDefinition = CalculatorDefinition(
  id: 'percentage',
  title: 'Percentage Calculator',
  description: 'Perform quick percentage-of and ratio percentage calculations.',
  category: CalculatorCategory.dailyFinance,
  icon: LucideIcons.calculator,
  fields: [
    numeric('a', 'Value / Percentage', max: 1000000000000),
    numeric('b', 'Base / Total Value', min: 0),
  ],
  calculate: calculatePercentage,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);
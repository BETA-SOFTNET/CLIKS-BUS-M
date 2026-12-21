import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

CalcResult calculateRoi(Map<String, double> v) {
  final cost = v['cost']!;
  final finalVal = v['final']!;
  final gain = finalVal - cost;
  return CalcResult(
    [
      CalcValue('ROI %', ratioPct(gain, cost), type: CalcValueType.percent),
      CalcValue('Net Gain / Loss', gain),
      CalcValue('Amount Invested', cost),
      CalcValue('Final Value', finalVal),
    ],
    explanation:
        'ROI = ((Final Value - Initial Investment) / Initial Investment) × 100.',
  );
}

final roiDefinition = CalculatorDefinition(
  id: 'roi',
  title: 'ROI Calculator',
  description: 'Calculate percentage return on investment and net gain.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.percent,
  fields: [
    amount('cost', 'Amount Invested', min: 0.01),
    amount('final', 'Amount Returned'),
  ],
  calculate: calculateRoi,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);
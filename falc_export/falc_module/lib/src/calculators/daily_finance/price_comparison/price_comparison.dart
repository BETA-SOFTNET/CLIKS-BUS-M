import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../../models/calculators.dart';

CalcResult calculatePriceComparison(Map<String, double> v) {
  final a = v['p1']! / v['q1']!;
  final b = v['p2']! / v['q2']!;
  final betterLabel = (a - b).abs() < 1e-9
      ? 'Equal Value'
      : (a < b ? 'Option A' : 'Option B');
  return CalcResult(
    [
      CalcValue('Better Value', a < b ? 1 : 2, displayText: betterLabel),
      CalcValue('Option A Unit Price', a),
      CalcValue('Option B Unit Price', b),
    ],
    explanation: 'Compares cost per unit (gram, ml, piece, etc.) across two options.',
  );
}

final priceComparisonDefinition = CalculatorDefinition(
  id: 'price_comparison',
  title: 'Price Comparison Calculator',
  description: 'Compare unit prices across two package sizes to find better value.',
  category: CalculatorCategory.dailyFinance,
  icon: LucideIcons.scale,
  fields: [
    amount('p1', 'Option A Price', min: 0.01),
    numeric('q1', 'Option A Quantity / Weight', min: 0.000001),
    amount('p2', 'Option B Price', min: 0.01),
    numeric('q2', 'Option B Quantity / Weight', min: 0.000001),
  ],
  calculate: calculatePriceComparison,
  assumptions: 'Compares cost per unit (gram, ml, piece, etc.) across two options.',
);
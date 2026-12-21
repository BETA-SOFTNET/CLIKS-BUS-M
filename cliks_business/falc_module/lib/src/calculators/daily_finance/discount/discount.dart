import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../../models/calculators.dart';

CalcResult calculateDiscount(Map<String, double> v) {
  final price = v['price']!;
  final pct = v['discount'] ?? 0;
  final savings = price * pct / 100;
  if (savings > price) {
    throw const CalculatorValidationException(
      'Discounts cannot exceed the original price.',
    );
  }
  return CalcResult(
    [
      CalcValue('Final Price', price - savings),
      CalcValue('You Save', savings),
      CalcValue('Original Price', price),
    ],
    explanation: 'Applies ${pct.toStringAsFixed(pct % 1 == 0 ? 0 : 2)}% discount on original MRP.',
  );
}

final discountDefinition = CalculatorDefinition(
  id: 'discount',
  title: 'Discount Calculator',
  description: 'Calculate final price and savings after percentage discount.',
  category: CalculatorCategory.dailyFinance,
  icon: LucideIcons.percent,
  fields: [
    amount('price', 'Original Price', min: 0.01),
    rate('discount', 'Discount (%)', initial: '0'),
  ],
  calculate: calculateDiscount,
  assumptions: 'Applies 0% discount on original MRP.',
);
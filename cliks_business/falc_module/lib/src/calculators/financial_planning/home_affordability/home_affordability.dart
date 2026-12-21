import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

CalcResult calculateHomeAffordability(Map<String, double> v) {
  final income = v['income']!;
  final down = v['down'] ?? 0;
  final apr = v['apr'] ?? 8.5;
  final tenure = v['tenure']!.toInt();
  final unit = (v['tenureUnit'] ?? 12).round();
  final months = (tenure * unit).clamp(1, 600);

  final maxEmi = income * 0.45;
  final perUnit = loanEmi(1, apr, months);
  final maxLoan = perUnit > 0 ? (maxEmi / perUnit) : (maxEmi * months);
  final affordablePrice = nonNegative(maxLoan + down);
  return CalcResult(
    [
      CalcValue('Affordable Home Price', affordablePrice),
      CalcValue('Max Home Loan', maxLoan),
      CalcValue('Max Monthly EMI (45%)', maxEmi),
      CalcValue(
        'Loan Tenure',
        months.toDouble(),
        type: CalcValueType.months,
      ),
    ],
    explanation:
        'Allocates up to 45% of gross monthly income toward home loan EMI.',
  );
}

final homeAffordabilityDefinition = CalculatorDefinition(
  id: 'home_affordability',
  title: 'Home Affordability Calculator',
  description: 'Estimate affordable home price based on income and down payment.',
  category: CalculatorCategory.financialPlanning,
  icon: LucideIcons.house,
  fields: [
    amount('income', 'Monthly Income', min: 0.01),
    amount('down', 'Available Down Payment', initial: '0'),
    rate('apr', 'Home Loan Rate (%)', initial: '8.5'),
    count('tenure', 'Loan Tenure', min: 1, max: 600),
    select(
      'tenureUnit',
      'Tenure Unit',
      const [
        CalcOption(12, 'Years'),
        CalcOption(1, 'Months'),
      ],
      initial: '12',
    ),
  ],
  calculate: calculateHomeAffordability,
  assumptions:
      'Allocates up to 45% of gross monthly income toward home loan EMI.',
);
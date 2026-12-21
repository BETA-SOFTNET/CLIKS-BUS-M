import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

CalcResult calculateDebtToIncome(Map<String, double> v) {
  final income = v['income']!;
  final monthlyDebt = v['debt'] ?? 0;
  final dti = ratioPct(monthlyDebt, income);
  final riskBand = dti <= 20
      ? 'Low Risk'
      : dti <= 35
      ? 'Moderate Risk'
      : dti <= 50
      ? 'Elevated Risk'
      : 'High Risk';

  return CalcResult(
    [
      CalcValue('Debt-to-Income Ratio', dti, type: CalcValueType.percent),
      CalcValue('Risk Band', dti, displayText: riskBand),
      CalcValue('Monthly Debt', monthlyDebt),
      CalcValue('Remaining Income', income - monthlyDebt),
    ],
    explanation:
        'DTI = (Total Monthly Debt Obligations / Gross Monthly Income) × 100.',
  );
}

final debtToIncomeDefinition = CalculatorDefinition(
  id: 'debt_to_income',
  title: 'Debt-to-Income Calculator',
  description:
      'Calculate the percentage of monthly income used for debt repayments.',
  category: CalculatorCategory.loanDebt,
  icon: LucideIcons.creditCard,
  fields: [
    amount('income', 'Gross Monthly Income', min: 0.01),
    amount('debt', 'Total Monthly Debt Payments', initial: '0'),
  ],
  calculate: calculateDebtToIncome,
  assumptions:
      'DTI = (Total Monthly Debt Obligations / Gross Monthly Income) × 100.',
);
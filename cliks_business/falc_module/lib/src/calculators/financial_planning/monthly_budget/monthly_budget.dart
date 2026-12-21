import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../../models/calculators.dart';

CalcResult calculateMonthlyBudget(Map<String, double> v) {
  final income = v['income']!;
  final needs = v['needs'] ?? 0;
  final wants = v['wants'] ?? 0;
  final savings = v['savings'] ?? 0;
  final totalAllocated = needs + wants + savings;
  final balance = income - totalAllocated;
  final savingsRate = income > 0 ? (savings / income) * 100 : 0.0;
  return CalcResult(
    [
      CalcValue('Unallocated / Balance', balance),
      CalcValue('Total Allocated', totalAllocated),
      CalcValue('Savings Rate', savingsRate, type: CalcValueType.percent),
    ],
    explanation:
        'Compares allocated Needs, Wants, and Savings against monthly income.',
  );
}

final monthlyBudgetDefinition = CalculatorDefinition(
  id: 'monthly_budget',
  title: 'Monthly Budget Calculator',
  description: 'Analyze Needs, Wants, and Savings allocation against income.',
  category: CalculatorCategory.financialPlanning,
  icon: LucideIcons.wallet,
  fields: [
    amount('income', 'Monthly Income', min: 0.01),
    amount('needs', 'Needs', initial: '0'),
    amount('wants', 'Wants', initial: '0'),
    amount('savings', 'Savings & Investments', initial: '0'),
  ],
  calculate: calculateMonthlyBudget,
  assumptions:
      'Compares allocated Needs, Wants, and Savings against monthly income.',
);
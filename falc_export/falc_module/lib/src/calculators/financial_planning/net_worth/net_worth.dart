import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../../models/calculators.dart';

CalcResult calculateNetWorth(Map<String, double> v) {
  final assets =
      (v['cash'] ?? 0) + (v['investments'] ?? 0) + (v['property'] ?? 0);
  final debts = (v['loans'] ?? 0) + (v['other'] ?? 0);
  return CalcResult(
    [
      CalcValue('Net Worth', assets - debts),
      CalcValue('Total Assets', assets),
      CalcValue('Total Liabilities', debts),
    ],
    explanation: 'Net Worth = Total Assets - Total Liabilities.',
  );
}

final netWorthDefinition = CalculatorDefinition(
  id: 'net_worth',
  title: 'Net Worth Calculator',
  description: 'Calculate total assets minus total liabilities.',
  category: CalculatorCategory.financialPlanning,
  icon: LucideIcons.landmark,
  fields: [
    amount('cash', 'Cash & Bank Balances', initial: '0'),
    amount('investments', 'Investments', initial: '0'),
    amount('property', 'Property & Assets', initial: '0'),
    amount('loans', 'Outstanding Loans', initial: '0'),
    amount('other', 'Other Liabilities', initial: '0'),
  ],
  calculate: calculateNetWorth,
  assumptions: 'Net Worth = Total Assets - Total Liabilities.',
);
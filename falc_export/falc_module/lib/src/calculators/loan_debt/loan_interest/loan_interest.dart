import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

CalcResult calculateLoanInterest(Map<String, double> v) {
  final principal = v['principal']!;
  final apr = v['apr']!;
  final tenure = v['tenure']!;
  final unit = (v['tenureUnit'] ?? 1).round();
  final months = (tenure * unit).round().clamp(1, 600);

  final emi = loanEmi(principal, apr, months);
  final totalRepayment = emi * months;
  final totalInterest = nonNegative(totalRepayment - principal);
  final effectiveCostPct = ratioPct(totalInterest, principal);

  return CalcResult(
    [
      CalcValue('Total Interest', totalInterest),
      CalcValue('Monthly EMI', emi),
      CalcValue('Total Repayment', totalRepayment),
      CalcValue('Effective Cost %', effectiveCostPct, type: CalcValueType.percent),
    ],
    breakdown: [
      CalcValue('Loan Tenure', months.toDouble(), displayText: '$months months'),
    ],
    explanation: 'Standard monthly reducing-balance loan interest computation.',
  );
}

final loanInterestDefinition = CalculatorDefinition(
  id: 'loan_interest',
  title: 'Loan Interest Calculator',
  description: 'Calculate total loan interest and effective borrowing cost.',
  category: CalculatorCategory.loanDebt,
  icon: LucideIcons.percent,
  fields: [
    amount('principal', 'Principal Amount', min: 0.01),
    rate('apr', 'Interest Rate (% p.a.)'),
    numeric('tenure', 'Loan Tenure', min: 1, max: 600),
    select(
      'tenureUnit',
      'Tenure Unit',
      const [
        CalcOption(1, 'Months'),
        CalcOption(12, 'Years'),
      ],
      initial: '12',
    ),
  ],
  calculate: calculateLoanInterest,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);
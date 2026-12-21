import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

CalcResult calculateLoanEligibility(Map<String, double> v) {
  final income = v['income']!;
  final existing = v['existing'] ?? 0;
  final foir = v['foir'] ?? 50;
  final apr = v['apr'] ?? 9;
  final tenure = v['tenure']!.toInt();
  final unit = (v['tenureUnit'] ?? 12).round();
  final months = (tenure * unit).clamp(1, 600);

  final affordable = nonNegative(income * foir / 100 - existing);
  final perRupeeEmi = loanEmi(1, apr, months);
  final eligibleLoan = perRupeeEmi == 0 ? 0.0 : affordable / perRupeeEmi;
  final tenureLabel = unit == 12
      ? '$tenure ${tenure == 1 ? 'year' : 'years'} ($months months)'
      : '$months months';
  final foirStr = foir % 1 == 0 ? foir.toStringAsFixed(0) : foir.toStringAsFixed(2);
  final aprStr = apr % 1 == 0 ? apr.toStringAsFixed(0) : apr.toStringAsFixed(2);

  return CalcResult(
    [
      CalcValue('Eligible Loan Amount', eligibleLoan),
      CalcValue('Max Affordable EMI', affordable),
      CalcValue('Monthly Income', income),
      CalcValue('Existing EMIs', existing),
    ],
    breakdown: [
      CalcValue('FOIR Ratio Applied', foir, displayText: '$foirStr%'),
      CalcValue('Interest Rate', apr, displayText: '$aprStr% p.a.'),
      CalcValue(
        'Loan Tenure',
        months.toDouble(),
        displayText: tenureLabel,
      ),
    ],
    explanation:
        'Assumes $foirStr% Fixed Obligation to Income Ratio (FOIR) net of existing EMIs.',
  );
}

final loanEligibilityDefinition = CalculatorDefinition(
  id: 'loan_eligibility',
  title: 'Loan Eligibility Calculator',
  description:
      'Estimate loan eligibility based on income and existing obligations.',
  category: CalculatorCategory.loanDebt,
  icon: LucideIcons.landmark,
  fields: [
    amount('income', 'Monthly Net Income', min: 0.01),
    amount('existing', 'Existing Monthly EMIs', optional: true),
    rate('foir', 'FOIR Limit (%)', min: 1, max: 90),
    rate('apr', 'Interest Rate (% p.a.)'),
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
  calculate: calculateLoanEligibility,
  assumptions:
      'Assumes Fixed Obligation to Income Ratio (FOIR) net of existing EMIs.',
);
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

CalcResult calculateLoanPrepayment(Map<String, double> v) {
  final principal = v['principal']!;
  final apr = v['apr']!;
  final tenure = v['tenure']!;
  final unit = (v['unit'] ?? 12).round();
  final months = (tenure * unit).round().clamp(1, 600);
  final extra = v['extra'] ?? 0;

  final original = amortize(principal, apr, months);
  final prepaid = amortize(principal, apr, months, extraPayment: extra);
  final interestSaved = nonNegative(original.interest - prepaid.interest);
  final monthsSaved = (original.months - prepaid.months).clamp(0, months);

  return CalcResult(
    [
      CalcValue('Interest Saved', interestSaved),
      CalcValue(
        'Months Saved',
        monthsSaved.toDouble(),
        type: CalcValueType.integer,
      ),
      CalcValue('Original Interest', original.interest),
      CalcValue('New Interest', prepaid.interest),
    ],
    breakdown: [
      CalcValue(
        'Original Loan Tenure',
        months.toDouble(),
        displayText: '$months months',
      ),
      CalcValue('Regular Monthly EMI', original.monthlyEmi),
      CalcValue('Extra Monthly Prepayment', extra),
      CalcValue(
        'New Payoff Duration',
        prepaid.months.toDouble(),
        displayText: '${prepaid.months} months',
      ),
    ],
    explanation:
        'Assumes consistent extra monthly principal prepayment with zero prepayment penalty.',
  );
}

final loanPrepaymentDefinition = CalculatorDefinition(
  id: 'loan_prepayment',
  title: 'Loan Prepayment Calculator',
  description:
      'Calculate interest savings through additional monthly repayments.',
  category: CalculatorCategory.loanDebt,
  icon: LucideIcons.trendingUp,
  fields: [
    amount('principal', 'Loan Principal', min: 0.01),
    rate('apr', 'Interest Rate (% p.a.)'),
    numeric('tenure', 'Loan Tenure', min: 0.01, max: 600),
    select(
      'unit',
      'Tenure Unit',
      const [
        CalcOption(1, 'Months'),
        CalcOption(12, 'Years'),
      ],
      initial: '12',
    ),
    amount('extra', 'Extra Monthly Prepayment', optional: true),
  ],
  calculate: calculateLoanPrepayment,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);
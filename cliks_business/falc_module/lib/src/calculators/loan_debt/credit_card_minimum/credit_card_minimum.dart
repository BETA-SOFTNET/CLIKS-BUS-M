import 'dart:math' as math;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

CalcResult calculateCreditCardMinimum(Map<String, double> v) {
  var balance = v['balance']!;
  final r = annualToMonthly(v['apr']!);
  final floor = v['floor']!;
  final minPct = v['minimumPct']!;
  final firstPayment = math.min(
    balance * (1 + r),
    math.max(floor, balance * minPct / 100),
  );

  var interest = 0.0;
  var paid = 0.0;
  var months = 0;
  const maxMonths = 600;

  while (balance > 0.000001 && months < maxMonths) {
    final monthlyInterest = balance * r;
    final due = balance + monthlyInterest;
    final payment = math.min(due, math.max(floor, balance * minPct / 100));
    if (payment <= monthlyInterest && due > payment) {
      throw const CalculatorValidationException(
        'Minimum payment does not cover interest; balance will not reduce.',
      );
    }
    balance = nonNegative(due - payment);
    interest += monthlyInterest;
    paid += payment;
    months++;
  }

  return CalcResult(
    [
      CalcValue('Estimated Monthly Payment', firstPayment),
      CalcValue('Total Interest', interest),
      CalcValue('Total Repayment', paid),
      CalcValue(
        'Estimated Payoff Duration',
        months.toDouble(),
        type: CalcValueType.months,
      ),
    ],
    explanation:
        'Payment is the greater of the entered percentage of the statement balance or the fixed minimum amount, capped at the amount due. No new purchases are included.',
  );
}

final creditCardMinimumDefinition = CalculatorDefinition(
  id: 'credit_card_minimum',
  title: 'Credit Card Minimum Payment Calculator',
  description:
      'Estimate card payoff using your minimum-payment percentage and floor.',
  category: CalculatorCategory.loanDebt,
  icon: LucideIcons.creditCard,
  fields: [
    amount('balance', 'Outstanding Balance', min: 0.01),
    rate('apr', 'Annual Interest Rate (%)'),
    rate('minimumPct', 'Minimum Payment (%)', min: 0.01),
    amount('floor', 'Minimum Payment Amount', min: 0.01),
  ],
  calculate: calculateCreditCardMinimum,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);
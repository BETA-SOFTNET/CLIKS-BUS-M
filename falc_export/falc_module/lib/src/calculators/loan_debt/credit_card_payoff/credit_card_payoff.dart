import 'dart:math' as math;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

CalcResult calculateCreditCardPayoff(Map<String, double> v) {
var balance = v['balance']!;
  final r = annualToMonthly(v['apr']!);
  if (v['payment']! <= balance * r) throw const CalculatorValidationException('Monthly payment must exceed the first month interest.');
  var interest = 0.0;
  var paid = 0.0;
  var months = 0;
  while (balance > 0.000001 && months < 1200) {
    final monthlyInterest = balance*r;
    final payment = math.min(balance+monthlyInterest, v['payment']!);
    balance = nonNegative(balance+monthlyInterest-payment);
    paid += payment;
    interest += monthlyInterest;
    months++;
  }
  if (balance > 0.000001) throw const CalculatorValidationException('This payment will not clear the balance within 100 years.');
  return CalcResult([
    CalcValue('Months to Pay Off', months.toDouble(),type:CalcValueType.months),
    CalcValue('Total Interest', interest),CalcValue('Total Payments', paid),
  ], explanation: 'Constant APR, no new purchases or late fees.');
}

final creditCardPayoffDefinition = CalculatorDefinition(
  id: 'credit_card_payoff',
  title: 'Credit Card Payoff Calculator',
  description: 'Estimate credit card debt repayment duration and total interest.',
  category: CalculatorCategory.loanDebt,
  icon: LucideIcons.creditCard,
  fields: [
    amount('balance', 'Card Balance', min: 0.01),
    rate('apr', 'Annual Interest Rate (%)', initial: '36'),
    amount('payment', 'Fixed Monthly Payment', min: 0.01),
  ],
  calculate: calculateCreditCardPayoff,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);
import 'dart:math' as math;
import 'calculators_definition.dart';

double power(double base, num exponent) => math.pow(base, exponent).toDouble();
double nonNegative(double value) => math.max(0.0, value);
double capped(double value, double lower, double upper) => value.clamp(lower, upper).toDouble();
double ratioPct(double numerator, double denominator) => denominator == 0 ? 0.0 : numerator / denominator * 100;
double annualToMonthly(double annualPercent) => annualPercent / 1200;

/// A reducing balance loan with fixed monthly payment.
double loanEmi(double principal, double annualPercent, int months) {
  if (principal < 0 || months <= 0 || annualPercent < 0) {
    throw const CalculatorValidationException('Loan amount, rate, or tenure is invalid.');
  }
  if (principal == 0) return 0;
  final r = annualToMonthly(annualPercent);
  if (r == 0) return principal / months;
  final discount = power(1 + r, -months);
  final divisor = 1 - discount;
  if (divisor <= 0 || !divisor.isFinite) {
    throw const CalculatorValidationException('Unable to calculate this loan.');
  }
  return principal * r / divisor;
}

class LoanSchedule {
  final double monthlyEmi;
  final double interest;
  final double totalPaid;
  final int months;
  const LoanSchedule(this.monthlyEmi, this.interest, this.totalPaid, this.months);
}

LoanSchedule amortize(double principal, double rateAnnual, int months, {double extraPayment = 0}) {
  if (extraPayment < 0) throw const CalculatorValidationException('Extra repayment cannot be negative.');
  final fixedEmi = loanEmi(principal, rateAnnual, months);
  final monthlyRate = annualToMonthly(rateAnnual);
  var balance = principal;
  var interestPaid = 0.0;
  var paid = 0.0;
  var usedMonths = 0;
  while (balance > 0.000001 && usedMonths < months) {
    final interest = balance * monthlyRate;
    final installment = math.min(balance + interest, fixedEmi + extraPayment);
    balance = math.max(0.0, balance + interest - installment);
    interestPaid += interest;
    paid += installment;
    usedMonths++;
  }
  return LoanSchedule(fixedEmi + extraPayment, interestPaid, paid, usedMonths);
}

CalcResult loanResult(double principal, double annualPercent, int months, {String note = ''}) {
  final payment = loanEmi(principal, annualPercent, months);
  final repaid = payment * months;
  final interest = nonNegative(repaid - principal);
  return CalcResult([
    CalcValue('Monthly EMI', payment),
    CalcValue('Principal', principal),
    CalcValue('Total Interest', interest),
    CalcValue('Total Repayment', repaid),
    CalcValue('Loan Tenure', months.toDouble(), type: CalcValueType.months),
    CalcValue('Annual Interest Rate', annualPercent, type: CalcValueType.percent),
  ], breakdown: [CalcValue('Principal', principal), CalcValue('Interest', interest)],
  explanation: note.isEmpty ? 'Monthly reducing-balance EMI, excluding fees and rate changes.' : note);
}

double futureValueMonthly(double contribution, double annualPct, int months, {double opening = 0}) {
  final r = annualToMonthly(annualPct);
  final initial = opening * power(1 + r, months);
  return initial + (r == 0 ? contribution * months : contribution * (power(1+r, months) - 1) / r);
}

double taxSlabs(double taxableIncome, List<(double, double)> brackets) {
  var last = 0.0;
  var total = 0.0;
  for (final (ceiling, percent) in brackets) {
    final taxable = math.min(taxableIncome, ceiling) - last;
    if (taxable > 0) total += taxable * percent / 100;
    last = ceiling;
    if (taxableIncome <= ceiling) break;
  }
  return total;
}

const newTaxBrackets = <(double, double)>[
  (400000, 0), (800000, 5), (1200000, 10), (1600000, 15),
  (2000000, 20), (2400000, 25), (1e30, 30),
];
const oldTaxBrackets = <(double, double)>[
  (250000, 0), (500000, 5), (1000000, 20), (1e30, 30),
];

// Regular income, resident individual below age 60; no special-rate income or surcharge.
double newTaxEstimate(double taxable) {
  var tax = taxSlabs(taxable, newTaxBrackets);
  if (taxable <= 1200000) {
    tax = nonNegative(tax - math.min(tax, 60000));
  } else {
    // Marginal relief for the threshold immediately above ₹12 lakh.
    tax = math.min(tax, taxable - 1200000);
  }
  return tax * 1.04;
}

double oldTaxEstimate(double taxable) {
  var tax = taxSlabs(taxable, oldTaxBrackets);
  if (taxable <= 500000) tax = nonNegative(tax - math.min(tax, 12500));
  return tax * 1.04;
}
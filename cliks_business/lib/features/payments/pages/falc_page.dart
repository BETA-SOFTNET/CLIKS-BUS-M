// ============================================================================
// CLIKS BOOKS — FALC SECTION (STANDALONE SINGLE-FILE EXPORT)
// Generated from lib/features/falc/ (65 files, 46 calculators + UI + PDF/CSV)
// Note: Falc is 100% client-side (no backend API endpoints are used).
//
// Required pubspec.yaml dependencies in your target project:
//   flutter_riverpod: ^2.6.1
//   lucide_icons_flutter: ^3.1.20
//   file_saver: ^0.4.0
//   pdf: ^3.11.0
//   printing: ^5.13.0
//
// Usage: Wrap your app with ProviderScope and navigate to const FalcPage().
// ============================================================================
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

// ============================================================================
// FILE: calculators/core/calculator_empty_results.dart
// ============================================================================
// Display-only preview metrics for the 46 Falc calculators.
// No calculation is performed and these values must NEVER be exported.
// Keep these metric labels in sync if a calculator formula changes its outputs.

class CalculatorEmptyResults {
  const CalculatorEmptyResults._();

  static const Map<String, CalcResult> _templates = {
    'debt_to_income': CalcResult(
      [
        CalcValue('Debt-to-Income Ratio', 0, type: CalcValueType.percent),
        CalcValue('Total Monthly Debt', 0),
        CalcValue('Income After Debt', 0),
      ],
    ),
    'credit_card_minimum': CalcResult(
      [
        CalcValue('Simulated Months', 0, type: CalcValueType.months),
        CalcValue('Interest Paid', 0),
        CalcValue('Remaining Balance', 0),
        CalcValue('Total Payments', 0),
      ],
    ),
    'loan_interest': CalcResult(
      [
        CalcValue('Monthly EMI', 0),
        CalcValue('Principal', 0),
        CalcValue('Total Interest', 0),
        CalcValue('Total Repayment', 0),
        CalcValue('Loan Tenure', 0, type: CalcValueType.months),
        CalcValue('Annual Interest Rate', 0, type: CalcValueType.percent),
      ],
      breakdown: [
        CalcValue('Principal', 0),
        CalcValue('Interest', 0),
      ],
    ),
    'emi': CalcResult(
      [
        CalcValue('Monthly EMI', 0),
        CalcValue('Principal Amount', 0),
        CalcValue('Total Interest', 0),
        CalcValue('Total Repayment', 0),
      ],
      breakdown: [
        CalcValue('Principal', 0),
        CalcValue('Total Interest', 0),
      ],
    ),
    'loan_prepayment': CalcResult(
      [
        CalcValue('Interest Saved', 0),
        CalcValue('New Monthly Payment', 0),
        CalcValue('Old Total Interest', 0),
        CalcValue('New Total Interest', 0),
        CalcValue('Months Saved', 0, type: CalcValueType.months),
      ],
    ),
    'home_loan': CalcResult(
      [
        CalcValue('Monthly EMI', 0),
        CalcValue('Principal', 0),
        CalcValue('Total Interest', 0),
        CalcValue('Total Repayment', 0),
        CalcValue('Loan Tenure', 0, type: CalcValueType.months),
        CalcValue('Annual Interest Rate', 0, type: CalcValueType.percent),
      ],
      breakdown: [
        CalcValue('Principal', 0),
        CalcValue('Interest', 0),
      ],
    ),
    'loan_processing_fee': CalcResult(
      [
        CalcValue('Net Disbursement', 0),
        CalcValue('Total Fees and Taxes', 0),
        CalcValue('Processing Fee', 0),
        CalcValue('GST on Processing Fee', 0),
      ],
    ),
    'vehicle_loan': CalcResult(
      [
        CalcValue('Monthly EMI', 0),
        CalcValue('Principal', 0),
        CalcValue('Total Interest', 0),
        CalcValue('Total Repayment', 0),
        CalcValue('Loan Tenure', 0, type: CalcValueType.months),
        CalcValue('Annual Interest Rate', 0, type: CalcValueType.percent),
      ],
      breakdown: [
        CalcValue('Principal', 0),
        CalcValue('Interest', 0),
      ],
    ),
    'credit_card_payoff': CalcResult(
      [
        CalcValue('Months to Pay Off', 0, type: CalcValueType.months),
        CalcValue('Total Interest', 0),
        CalcValue('Total Payments', 0),
      ],
    ),
    'credit_utilization': CalcResult(
      [
        CalcValue('Credit Utilization', 0, type: CalcValueType.percent),
        CalcValue('Available Limit', 0),
        CalcValue('Used Credit', 0),
      ],
    ),
    'loan_comparison': CalcResult(
      [
        CalcValue('Offer A EMI', 0),
        CalcValue('Offer B EMI', 0),
        CalcValue('Offer A Interest', 0),
        CalcValue('Offer B Interest', 0),
        CalcValue('Interest Difference', 0),
        CalcValue('Lower-Interest Offer', 0, type: CalcValueType.integer),
      ],
    ),
    'loan_eligibility': CalcResult(
      [
        CalcValue('Estimated Eligible Loan', 0),
        CalcValue('Affordable EMI', 0),
        CalcValue('Current EMI', 0),
        CalcValue('Target FOIR', 0, type: CalcValueType.percent),
      ],
    ),
    'leave_deduction': CalcResult(
      [
        CalcValue('Leave Deduction', 0),
        CalcValue('Salary After Deduction', 0),
        CalcValue('Per-Day Salary', 0),
      ],
    ),
    'income_tax': CalcResult(
      [
        CalcValue('Estimated Tax Including Cess', 0),
        CalcValue('Taxable Income', 0),
        CalcValue('Estimated After-Tax Income', 0),
      ],
    ),
    'salary_hike': CalcResult(
      [
        CalcValue('New Annual Salary', 0),
        CalcValue('Annual Increase', 0),
        CalcValue('New Monthly Salary', 0),
      ],
    ),
    'tax_regime': CalcResult(
      [
        CalcValue('Lower Estimated Tax', 0),
        CalcValue('New Regime Tax', 0),
        CalcValue('Old Regime Tax', 0),
        CalcValue('Tax Difference', 0),
        CalcValue('Lower Tax Regime (1=New, 2=Old)', 0, type: CalcValueType.integer),
      ],
    ),
    'gratuity': CalcResult(
      [
        CalcValue('Estimated Payable Gratuity', 0),
        CalcValue('Formula Amount Before Cap', 0),
      ],
    ),
    'tds': CalcResult(
      [
        CalcValue('TDS Amount', 0),
        CalcValue('Net Payment', 0),
        CalcValue('Gross Payment', 0),
      ],
    ),
    'gst': CalcResult(
      [
        CalcValue('Total Including GST', 0),
        CalcValue('Base Amount', 0),
        CalcValue('Total GST', 0),
        CalcValue('CGST', 0),
        CalcValue('SGST', 0),
        CalcValue('IGST', 0),
      ],
    ),
    'hra': CalcResult(
      [
        CalcValue('Estimated HRA Exemption', 0),
        CalcValue('Taxable HRA', 0),
        CalcValue('Rent Minus 10% Salary', 0),
        CalcValue('40/50% Salary Limit', 0),
      ],
    ),
    'salary': CalcResult(
      [
        CalcValue('Estimated Monthly Take-Home', 0),
        CalcValue('Gross Monthly Salary', 0),
        CalcValue('Monthly Deductions', 0),
        CalcValue('Estimated Annual Take-Home', 0),
      ],
    ),
    'fd': CalcResult(
      [
        CalcValue('Maturity Amount', 0),
        CalcValue('Interest Earned', 0),
        CalcValue('Initial Deposit', 0),
      ],
    ),
    'compound_interest': CalcResult(
      [
        CalcValue('Future Value', 0),
        CalcValue('Compound Interest', 0),
        CalcValue('Principal', 0),
      ],
    ),
    'cagr': CalcResult(
      [
        CalcValue('CAGR', 0, type: CalcValueType.percent),
        CalcValue('Absolute Gain/Loss', 0),
      ],
    ),
    'lumpsum': CalcResult(
      [
        CalcValue('Future Value', 0),
        CalcValue('Original Investment', 0),
        CalcValue('Estimated Growth', 0),
      ],
    ),
    'epf': CalcResult(
      [
        CalcValue('Estimated EPF Balance', 0),
        CalcValue('New EPF Contributions', 0),
        CalcValue('Estimated Interest', 0),
      ],
    ),
    'sip': CalcResult(
      [
        CalcValue('Estimated Future Value', 0),
        CalcValue('Invested Amount', 0),
        CalcValue('Estimated Gain', 0),
      ],
      breakdown: [
        CalcValue('Invested', 0),
        CalcValue('Gain', 0),
      ],
    ),
    'chit_fund': CalcResult(
      [
        CalcValue('Face Value', 0),
        CalcValue('Illustrative Auction Payout', 0),
        CalcValue('Illustrative Member Dividend', 0),
        CalcValue('Organizer Commission', 0),
      ],
    ),
    'ppf': CalcResult(
      [
        CalcValue('Estimated Corpus', 0),
        CalcValue('New Contributions', 0),
        CalcValue('Estimated Interest', 0),
      ],
    ),
    'roi': CalcResult(
      [
        CalcValue('Return on Investment', 0, type: CalcValueType.percent),
        CalcValue('Net Gain/Loss', 0),
        CalcValue('Final Value', 0),
      ],
    ),
    'swp': CalcResult(
      [
        CalcValue('Remaining Corpus', 0),
        CalcValue('Total Withdrawn', 0),
        CalcValue('Withdrawals Made', 0, type: CalcValueType.integer),
      ],
    ),
    'simple_interest': CalcResult(
      [
        CalcValue('Simple Interest', 0),
        CalcValue('Total Amount', 0),
        CalcValue('Principal', 0),
      ],
    ),
    'nps': CalcResult(
      [
        CalcValue('Projected NPS Corpus', 0),
        CalcValue('Lumpsum Amount', 0),
        CalcValue('Annuity Purchase Amount', 0),
        CalcValue('Illustrative Monthly Pension', 0),
      ],
    ),
    'rd': CalcResult(
      [
        CalcValue('Estimated Maturity', 0),
        CalcValue('Contributions', 0),
        CalcValue('Interest Earned', 0),
      ],
    ),
    'home_affordability': CalcResult(
      [
        CalcValue('Estimated Affordable Home Price', 0),
        CalcValue('Loan Capacity', 0),
        CalcValue('Affordable New EMI', 0),
        CalcValue('Down Payment', 0),
      ],
    ),
    'retirement': CalcResult(
      [
        CalcValue('Required Retirement Corpus', 0),
        CalcValue('Projected Corpus', 0),
        CalcValue('Expected Shortfall', 0),
        CalcValue('Monthly Expense At Retirement', 0),
        CalcValue('Years to Retirement', 0, type: CalcValueType.integer),
      ],
    ),
    'net_worth': CalcResult(
      [
        CalcValue('Net Worth', 0),
        CalcValue('Total Assets', 0),
        CalcValue('Total Liabilities', 0),
      ],
    ),
    'monthly_budget': CalcResult(
      [
        CalcValue('Planned Savings', 0),
        CalcValue('Needs Budget', 0),
        CalcValue('Wants Budget', 0),
        CalcValue('Current Unspent Income', 0),
        CalcValue('Unallocated Percentage', 0, type: CalcValueType.percent),
      ],
    ),
    'financial_simulator': CalcResult(
      [
        CalcValue('30-Day Balance With EMI', 0),
        CalcValue('30-Day Balance If Cash Purchase', 0),
        CalcValue('Loan EMI', 0),
        CalcValue('Total Loan Interest', 0),
      ],
    ),
    'price_comparison': CalcResult(
      [
        CalcValue('Package A Unit Price', 0),
        CalcValue('Package B Unit Price', 0),
        CalcValue('Better Value (1=A, 2=B)', 0, type: CalcValueType.integer),
        CalcValue('Savings Per Unit', 0),
      ],
    ),
    'electricity_cost': CalcResult(
      [
        CalcValue('Monthly Electricity Cost', 0),
        CalcValue('Daily Electricity Cost', 0),
        CalcValue('Monthly Units (kWh)', 0, type: CalcValueType.decimal),
      ],
    ),
    'fuel_cost': CalcResult(
      [
        CalcValue('Monthly Fuel Cost', 0),
        CalcValue('Daily Fuel Cost', 0),
        CalcValue('Annual Fuel Cost', 0),
        CalcValue('Monthly Fuel Consumption', 0, type: CalcValueType.decimal),
      ],
    ),
    'percentage': CalcResult(
      [
        CalcValue('Calculated Result', 0),
      ],
    ),
    'discount': CalcResult(
      [
        CalcValue('Final Price', 0),
        CalcValue('Total Savings', 0),
      ],
    ),
    'gold_purchase': CalcResult(
      [
        CalcValue('Estimated Final Price', 0),
        CalcValue('Gold Base Value', 0),
        CalcValue('Wastage Charge', 0),
        CalcValue('Making Charge', 0),
        CalcValue('GST', 0),
      ],
    ),
    'currency_converter': CalcResult(
      [
        CalcValue('Converted Amount (Target Currency)', 0, type: CalcValueType.decimal),
        CalcValue('Exchange Rate Used', 0, type: CalcValueType.decimal),
      ],
    ),
  };

  static bool hasTemplate(String calculatorId) => _templates.containsKey(calculatorId);

  static CalcResult forId(String calculatorId) =>
      _templates[calculatorId] ?? const CalcResult([CalcValue('Result', 0)]);
}

// ============================================================================
// FILE: calculators/core/calculator_engine.dart
// ============================================================================

class CalcAttempt {
  final CalcResult? result;
  final Map<String, String> fieldErrors;
  final String? message;

  const CalcAttempt({this.result, this.fieldErrors = const {}, this.message});
  bool get valid => result != null && fieldErrors.isEmpty && message == null;
}

class CalculatorEngine {
  const CalculatorEngine();

  CalcAttempt evaluate(CalculatorDefinition definition, Map<String, String> raw) {
    final parsed = <String, double>{};
    final errors = <String, String>{};
    for (final field in definition.fields) {
      final input = (raw[field.key] ?? field.initial ?? '').trim().replaceAll(',', '');
      if (input.isEmpty) {
        if (field.optional) {
          parsed[field.key] = 0;
        } else {
          errors[field.key] = 'This field is required.';
        }
        continue;
      }
      // Reject whitespace-only, nonfinite, values with currency symbols, etc.
      final number = double.tryParse(input);
      if (number == null || !number.isFinite) {
        errors[field.key] = 'Enter a valid number.';
        continue;
      }
      if (field.type == CalcFieldType.integer && number != number.truncateToDouble()) {
        errors[field.key] = 'Enter a whole number.';
      } else if (field.type == CalcFieldType.choice &&
          !field.options.any((option) => option.value == number)) {
        errors[field.key] = 'Choose a valid option.';
      } else if (number < field.min || number > field.max) {
        errors[field.key] = 'Enter a value from ${field.min} to ${field.max}.';
      } else {
        parsed[field.key] = number;
      }
    }
    if (errors.isNotEmpty) return CalcAttempt(fieldErrors: errors);
    try {
      final result = definition.calculate(Map.unmodifiable(parsed));
      if (result.values.isEmpty || result.values.any((item) =>
          !item.value.isFinite || item.value.abs() > 1e18) ||
          result.breakdown.any((item) => !item.value.isFinite)) {
        return const CalcAttempt(message: 'This calculation exceeds supported limits. Reduce the input values.');
      }
      return CalcAttempt(result: result);
    } on CalculatorValidationException catch (e) {
      return CalcAttempt(message: e.message);
    } on RangeError {
      return const CalcAttempt(message: 'A calculation value is outside the supported range.');
    } on FormatException {
      return const CalcAttempt(message: 'A calculation contains an invalid number format.');
    } catch (_) {
      // Never expose internal exceptions or stack traces to an end-user.
      return const CalcAttempt(message: 'Calculation failed. Check the values and try again.');
    }
  }
}

// ============================================================================
// FILE: calculators/core/calculator_registry.dart
// ============================================================================

class CalculatorRegistry {
  static final List<CalculatorDefinition> all = List.unmodifiable([
    ...loanDebtCalculators,
    ...savingsInvestmentCalculators,
    ...taxSalaryCalculators,
   ...financialPlanningCalculators,
    ...dailyFinanceCalculators,
  ]);
  static final Map<String, CalculatorDefinition> _definitions = {
    for (final definition in all) definition.id: definition,
  };
  static CalculatorDefinition? byId(String id) => _definitions[id];
}

// ============================================================================
// FILE: calculators/core/calculators_definition.dart
// ============================================================================

enum CalcFieldType { decimal, integer, choice }
enum CalcValueType { currency, percent, decimal, integer, months }

class CalcOption {
  final double value;
  final String label;
  const CalcOption(this.value, this.label);
}

class CalcField {
  final String key;
  final String label;
  final CalcFieldType type;
  final double min;
  final double max;
  final String? initial;
  final bool optional;
  final List<CalcOption> options;
  final String? hint;

  const CalcField({
    required this.key,
    required this.label,
    this.type = CalcFieldType.decimal,
    this.min = 0,
    this.max = 1000000000000,
    this.initial,
    this.optional = false,
    this.options = const [],
    this.hint,
  });
}

// Compact field constructors to keep 46 calculator modules readable.
CalcField amount(String key, String label, {double min = 0, double max = 1000000000000,
    String? initial, bool optional = false}) => CalcField(
  key: key, label: label, min: min, max: max,
  initial: initial, optional: optional, hint: 'Enter amount',
);
CalcField rate(String key, String label, {double min = 0, double max = 100,
    String? initial, bool optional = false}) => CalcField(
  key: key, label: label, min: min, max: max,
  initial: initial, optional: optional, hint: 'Enter percentage',
);
CalcField count(String key, String label, {double min = 1, double max = 600,
    String? initial, bool optional = false}) => CalcField(
  key: key, label: label, type: CalcFieldType.integer,
  min: min, max: max, initial: initial, optional: optional, hint: 'Enter whole number',
);
CalcField numeric(String key, String label, {double min = 0, double max = 1000000000000,
    String? initial, bool optional = false}) => CalcField(
  key: key, label: label, min: min, max: max, initial: initial, optional: optional,
);
CalcField select(String key, String label, List<CalcOption> options, {String? initial}) => CalcField(
  key: key, label: label, type: CalcFieldType.choice,
  options: options, initial: initial ?? options.first.value.toString(),
);

class CalcValue {
  final String label;
  final double value;
  final CalcValueType type;
  const CalcValue(this.label, this.value, {this.type = CalcValueType.currency});
}

class CalcResult {
  final List<CalcValue> values;
  final String explanation;
  final List<CalcValue> breakdown;

  const CalcResult(this.values, {
    this.explanation = '',
    this.breakdown = const [],
  });
}

typedef CalculationFunction = CalcResult Function(Map<String, double> inputs);

class CalculatorDefinition {
  final String id;
  final String title;
  final String description;
  final CalculatorCategory category;
  final IconData icon;
  final List<CalcField> fields;
  final CalculationFunction calculate;
  final String assumptions;

  const CalculatorDefinition({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.icon,
    required this.fields,
    required this.calculate,
    this.assumptions = 'Illustrative estimate. Actual terms may differ.',
  });

  CalculatorTopic get topic => CalculatorTopic(
    id: id, title: title, description: description,
    category: category, icon: icon,
  );
}

class CalculatorValidationException implements Exception {
  final String message;
  const CalculatorValidationException(this.message);

  @override
  String toString() => message;
}

String formatCalcValue(CalcValue item) {
  final value = item.value;
  if (!value.isFinite) return 'â€”';
  switch (item.type) {
    case CalcValueType.currency:
      return 'â‚¹${_indianNumber(value, 2)}';
    case CalcValueType.percent:
      return '${value.toStringAsFixed(2)}%';
    case CalcValueType.integer:
      return value.toStringAsFixed(0);
    case CalcValueType.months:
      return '${value.toStringAsFixed(0)} months';
    case CalcValueType.decimal:
      return value.toStringAsFixed(2);
  }
}

String _indianNumber(double value, int fractionDigits) {
  final fixed = value.abs().toStringAsFixed(fractionDigits);
  final components = fixed.split('.');
  final digits = components[0];
  String grouped;
  if (digits.length <= 3) {
    grouped = digits;
  } else {
    final tail = digits.substring(digits.length - 3);
    final leading = digits.substring(0, digits.length - 3);
    final parts = <String>[];
    for (var index = leading.length; index > 0; index -= 2) {
      final begin = index >= 2 ? index - 2 : 0;
      parts.insert(0, leading.substring(begin, index));
    }
    grouped = '${parts.join(',')},$tail';
  }
  return '${value < 0 ? '-' : ''}$grouped.${components[1]}';
}

// ============================================================================
// FILE: calculators/core/math_utils.dart
// ============================================================================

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
    // Marginal relief for the threshold immediately above â‚¹12 lakh.
    tax = math.min(tax, taxable - 1200000);
  }
  return tax * 1.04;
}

double oldTaxEstimate(double taxable) {
  var tax = taxSlabs(taxable, oldTaxBrackets);
  if (taxable <= 500000) tax = nonNegative(tax - math.min(tax, 12500));
  return tax * 1.04;
}

// ============================================================================
// FILE: calculators/daily_finance/currency_converter/currency_converter.dart
// ============================================================================

CalcResult calculateCurrencyConverter(Map<String, double> v) {
final converted=v['amount']!*v['rate']!;
  return CalcResult([
    CalcValue('Converted Amount (Target Currency)',converted,type:CalcValueType.decimal),
    CalcValue('Exchange Rate Used',v['rate']!,type:CalcValueType.decimal),
  ],explanation:'Uses your entered exchange rate, NOT live FX data; excludes conversion fees.');
}

final currencyConverterDefinition = CalculatorDefinition(
  id: 'currency_converter',
  title: 'Currency Converter',
  description: 'Convert amounts between currencies using a user-entered exchange rate.',
  category: CalculatorCategory.dailyFinance,
  icon: LucideIcons.arrowLeftRight,
  fields: [
    amount('amount', 'Source Amount', min: 0.01),
    numeric('rate', 'Target Units per Source Unit', min: 0.00000001, max: 1000000000),
  ],
  calculate: calculateCurrencyConverter,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/daily_finance/daily_finance_registry.dart
// ============================================================================


final dailyFinanceCalculators = <CalculatorDefinition>[
  discountDefinition,
  percentageDefinition,
  fuelCostDefinition,
  electricityCostDefinition,
  currencyConverterDefinition,
  priceComparisonDefinition,
  goldPurchaseDefinition,
];

// ============================================================================
// FILE: calculators/daily_finance/discount/discount.dart
// ============================================================================

CalcResult calculateDiscount(Map<String, double> v) {
final amount=v['price']!*v['discount']!/100+v['flat']!;
  if(amount>v['price']!) throw const CalculatorValidationException('Discounts cannot exceed the marked price.');
  return CalcResult([
    CalcValue('Final Price',v['price']!-amount),CalcValue('Total Savings',amount),
  ]);
}

final discountDefinition = CalculatorDefinition(
  id: 'discount',
  title: 'Discount Calculator',
  description: 'Calculate final price and savings after percentage discount.',
  category: CalculatorCategory.dailyFinance,
  icon: LucideIcons.percent,
  fields: [
    amount('price', 'Marked Price', min: 0.01),
    rate('discount', 'Discount (%)', initial: '10'),
    amount('flat', 'Additional Flat Discount', initial: '0'),
  ],
  calculate: calculateDiscount,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/daily_finance/electricity_cost/electricity_cost.dart
// ============================================================================

CalcResult calculateElectricityCost(Map<String, double> v) {
final kwh=v['watts']!*v['hours']!/1000;
  return CalcResult([
    CalcValue('Monthly Electricity Cost',kwh*v['days']!*v['unitRate']!),
    CalcValue('Daily Electricity Cost',kwh*v['unitRate']!),
    CalcValue('Monthly Units (kWh)',kwh*v['days']!,type:CalcValueType.decimal),
  ],explanation:'Uses a flat price per kWh; tiered tariffs, taxes and fixed charges are excluded.');
}

final electricityCostDefinition = CalculatorDefinition(
  id: 'electricity_cost',
  title: 'Electricity Cost Calculator',
  description: 'Calculate daily and monthly appliance electricity costs.',
  category: CalculatorCategory.dailyFinance,
  icon: LucideIcons.zap,
  fields: [
    numeric('watts', 'Appliance Power (Watts)', min: 0.01),
    numeric('hours', 'Daily Usage (Hours)', min: 0.01, max: 24),
    amount('unitRate', 'Price per kWh', min: 0.01),
    count('days', 'Days per Month', max: 31, initial: '30'),
  ],
  calculate: calculateElectricityCost,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/daily_finance/fuel_cost/fuel_cost.dart
// ============================================================================

CalcResult calculateFuelCost(Map<String, double> v) {
final daily=v['km']!/v['efficiency']!*v['price']!;
  return CalcResult([
    CalcValue('Monthly Fuel Cost',daily*v['days']!),CalcValue('Daily Fuel Cost',daily),
    CalcValue('Annual Fuel Cost',daily*v['days']!*12),
    CalcValue('Monthly Fuel Consumption',v['km']!/v['efficiency']!*v['days']!,type:CalcValueType.decimal),
  ],explanation:'Assumes stable fuel price, travel distance and vehicle efficiency.');
}

final fuelCostDefinition = CalculatorDefinition(
  id: 'fuel_cost',
  title: 'Fuel Cost Calculator',
  description: 'Calculate daily, monthly and annual commuting fuel expenses.',
  category: CalculatorCategory.dailyFinance,
  icon: LucideIcons.fuel,
  fields: [
    numeric('km', 'Daily Travel Distance (km)', min: 0.01),
    numeric('efficiency', 'Fuel Efficiency (km/litre)', min: 0.01),
    amount('price', 'Price per Litre', min: 0.01),
    count('days', 'Commuting Days per Month', min: 1, max: 31, initial: '22'),
  ],
  calculate: calculateFuelCost,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/daily_finance/gold_purchase/gold_purchase.dart
// ============================================================================

CalcResult calculateGoldPurchase(Map<String, double> v) {
final gold=v['grams']!*v['gramRate']!;
  final wastage=gold*v['wastage']!/100;
  final making=gold*v['makingPct']!/100+v['makingFlat']!;
  final taxable=gold+wastage+making;
  final gst=taxable*v['gst']!/100;
  return CalcResult([
    CalcValue('Estimated Final Price',taxable+gst),CalcValue('Gold Base Value',gold),
    CalcValue('Wastage Charge',wastage),CalcValue('Making Charge',making),
    CalcValue('GST',gst),
  ],explanation:'Check jeweller invoice, purity, stone charges and applicable GST treatment; this model applies one GST rate to all listed charges.');
}

final goldPurchaseDefinition = CalculatorDefinition(
  id: 'gold_purchase',
  title: 'Gold Purchase Calculator',
  description: 'Estimate gold value, making and wastage charges, GST and final price.',
  category: CalculatorCategory.dailyFinance,
  icon: LucideIcons.coins,
  fields: [
    numeric('grams', 'Gold Weight (Grams)', min: 0.001, max: 100000),
    amount('gramRate', 'Gold Rate per Gram', min: 0.01),
    rate('wastage', 'Wastage (%)', initial: '0'),
    rate('makingPct', 'Making Charges (%)', initial: '0'),
    amount('makingFlat', 'Flat Making Charges', initial: '0'),
    rate('gst', 'GST Rate (%)', initial: '3'),
  ],
  calculate: calculateGoldPurchase,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/daily_finance/percentage/percentage.dart
// ============================================================================

CalcResult calculatePercentage(Map<String, double> v) {
final mode=v['mode']!;
  final value=mode==0?v['a']!*v['b']!/100 : mode==1? ratioPct(v['a']!,v['b']!) : ratioPct(v['a']!-v['b']!,v['b']!);
  return CalcResult([
    CalcValue('Calculated Result',value,type:mode==0?CalcValueType.decimal:CalcValueType.percent),
  ],explanation: mode==0?'A% of B':mode==1?'A is what percent of B':'Percentage change from B (old) to A (new)');
}

final percentageDefinition = CalculatorDefinition(
  id: 'percentage',
  title: 'Percentage Calculator',
  description: 'Perform quick percentage-of and ratio percentage calculations.',
  category: CalculatorCategory.dailyFinance,
  icon: LucideIcons.calculator,
  fields: [
    select('mode', 'Calculation Mode', const [CalcOption(0, 'Percent of an Amount'), CalcOption(1, 'A as % of B'), CalcOption(2, 'Percentage Change')]),
    numeric('a', 'First Number / Percentage', max: 1000000000000),
    numeric('b', 'Second Number / Base', min: 0.01),
  ],
  calculate: calculatePercentage,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/daily_finance/price_comparison/price_comparison.dart
// ============================================================================

CalcResult calculatePriceComparison(Map<String, double> v) {
final a=v['p1']!/v['q1']!;
  final b=v['p2']!/v['q2']!;
  return CalcResult([
    CalcValue('Package A Unit Price',a),CalcValue('Package B Unit Price',b),
    CalcValue('Better Value (1=A, 2=B)',a<=b?1:2,type:CalcValueType.integer),
    CalcValue('Savings Per Unit',(a-b).abs()),
  ],explanation:'Compare quantities using the same measurement unit (e.g., both grams or both litres).');
}

final priceComparisonDefinition = CalculatorDefinition(
  id: 'price_comparison',
  title: 'Price Comparison Calculator',
  description: 'Compare unit prices across two package sizes to find better value.',
  category: CalculatorCategory.dailyFinance,
  icon: LucideIcons.scale,
  fields: [
    amount('p1', 'Package A Price', min: 0.01),
    numeric('q1', 'Package A Quantity', min: 0.000001),
    amount('p2', 'Package B Price', min: 0.01),
    numeric('q2', 'Package B Quantity', min: 0.000001),
  ],
  calculate: calculatePriceComparison,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/financial_planning/financial_planning_registry.dart
// ============================================================================



final financialPlanningCalculators = <CalculatorDefinition>[
  homeAffordabilityDefinition,
  monthlyBudgetDefinition,
  netWorthDefinition,
  financialSimulatorDefinition,
  retirementDefinition,
];

// ============================================================================
// FILE: calculators/financial_planning/financial_simulator/financial_simulator.dart
// ============================================================================

CalcResult calculateFinancialSimulator(Map<String, double> v) {
if(v['down']!>=v['price']!) throw const CalculatorValidationException('Down payment must be less than the purchase price.');
  final monthlyEmi=loanEmi(v['price']!-v['down']!,v['apr']!,v['months']!.toInt());
  final cashOption=v['cash']!+v['inflow']!-v['expenses']!-v['price']!;
  final emiOption=v['cash']!+v['inflow']!-v['expenses']!-v['down']!-monthlyEmi;
  return CalcResult([
    CalcValue('30-Day Balance With EMI',emiOption),CalcValue('30-Day Balance If Cash Purchase',cashOption),
    CalcValue('Loan EMI',monthlyEmi),
    CalcValue('Total Loan Interest',monthlyEmi*v['months']!-(v['price']!-v['down']!)),
  ],explanation:'Only a 30-day cash position comparison; financing has long-term obligations and may carry extra fees.');
}

final financialSimulatorDefinition = CalculatorDefinition(
  id: 'financial_simulator',
  title: 'Financial Simulator',
  description: 'Compare a cash purchase and EMI financing against 30-day cash flow.',
  category: CalculatorCategory.financialPlanning,
  icon: LucideIcons.arrowLeftRight,
  fields: [
    amount('cash', 'Available Cash', min: 0),
    amount('price', 'Purchase Price', min: 0.01),
    amount('inflow', 'Expected Next 30-Day Inflows'),
    amount('expenses', 'Other Next 30-Day Expenses'),
    amount('down', 'Financed Option Down Payment'),
    rate('apr', 'Loan Annual Rate (%)', initial: '12'),
    count('months', 'Loan Tenure (Months)', max: 600),
  ],
  calculate: calculateFinancialSimulator,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/financial_planning/home_affordability/home_affordability.dart
// ============================================================================

CalcResult calculateHomeAffordability(Map<String, double> v) {
final emiCapacity=nonNegative(v['income']!*v['foir']!/100-v['existing']!);
  final perUnit=loanEmi(1,v['apr']!,v['years']!.toInt()*12);
  final mortgage=emiCapacity/perUnit;
  final homePrice=nonNegative(mortgage+v['down']!-v['closing']!);
  return CalcResult([
    CalcValue('Estimated Affordable Home Price',homePrice),CalcValue('Loan Capacity',mortgage),
    CalcValue('Affordable New EMI',emiCapacity),CalcValue('Down Payment',v['down']!),
  ],explanation:'Simple FOIR affordability estimate, not a lender eligibility decision. Closing costs are deducted from available purchase budget.');
}

final homeAffordabilityDefinition = CalculatorDefinition(
  id: 'home_affordability',
  title: 'Home Affordability Calculator',
  description: 'Estimate affordable home price based on income and down payment.',
  category: CalculatorCategory.financialPlanning,
  icon: LucideIcons.house,
  fields: [
    amount('income', 'Monthly Take-Home Income', min: 0.01),
    amount('existing', 'Existing Monthly EMIs'),
    rate('foir', 'Maximum EMI-to-Income Ratio (%)', min: 1, max: 90, initial: '40'),
    rate('apr', 'Mortgage Annual Rate (%)', initial: '8.5'),
    count('years', 'Loan Years', max: 50),
    amount('down', 'Available Down Payment'),
    amount('closing', 'Estimated Closing / Stamp Charges'),
  ],
  calculate: calculateHomeAffordability,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/financial_planning/monthly_budget/monthly_budget.dart
// ============================================================================

CalcResult calculateMonthlyBudget(Map<String, double> v) {
final percentTotal=v['needs']!+v['wants']!+v['savings']!;
  if(percentTotal>100.000001) throw const CalculatorValidationException('Needs + wants + savings percentages must not exceed 100%.');
  final projectedSave=v['income']!*v['savings']!/100;
  final cashRemaining=v['income']!-v['actualNeeds']!-v['actualWants']!;
  return CalcResult([
    CalcValue('Planned Savings',projectedSave),CalcValue('Needs Budget',v['income']!*v['needs']!/100),
    CalcValue('Wants Budget',v['income']!*v['wants']!/100),
    CalcValue('Current Unspent Income',cashRemaining),
    CalcValue('Unallocated Percentage',100-percentTotal,type:CalcValueType.percent),
  ],explanation:'Budget allocation is customizable; negative remaining means you have spent more than income.');
}

final monthlyBudgetDefinition = CalculatorDefinition(
  id: 'monthly_budget',
  title: 'Monthly Budget Calculator',
  description: 'Analyze Needs, Wants, and Savings allocation against income.',
  category: CalculatorCategory.financialPlanning,
  icon: LucideIcons.wallet,
  fields: [
    amount('income', 'Monthly Take-Home Income', min: 0.01),
    rate('needs', 'Needs Allocation (%)', initial: '50'),
    rate('wants', 'Wants Allocation (%)', initial: '30'),
    rate('savings', 'Savings Allocation (%)', initial: '20'),
    amount('actualNeeds', 'Actual Needs Spending', initial: '0'),
    amount('actualWants', 'Actual Wants Spending', initial: '0'),
  ],
  calculate: calculateMonthlyBudget,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/financial_planning/net_worth/net_worth.dart
// ============================================================================

CalcResult calculateNetWorth(Map<String, double> v) {
final assets=v['cash']!+v['investments']!+v['property']!;
  final debts=v['loans']!+v['cards']!+v['other']!;
  return CalcResult([
    CalcValue('Net Worth',assets-debts),CalcValue('Total Assets',assets),
    CalcValue('Total Liabilities',debts),
  ],explanation:'Enter realistic market values and liabilities as of the same date.');
}

final netWorthDefinition = CalculatorDefinition(
  id: 'net_worth',
  title: 'Net Worth Calculator',
  description: 'Calculate total assets minus total liabilities.',
  category: CalculatorCategory.financialPlanning,
  icon: LucideIcons.landmark,
  fields: [
    amount('cash', 'Cash & Bank'),
    amount('investments', 'Investments'),
    amount('property', 'Property & Other Assets'),
    amount('loans', 'Outstanding Loans'),
    amount('cards', 'Credit Card Balances'),
    amount('other', 'Other Liabilities'),
  ],
  calculate: calculateNetWorth,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/financial_planning/retirement/retirement.dart
// ============================================================================

CalcResult calculateRetirement(Map<String, double> v) {
final age=v['age']!.toInt();
  final retire=v['retire']!.toInt();
  final life=v['life']!.toInt();
  if(retire<=age || life<=retire) throw const CalculatorValidationException('Require current age < retirement age < planning end age.');
  final before=retire-age;
  final after=life-retire;
  final expenseAtRet=v['expenses']!*power(1+v['inflation']!/100,before);
  var needed=0.0;
  for(var year=0;year<after;year++) {
    needed+=12*expenseAtRet*power(1+v['inflation']!/100,year)/power(1+v['postReturn']!/100,year+1);
  }
  final projected=futureValueMonthly(v['monthly']!,v['preReturn']!,before*12,opening:v['current']!);
  return CalcResult([
    CalcValue('Required Retirement Corpus',needed),CalcValue('Projected Corpus',projected),
    CalcValue('Expected Shortfall',nonNegative(needed-projected)),
    CalcValue('Monthly Expense At Retirement',expenseAtRet),
    CalcValue('Years to Retirement',before.toDouble(),type:CalcValueType.integer),
  ],explanation:'Assumes steady returns/inflation and annual retirement withdrawals. Returns are not guaranteed; exclude taxes and sequence-of-return risks.');
}

final retirementDefinition = CalculatorDefinition(
  id: 'retirement',
  title: 'Retirement & Future Wealth Planner',
  description: 'Project retirement savings and estimate the corpus needed to fund retirement.',
  category: CalculatorCategory.financialPlanning,
  icon: LucideIcons.piggyBank,
  fields: [
    count('age', 'Current Age', min: 18, max: 90),
    count('retire', 'Retirement Age', min: 19, max: 95, initial: '60'),
    count('life', 'Planning Age Until', min: 20, max: 110, initial: '85'),
    amount('expenses', 'Current Monthly Retirement Expenses', min: 0.01),
    rate('inflation', 'Expected Inflation (%)', initial: '6'),
    rate('preReturn', 'Pre-Retirement Annual Return (%)', initial: '8'),
    rate('postReturn', 'Post-Retirement Annual Return (%)', initial: '6'),
    amount('current', 'Current Invested Corpus', initial: '0'),
    amount('monthly', 'Monthly Retirement Investment', initial: '0'),
  ],
  calculate: calculateRetirement,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/loan_debt/credit_card_minimum/credit_card_minimum.dart
// ============================================================================

CalcResult calculateCreditCardMinimum(Map<String, double> v) {
var balance=v['balance']!;
  final r=annualToMonthly(v['apr']!);
  var interest=0.0;
  var paid=0.0;
  var months=0;
  while(balance>0.000001 && months<v['maxMonths']!.toInt()) {
    final monthlyInterest=balance*r;
    final due=balance+monthlyInterest;
    final payment=math.min(due,math.max(v['floor']!, balance*v['minimumPct']!/100));
    if (payment<=monthlyInterest && due>payment) throw const CalculatorValidationException('Minimum payment does not cover interest; balance will not reduce.');
    balance=nonNegative(due-payment);
    interest+=monthlyInterest;
    paid+=payment;
    months++;
  }
  return CalcResult([
    CalcValue('Simulated Months', months.toDouble(),type:CalcValueType.months),
    CalcValue('Interest Paid',interest),CalcValue('Remaining Balance',balance),
    CalcValue('Total Payments',paid),
  ], explanation: 'Issuer minimum-payment policies and new spending may differ.');
}

final creditCardMinimumDefinition = CalculatorDefinition(
  id: 'credit_card_minimum',
  title: 'Credit Card Minimum Payment Calculator',
  description: 'Estimate card payoff using your minimum-payment percentage and floor.',
  category: CalculatorCategory.loanDebt,
  icon: LucideIcons.creditCard,
  fields: [
    amount('balance', 'Card Balance', min: 0.01),
    rate('apr', 'Annual Interest Rate (%)', initial: '36'),
    rate('minimumPct', 'Minimum Payment (%)', min: 0.01, initial: '5'),
    amount('floor', 'Minimum Payment Floor', min: 0.01, initial: '200'),
    count('maxMonths', 'Maximum Months to Simulate', max: 1200, initial: '600'),
  ],
  calculate: calculateCreditCardMinimum,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/loan_debt/credit_card_payoff/credit_card_payoff.dart
// ============================================================================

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

// ============================================================================
// FILE: calculators/loan_debt/credit_utilization/credit_utilization.dart
// ============================================================================

CalcResult calculateCreditUtilization(Map<String, double> v) {
return CalcResult([
    CalcValue('Credit Utilization',ratioPct(v['used']!,v['limit']!),type:CalcValueType.percent),
    CalcValue('Available Limit',v['limit']!-v['used']!),
    CalcValue('Used Credit',v['used']!),
  ],explanation:'Utilization can exceed 100% if the balance exceeds the assigned limit.');
}

final creditUtilizationDefinition = CalculatorDefinition(
  id: 'credit_utilization',
  title: 'Credit Card Utilization Calculator',
  description: 'Calculate your credit utilization and remaining available limit.',
  category: CalculatorCategory.loanDebt,
  icon: LucideIcons.creditCard,
  fields: [
    amount('limit', 'Total Credit Limit', min: 0.01),
    amount('used', 'Outstanding Card Balance'),
  ],
  calculate: calculateCreditUtilization,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/loan_debt/debt_to_income/debt_to_income.dart
// ============================================================================

CalcResult calculateDebtToIncome(Map<String, double> v) {
final monthly = v['emi']!+v['cards']!;
  return CalcResult([
    CalcValue('Debt-to-Income Ratio', ratioPct(monthly,v['income']!),type:CalcValueType.percent),
    CalcValue('Total Monthly Debt', monthly), CalcValue('Income After Debt', v['income']!-monthly),
  ], explanation: 'A simple gross-income DTI estimate; lending standards may use different income definitions.');
}

final debtToIncomeDefinition = CalculatorDefinition(
  id: 'debt_to_income',
  title: 'Debt-to-Income Calculator',
  description: 'Calculate the percentage of monthly income used for debt repayments.',
  category: CalculatorCategory.loanDebt,
  icon: LucideIcons.creditCard,
  fields: [
    amount('income', 'Gross Monthly Income', min: 0.01),
    amount('emi', 'Monthly Loan EMIs'),
    amount('cards', 'Monthly Card Debt Payments'),
  ],
  calculate: calculateDebtToIncome,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/loan_debt/emi/emi.dart
// ============================================================================



CalcResult calculateEmi(Map<String, double> values) {
  try {
    final principal = values['principal']!;
    final annualRate = values['apr']!;
    final tenure = values['tenure']!;
    final unit = values['unit']!;

    final schedule = const EmiScheduleService().calculate(
      principal: principal,
      annualRate: annualRate,
      tenure: tenure,
      unit: unit,
    );

    return CalcResult(
      [
        CalcValue('Monthly EMI', schedule.monthlyEmi),
        CalcValue('Principal Amount', principal),
        CalcValue('Total Interest', schedule.totalInterest),
        CalcValue('Total Repayment', schedule.totalRepayment),
      ],
      breakdown: [
        CalcValue('Principal', principal),
        CalcValue('Total Interest', schedule.totalInterest),
      ],
      explanation:
          'Reducing balance monthly compounding EMI formula.',
    );
  } on EmiScheduleException catch (error) {
    throw CalculatorValidationException(error.message);
  }
}

final emiDefinition = CalculatorDefinition(
  id: 'emi',
  title: 'EMI Calculator',
  description:
      'Calculate monthly loan EMI, total interest and repayment schedule.',
  category: CalculatorCategory.loanDebt,
  icon: LucideIcons.calculator,
  fields: [
    amount(
      'principal',
      'Loan Amount',
      min: 0.01,
      initial: '5600',
    ),
    rate(
      'apr',
      'Interest Rate (% p.a.)',
      initial: '7',
    ),
    numeric(
      'tenure',
      'Loan Tenure',
      min: 0.01,
      max: 600,
      initial: '5.5',
    ),
    select(
      'unit',
      'Tenure Unit',
      const [
        CalcOption(0, 'Months'),
        CalcOption(1, 'Years'),
      ],
      initial: '1',
    ),
  ],
  calculate: calculateEmi,
  assumptions:
      'Estimated reducing-balance EMI. '
      'Actual lender charges, rate changes and rounding may differ.',
);

// ============================================================================
// FILE: calculators/loan_debt/emi/emi_schedule_service.dart
// ============================================================================


class EmiScheduleException implements Exception {
  final String message;

  const EmiScheduleException(this.message);

  @override
  String toString() => message;
}

class EmiPaymentRow {
  final int month;
  final double emi;
  final double principalPaid;
  final double interestPaid;
  final double remainingBalance;

  const EmiPaymentRow({
    required this.month,
    required this.emi,
    required this.principalPaid,
    required this.interestPaid,
    required this.remainingBalance,
  });
}

class EmiSchedule {
  final int months;
  final double monthlyEmi;
  final double totalInterest;
  final double totalRepayment;
  final List<EmiPaymentRow> rows;

  const EmiSchedule({
    required this.months,
    required this.monthlyEmi,
    required this.totalInterest,
    required this.totalRepayment,
    required this.rows,
  });
}

class EmiScheduleService {
  const EmiScheduleService();

  // unit:
  // 0 = Months
  // 1 = Years

  static int monthsFromTenure(
    double tenure,
    double unit,
  ) {
    if (!tenure.isFinite || (unit != 0 && unit != 1)) {
      throw const EmiScheduleException(
        'Enter a valid loan tenure and unit.',
      );
    }

    final double rawMonths =
        unit == 1 ? tenure * 12 : tenure;

    if (!rawMonths.isFinite ||
        rawMonths < 1 ||
        rawMonths > 600) {
      throw const EmiScheduleException(
        'Loan tenure must be between 1 and 600 months.',
      );
    }

    final int months = rawMonths.round();

    if ((rawMonths - months).abs() > 0.00001) {
      throw const EmiScheduleException(
        'Tenure must represent whole months. '
        'Example: 5.5 years = 66 months.',
      );
    }

    return months;
  }

  EmiSchedule calculate({
    required double principal,
    required double annualRate,
    required double tenure,
    required double unit,
  }) {
    // Validate loan amount
    if (!principal.isFinite ||
        principal <= 0 ||
        principal > 1e12) {
      throw const EmiScheduleException(
        'Loan amount must be greater than zero '
        'and within supported limits.',
      );
    }

    // Validate annual interest rate
    if (!annualRate.isFinite ||
        annualRate < 0 ||
        annualRate > 100) {
      throw const EmiScheduleException(
        'Interest rate must be between 0% and 100%.',
      );
    }

    // Convert entered tenure into months
    final int months = monthsFromTenure(
      tenure,
      unit,
    );

    final double monthlyRate = annualRate / 1200;

    double monthlyEmi;

    // Calculate fixed monthly EMI
    if (monthlyRate == 0) {
      monthlyEmi = principal / months;
    } else {
      final double discount = math.pow(
        1 + monthlyRate,
        -months,
      ).toDouble();

      final double denominator = 1 - discount;

      // Handle extremely small rates safely
      if (denominator <= 1e-12) {
        monthlyEmi = principal / months;
      } else {
        monthlyEmi =
            principal * monthlyRate / denominator;
      }
    }

    if (!monthlyEmi.isFinite || monthlyEmi <= 0) {
      throw const EmiScheduleException(
        'Unable to calculate EMI. Check your inputs.',
      );
    }

    double remainingBalance = principal;
    double totalInterest = 0;
    double totalRepayment = 0;

    final List<EmiPaymentRow> paymentRows = [];

    // Generate ALL monthly payments
    for (int month = 1; month <= months; month++) {
      final double interestPaid =
          remainingBalance * monthlyRate;

      final double amountDue =
          remainingBalance + interestPaid;

      // Final EMI clears the remaining loan balance
      final double emi = month == months
          ? amountDue
          : math.min(monthlyEmi, amountDue);

      final double principalPaid = math.max(
        0.0,
        emi - interestPaid,
      );

      remainingBalance = math.max(
        0.0,
        remainingBalance - principalPaid,
      );

      // Clear tiny floating-point residuals
      if (remainingBalance < 1e-8) {
        remainingBalance = 0;
      }

      totalInterest += interestPaid;
      totalRepayment += emi;

      if (!remainingBalance.isFinite ||
          !totalInterest.isFinite ||
          !totalRepayment.isFinite) {
        throw const EmiScheduleException(
          'Calculation exceeded supported limits.',
        );
      }

      paymentRows.add(
        EmiPaymentRow(
          month: month,
          emi: emi,
          principalPaid: principalPaid,
          interestPaid: interestPaid,
          remainingBalance: remainingBalance,
        ),
      );
    }

    return EmiSchedule(
      months: months,
      monthlyEmi: monthlyEmi,
      totalInterest: totalInterest,
      totalRepayment: totalRepayment,
      rows: List<EmiPaymentRow>.unmodifiable(
        paymentRows,
      ),
    );
  }

  // Read values from your Riverpod form state
  EmiSchedule fromInputs(
    Map<String, String> inputs,
  ) {
    double read(String key, {String? fallback}) {
      final String raw = inputs[key] ?? fallback ?? '';

      final double? value = double.tryParse(
        raw.trim().replaceAll(',', ''),
      );

      if (value == null || !value.isFinite) {
        throw EmiScheduleException(
          'Enter a valid value for $key.',
        );
      }

      return value;
    }

    return calculate(
      principal: read('principal'),
      annualRate: read('apr'),
      tenure: read('tenure'),
      unit: read('unit', fallback: '1'),
    );
  }
}

// ============================================================================
// FILE: calculators/loan_debt/emi/emi_schedule_table.dart
// ============================================================================




const _green = Color(0xFF166534);
const _darkGreen = Color(0xFF064E3B);
const _mint = Color(0xFFECFDF5);
const _border = Color(0xFFE2E8F0);
const _orange = Color(0xFFD97706);

class EmiScheduleTable extends StatelessWidget {
  const EmiScheduleTable({
    super.key,
    required this.inputs,
  });

  final Map<String, String> inputs;

  String _money(double value) {
    return formatCalcValue(
      CalcValue('', value),
    );
  }

  @override
  Widget build(BuildContext context) {
    EmiSchedule schedule;

    // Validate the input and generate the schedule
    try {
      schedule = const EmiScheduleService()
          .fromInputs(inputs);
    } on EmiScheduleException catch (error) {
      return _errorMessage(error.message);
    } catch (_) {
      return _errorMessage(
        'Unable to generate the EMI repayment schedule.',
      );
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // =====================================
          // TABLE TITLE
          // =====================================
          Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'EMI Repayment Schedule',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: _darkGreen,
                    ),
                  ),
                ),
                Text(
                  '${schedule.months} Months',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: _green,
                  ),
                ),
              ],
            ),
          ),

          // =====================================
          // FULL TABLE - ALL MONTHS
          // =====================================
          LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: math.max(
                      850.0,
                      constraints.maxWidth,
                    ),
                  ),
                  child: DataTable(
                    showCheckboxColumn: false,
                    headingRowHeight: 48,
                    dataRowMinHeight: 44,
                    dataRowMaxHeight: 48,
                    horizontalMargin: 18,
                    columnSpacing: 24,

                    headingRowColor:
                        const WidgetStatePropertyAll(
                      _mint,
                    ),

                    columns: const [
                      DataColumn(
                        label: Text(
                          'MONTH',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _darkGreen,
                          ),
                        ),
                      ),
                      DataColumn(
                        numeric: true,
                        label: Text(
                          'EMI',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _darkGreen,
                          ),
                        ),
                      ),
                      DataColumn(
                        numeric: true,
                        label: Text(
                          'PRINCIPAL PAID',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _darkGreen,
                          ),
                        ),
                      ),
                      DataColumn(
                        numeric: true,
                        label: Text(
                          'INTEREST PAID',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _darkGreen,
                          ),
                        ),
                      ),
                      DataColumn(
                        numeric: true,
                        label: Text(
                          'BALANCE',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _darkGreen,
                          ),
                        ),
                      ),
                    ],

                    // Displays ALL monthly installments
                    // without pagination.
                    rows: [
                      for (final row in schedule.rows)
                        DataRow(
                          cells: [
                            DataCell(
                              Text(
                                'Month ${row.month}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: _darkGreen,
                                ),
                              ),
                            ),
                            DataCell(
                              Text(
                                _money(row.emi),
                                style: const TextStyle(
                                  color: _darkGreen,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            DataCell(
                              Text(
                                _money(row.principalPaid),
                                style: const TextStyle(
                                  color: _green,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            DataCell(
                              Text(
                                _money(row.interestPaid),
                                style: const TextStyle(
                                  color: _orange,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            DataCell(
                              Text(
                                _money(row.remainingBalance),
                                style: const TextStyle(
                                  color: _darkGreen,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              );
            },
          ),

          // =====================================
          // REPAYMENT SUMMARY
          // =====================================
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: const BoxDecoration(
              color: _mint,
              border: Border(
                top: BorderSide(color: _border),
              ),
            ),
            child: Wrap(
              spacing: 26,
              runSpacing: 12,
              children: [
                _summaryItem(
                  'TOTAL MONTHS',
                  '${schedule.rows.length}',
                ),
                _summaryItem(
                  'MONTHLY EMI',
                  _money(schedule.monthlyEmi),
                ),
                _summaryItem(
                  'TOTAL INTEREST',
                  _money(schedule.totalInterest),
                ),
                _summaryItem(
                  'TOTAL REPAYMENT',
                  _money(schedule.totalRepayment),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // SUMMARY LABEL
  // =====================================
  Widget _summaryItem(
    String title,
    String value,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Color(0xFF64748B),
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(
            color: _darkGreen,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  // =====================================
  // ERROR WIDGET
  // =====================================
  Widget _errorMessage(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFFECACA),
        ),
      ),
      child: Text(
        message,
        style: const TextStyle(
          color: Color(0xFFB91C1C),
          fontSize: 13,
        ),
      ),
    );
  }
}


// ============================================================================
// FILE: calculators/loan_debt/home_loan/home_loan.dart
// ============================================================================

CalcResult calculateHomeLoan(Map<String, double> v) {
if(v['down']! >= v['property']!) throw const CalculatorValidationException('Down payment must be less than the property price.');
  return loanResult(v['property']!-v['down']!,v['apr']!,v['years']!.toInt()*12,note:'Excludes stamp duty, insurance, taxes and lender fees.');
}

final homeLoanDefinition = CalculatorDefinition(
  id: 'home_loan',
  title: 'Home Loan Calculator',
  description: 'Calculate home loan EMI, total interest and amortization.',
  category: CalculatorCategory.loanDebt,
  icon: LucideIcons.house,
  fields: [
    amount('property', 'Property Price', min: 0.01),
    amount('down', 'Down Payment'),
    rate('apr', 'Loan Rate (%)', initial: '8.5'),
    count('years', 'Loan Tenure (Years)', max: 50),
  ],
  calculate: calculateHomeLoan,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/loan_debt/loan_comparison/loan_comparison.dart
// ============================================================================

CalcResult calculateLoanComparison(Map<String, double> v) {
final a = loanResult(v['p1']!,v['r1']!,v['m1']!.toInt());
  final b = loanResult(v['p2']!,v['r2']!,v['m2']!.toInt());
  final ai = a.values[2].value;
  final bi = b.values[2].value;
  return CalcResult([
    CalcValue('Offer A EMI', a.values[0].value), CalcValue('Offer B EMI', b.values[0].value),
    CalcValue('Offer A Interest', ai), CalcValue('Offer B Interest', bi),
    CalcValue('Interest Difference', (ai-bi).abs()),
    CalcValue('Lower-Interest Offer', ai<=bi ? 1 : 2, type: CalcValueType.integer),
  ], explanation: 'Different principal amounts or tenures are not directly equivalent; compare overall costs too.');
}

final loanComparisonDefinition = CalculatorDefinition(
  id: 'loan_comparison',
  title: 'Loan Comparison Calculator',
  description: 'Compare two loan offers side by side on EMI and total interest.',
  category: CalculatorCategory.loanDebt,
  icon: LucideIcons.scale,
  fields: [
    amount('p1', 'Offer A Principal', min: 0.01),
    rate('r1', 'Offer A Annual Rate (%)', initial: '9'),
    count('m1', 'Offer A Tenure (Months)', max: 600),
    amount('p2', 'Offer B Principal', min: 0.01),
    rate('r2', 'Offer B Annual Rate (%)', initial: '10'),
    count('m2', 'Offer B Tenure (Months)', max: 600),
  ],
  calculate: calculateLoanComparison,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/loan_debt/loan_debt_registry.dart
// ============================================================================

final loanDebtCalculators = <CalculatorDefinition>[
  emiDefinition,
  loanEligibilityDefinition,
  loanInterestDefinition,
  loanPrepaymentDefinition,
  loanComparisonDefinition,
  debtToIncomeDefinition,
  creditCardPayoffDefinition,
  creditCardMinimumDefinition,
  creditUtilizationDefinition,
  loanProcessingFeeDefinition,
  homeLoanDefinition,
  vehicleLoanDefinition,
];

// ============================================================================
// FILE: calculators/loan_debt/loan_eligibility/loan_eligibility.dart
// ============================================================================

CalcResult calculateLoanEligibility(Map<String, double> v) {
final affordable = nonNegative(v['income']! * v['foir']! / 100 - v['existing']!);
  final perRupeeEmi = loanEmi(1, v['apr']!, v['months']!.toInt());
  final eligibleLoan = perRupeeEmi == 0 ? 0.0 : affordable / perRupeeEmi;
  return CalcResult([
    CalcValue('Estimated Eligible Loan', eligibleLoan), CalcValue('Affordable EMI', affordable),
    CalcValue('Current EMI', v['existing']!), CalcValue('Target FOIR', v['foir']!, type: CalcValueType.percent),
  ], explanation: 'FOIR is a user-entered affordability assumption, not a bank approval.');
}

final loanEligibilityDefinition = CalculatorDefinition(
  id: 'loan_eligibility',
  title: 'Loan Eligibility Calculator',
  description: 'Estimate loan eligibility based on income and existing obligations.',
  category: CalculatorCategory.loanDebt,
  icon: LucideIcons.landmark,
  fields: [
    amount('income', 'Monthly Net Income', min: 0.01),
    amount('existing', 'Existing Monthly EMIs'),
    rate('foir', 'Maximum EMI-to-Income Ratio (%)', min: 1, max: 90, initial: '50'),
    rate('apr', 'Interest Rate (% p.a.)', initial: '9'),
    count('months', 'Loan Tenure (Months)', max: 600),
  ],
  calculate: calculateLoanEligibility,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/loan_debt/loan_interest/loan_interest.dart
// ============================================================================

CalcResult calculateLoanInterest(Map<String, double> v) {
return loanResult(v['principal']!, v['apr']!, v['months']!.toInt());
}

final loanInterestDefinition = CalculatorDefinition(
  id: 'loan_interest',
  title: 'Loan Interest Calculator',
  description: 'Calculate total loan interest and effective borrowing cost.',
  category: CalculatorCategory.loanDebt,
  icon: LucideIcons.percent,
  fields: [
    amount('principal', 'Principal Amount', min: 0.01),
    rate('apr', 'Interest Rate (% p.a.)', initial: '10'),
    count('months', 'Tenure (Months)', max: 600),
  ],
  calculate: calculateLoanInterest,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/loan_debt/loan_prepayment/loan_prepayment.dart
// ============================================================================

CalcResult calculateLoanPrepayment(Map<String, double> v) {
final original = amortize(v['principal']!, v['apr']!, v['months']!.toInt());
  final prepaid = amortize(v['principal']!, v['apr']!, v['months']!.toInt(), extraPayment: v['extra']!);
  return CalcResult([
    CalcValue('Interest Saved', nonNegative(original.interest-prepaid.interest)),
    CalcValue('New Monthly Payment', prepaid.monthlyEmi),
    CalcValue('Old Total Interest', original.interest),
    CalcValue('New Total Interest', prepaid.interest),
    CalcValue('Months Saved', (original.months-prepaid.months).toDouble(), type: CalcValueType.months),
  ], explanation: 'Assumes extra payment is made every month with no prepayment penalty.');
}

final loanPrepaymentDefinition = CalculatorDefinition(
  id: 'loan_prepayment',
  title: 'Loan Prepayment Calculator',
  description: 'Calculate interest savings through additional monthly repayments.',
  category: CalculatorCategory.loanDebt,
  icon: LucideIcons.trendingUp,
  fields: [
    amount('principal', 'Outstanding Principal', min: 0.01),
    rate('apr', 'Interest Rate (% p.a.)', initial: '9'),
    count('months', 'Remaining Tenure (Months)', max: 600),
    amount('extra', 'Extra Monthly Payment', min: 0),
  ],
  calculate: calculateLoanPrepayment,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/loan_debt/loan_processing_fee/loan_processing_fee.dart
// ============================================================================

CalcResult calculateLoanProcessingFee(Map<String, double> v) {
final processing=v['principal']!*v['feePct']!/100;
  final tax=processing*v['gst']!/100;
  final fees=processing+tax+v['fixed']!+v['other']!;
  final net=v['principal']!-fees;
  if(net<0) throw const CalculatorValidationException('Charges exceed the loan amount.');
  return CalcResult([
    CalcValue('Net Disbursement',net),CalcValue('Total Fees and Taxes',fees),
    CalcValue('Processing Fee',processing),CalcValue('GST on Processing Fee',tax),
  ],explanation:'Tax is applied to the processing fee, not the loan principal.');
}

final loanProcessingFeeDefinition = CalculatorDefinition(
  id: 'loan_processing_fee',
  title: 'Loan Processing Fee Calculator',
  description: 'Estimate loan fees, taxes, other charges and net disbursement.',
  category: CalculatorCategory.loanDebt,
  icon: LucideIcons.receipt,
  fields: [
    amount('principal', 'Sanctioned Loan', min: 0.01),
    rate('feePct', 'Processing Fee (%)', initial: '1'),
    rate('gst', 'GST on Fee (%)', initial: '18'),
    amount('fixed', 'Fixed Charges', initial: '0'),
    amount('other', 'Other Charges', initial: '0'),
  ],
  calculate: calculateLoanProcessingFee,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/loan_debt/vehicle_loan/vehicle_loan.dart
// ============================================================================

CalcResult calculateVehicleLoan(Map<String, double> v) {
if(v['down']! >= v['price']!) throw const CalculatorValidationException('Down payment must be less than vehicle price.');
  return loanResult(v['price']!-v['down']!,v['apr']!,v['months']!.toInt(),note:'Assumes reducing-balance financing without extra charges.');
}

final vehicleLoanDefinition = CalculatorDefinition(
  id: 'vehicle_loan',
  title: 'Vehicle Loan Calculator',
  description: 'Calculate car and bike loan monthly EMIs and interest.',
  category: CalculatorCategory.loanDebt,
  icon: LucideIcons.car,
  fields: [
    amount('price', 'On-Road Vehicle Price', min: 0.01),
    amount('down', 'Down Payment'),
    rate('apr', 'Annual Rate (%)', initial: '10'),
    count('months', 'Loan Tenure (Months)', max: 120),
  ],
  calculate: calculateVehicleLoan,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/savings_investment/cagr/cagr.dart
// ============================================================================



CalcResult calculateCagr(Map<String, double> values) {
  final beginningValue = values['start']!;
  final endingValue = values['end']!;
  final years = values['years']!;

  final annualGrowthRate =
      (power(endingValue / beginningValue, 1 / years) - 1) *
      100;

  final absoluteGain = endingValue - beginningValue;

  return CalcResult(
    [
      CalcValue(
        'CAGR',
        annualGrowthRate,
        type: CalcValueType.percent,
      ),
      CalcValue('Absolute Gain/Loss', absoluteGain),
      CalcValue('Beginning Value', beginningValue),
      CalcValue('Ending Value', endingValue),
    ],
    explanation:
        'Annualized compound growth based on starting '
        'and ending investment values, excluding intermediate cash flows.',
  );
}

final cagrDefinition = CalculatorDefinition(
  id: 'cagr',
  title: 'CAGR Calculator',
  description:
      'Calculate annualized compound growth rate of investments.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.trendingUp,
  fields: [
    amount(
      'start',
      'Beginning Value',
      min: 0.01,
    ),
    amount(
      'end',
      'Ending Value',
      min: 0.01,
    ),
    numeric(
      'years',
      'Investment Years',
      min: 0.01,
      max: 100,
    ),
  ],
  calculate: calculateCagr,
);

// ============================================================================
// FILE: calculators/savings_investment/chit_fund/chit_fund.dart
// ============================================================================



CalcResult calculateChitFund(Map<String, double> values) {
  final monthlyInstallment = values['installment']!;
  final months = values['months']!.toInt();
  final discountPercentage = values['discount']!;
  final commissionPercentage = values['commission']!;

  if (commissionPercentage > discountPercentage) {
    throw const CalculatorValidationException(
      'Organizer commission cannot exceed the auction discount.',
    );
  }

  final faceValue = monthlyInstallment * months;

  final discount =
      faceValue * discountPercentage / 100;

  final organizerCommission =
      faceValue * commissionPercentage / 100;

  final memberDividend =
      (discount - organizerCommission) / months;

  final auctionPayout = faceValue - discount;

  return CalcResult(
    [
      CalcValue('Face Value', faceValue),
      CalcValue('Illustrative Auction Payout', auctionPayout),
      CalcValue('Illustrative Member Dividend', memberDividend),
      CalcValue('Organizer Commission', organizerCommission),
    ],
    explanation:
        'Illustrative single-auction calculation only. '
        'Actual chit fund payments, dividends and payouts vary '
        'with the agreement and auction terms.',
  );
}

final chitFundDefinition = CalculatorDefinition(
  id: 'chit_fund',
  title: 'Chit Fund Calculator',
  description:
      'Estimate chit contributions, dividend and payout '
      'using your assumptions.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.piggyBank,
  fields: [
    amount(
      'installment',
      'Monthly Face Installment',
      min: 0.01,
    ),
    count(
      'months',
      'Number of Members/Months',
      max: 120,
    ),
    rate(
      'discount',
      'Auction Discount (%)',
      initial: '20',
    ),
    rate(
      'commission',
      'Organizer Commission (%)',
      initial: '5',
    ),
  ],
  calculate: calculateChitFund,
);

// ============================================================================
// FILE: calculators/savings_investment/compound_interest/compound_interest.dart
// ============================================================================



CalcResult calculateCompoundInterest(
  Map<String, double> values,
) {
  final principal = values['principal']!;
  final annualRate = values['rate']!;
  final years = values['years']!;
  final frequency = values['frequency']!;

  final maturityAmount = principal *
      power(
        1 + annualRate / (100 * frequency),
        frequency * years,
      );

  final interestEarned = maturityAmount - principal;

  return CalcResult(
    [
      CalcValue('Future Value', maturityAmount),
      CalcValue('Compound Interest', interestEarned),
      CalcValue('Principal', principal),
    ],
    breakdown: [
      CalcValue('Principal', principal),
      CalcValue('Interest', interestEarned),
    ],
    explanation:
        'Assumes a constant interest rate and '
        'the selected compounding frequency.',
  );
}

final compoundInterestDefinition = CalculatorDefinition(
  id: 'compound_interest',
  title: 'Compound Interest Calculator',
  description:
      'Calculate compound interest across customizable '
      'compounding frequencies.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.trendingUp,
  fields: [
    amount(
      'principal',
      'Principal',
      min: 0.01,
    ),
    rate(
      'rate',
      'Annual Rate (%)',
      initial: '8',
    ),
    count(
      'years',
      'Years',
      max: 100,
    ),
    select(
      'frequency',
      'Compounding Frequency',
      const [
        CalcOption(1, 'Annually'),
        CalcOption(2, 'Half-Yearly'),
        CalcOption(4, 'Quarterly'),
        CalcOption(12, 'Monthly'),
        CalcOption(365, 'Daily'),
      ],
      initial: '12',
    ),
  ],
  calculate: calculateCompoundInterest,
);

// ============================================================================
// FILE: calculators/savings_investment/epf/epf.dart
// ============================================================================



CalcResult calculateEpf(Map<String, double> values) {
  double corpus = values['opening']!;
  double totalContributions = 0;
  double monthlySalary = values['basic']!;

  final employeePercentage = values['employeePct']!;
  final employerPercentage = values['employerPct']!;
  final annualGrowth = values['growth']!;
  final annualInterest = values['rate']!;
  final years = values['years']!.toInt();

  final monthlyInterestRate = annualInterest / 1200;

  for (int year = 0; year < years; year++) {
    final monthlyContribution = monthlySalary *
        (employeePercentage + employerPercentage) /
        100;

    for (int month = 0; month < 12; month++) {
      corpus =
          (corpus + monthlyContribution) *
          (1 + monthlyInterestRate);

      totalContributions += monthlyContribution;
    }

    monthlySalary *= 1 + annualGrowth / 100;
  }

  final interestEarned =
      corpus - values['opening']! - totalContributions;

  return CalcResult(
    [
      CalcValue('Estimated EPF Balance', corpus),
      CalcValue('New EPF Contributions', totalContributions),
      CalcValue('Estimated Interest', interestEarned),
    ],
    breakdown: [
      CalcValue(
        'Contributions and Opening Balance',
        totalContributions + values['opening']!,
      ),
      CalcValue('Interest', interestEarned),
    ],
    explanation:
        'Simplified monthly compounding model. '
        'Employer contribution should exclude EPS. '
        'Actual EPFO interest calculation and allocation rules differ.',
  );
}

final epfDefinition = CalculatorDefinition(
  id: 'epf',
  title: 'EPF Calculator',
  description:
      'Calculate estimated Employee Provident Fund retirement corpus.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.briefcaseBusiness,
  fields: [
    amount(
      'basic',
      'Monthly EPF-Eligible Salary',
      min: 0.01,
    ),
    rate(
      'employeePct',
      'Employee EPF (%)',
      initial: '12',
    ),
    rate(
      'employerPct',
      'Employer EPF-Only (%)',
      initial: '3.67',
    ),
    rate(
      'growth',
      'Annual Salary Growth (%)',
      initial: '5',
    ),
    rate(
      'rate',
      'Assumed EPF Interest (%)',
      initial: '8.25',
    ),
    count(
      'years',
      'Years to Invest',
      max: 50,
    ),
    amount(
      'opening',
      'Existing EPF Balance',
      initial: '0',
    ),
  ],
  calculate: calculateEpf,
  assumptions:
      'Illustrative EPF projection, not an official EPFO statement.',
);

// ============================================================================
// FILE: calculators/savings_investment/fd/fd.dart
// ============================================================================



CalcResult calculateFd(Map<String, double> values) {
  final principal = values['principal']!;
  final annualRate = values['rate']!;
  final years = values['years']!;
  final frequency = values['frequency']!;

  final maturityAmount = principal *
      power(
        1 + annualRate / (100 * frequency),
        frequency * years,
      );

  final interestEarned = maturityAmount - principal;

  return CalcResult(
    [
      CalcValue('Maturity Amount', maturityAmount),
      CalcValue('Interest Earned', interestEarned),
      CalcValue('Initial Deposit', principal),
    ],
    breakdown: [
      CalcValue('Principal', principal),
      CalcValue('Interest', interestEarned),
    ],
    explanation:
        'Interest is compounded at the selected frequency. '
        'Actual bank FD terms may differ.',
  );
}

final fdDefinition = CalculatorDefinition(
  id: 'fd',
  title: 'FD Calculator',
  description:
      'Calculate fixed deposit maturity amount and interest.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.landmark,
  fields: [
    amount(
      'principal',
      'Deposit Amount',
      min: 0.01,
    ),
    rate(
      'rate',
      'Annual Interest Rate (%)',
      initial: '7',
    ),
    count(
      'years',
      'Term (Years)',
      max: 40,
    ),
    select(
      'frequency',
      'Compounding',
      const [
        CalcOption(1, 'Annual'),
        CalcOption(2, 'Half-Yearly'),
        CalcOption(4, 'Quarterly'),
        CalcOption(12, 'Monthly'),
      ],
      initial: '4',
    ),
  ],
  calculate: calculateFd,
  assumptions:
      'Estimated fixed deposit returns before taxes.',
);

// ============================================================================
// FILE: calculators/savings_investment/lumpsum/lumpsum.dart
// ============================================================================



CalcResult calculateLumpsum(Map<String, double> values) {
  final principal = values['principal']!;
  final annualReturn = values['return']!;
  final years = values['years']!;

  final futureValue = principal *
      power(1 + annualReturn / 100, years);

  final estimatedGrowth = futureValue - principal;

  return CalcResult(
    [
      CalcValue('Future Value', futureValue),
      CalcValue('Original Investment', principal),
      CalcValue('Estimated Growth', estimatedGrowth),
    ],
    breakdown: [
      CalcValue('Investment', principal),
      CalcValue('Growth', estimatedGrowth),
    ],
    explanation:
        'Compound annual growth at a constant assumed rate, '
        'excluding taxes and fees.',
  );
}

final lumpsumDefinition = CalculatorDefinition(
  id: 'lumpsum',
  title: 'Lumpsum Calculator',
  description:
      'Calculate future value of one-time lumpsum investments.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.piggyBank,
  fields: [
    amount(
      'principal',
      'Initial Investment',
      min: 0.01,
    ),
    rate(
      'return',
      'Annual Growth (%)',
      initial: '10',
    ),
    count(
      'years',
      'Investment Years',
      max: 80,
    ),
  ],
  calculate: calculateLumpsum,
  assumptions:
      'Illustrative growth estimate. Actual returns may vary.',
);

// ============================================================================
// FILE: calculators/savings_investment/nps/nps.dart
// ============================================================================



CalcResult calculateNps(Map<String, double> values) {
  final openingCorpus = values['opening']!;
  final monthlyContribution = values['monthly']!;
  final expectedReturn = values['return']!;
  final years = values['years']!.toInt();
  final lumpsumPercentage = values['lumpPct']!;
  final annuityYield = values['annuityYield']!;

  final months = years * 12;

  final corpus = futureValueMonthly(
    monthlyContribution,
    expectedReturn,
    months,
    opening: openingCorpus,
  );

  final lumpsumAmount = corpus * lumpsumPercentage / 100;

  final annuityAmount = corpus - lumpsumAmount;

  final monthlyPension =
      annuityAmount * annuityYield / 1200;

  return CalcResult(
    [
      CalcValue('Projected NPS Corpus', corpus),
      CalcValue('Lumpsum Amount', lumpsumAmount),
      CalcValue('Annuity Purchase Amount', annuityAmount),
      CalcValue(
        'Illustrative Monthly Pension',
        monthlyPension,
      ),
    ],
    breakdown: [
      CalcValue('Lumpsum', lumpsumAmount),
      CalcValue('Annuity', annuityAmount),
    ],
    explanation:
        'Projection based on assumed investment returns '
        'and annuity yield. Actual NPS withdrawal requirements '
        'and pension terms depend on applicable rules.',
  );
}

final npsDefinition = CalculatorDefinition(
  id: 'nps',
  title: 'NPS Calculator',
  description:
      'Estimate National Pension System corpus, lumpsum and annuity.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.umbrella,
  fields: [
    amount(
      'opening',
      'Existing NPS Corpus',
      initial: '0',
    ),
    amount(
      'monthly',
      'Monthly NPS Contribution',
      min: 0.01,
    ),
    rate(
      'return',
      'Expected Return (%)',
      initial: '9',
    ),
    count(
      'years',
      'Years to Retirement',
      max: 60,
    ),
    rate(
      'lumpPct',
      'Lumpsum Withdrawal (%)',
      max: 80,
      initial: '60',
    ),
    rate(
      'annuityYield',
      'Annuity Annual Yield (%)',
      initial: '6',
    ),
  ],
  calculate: calculateNps,
  assumptions:
      'Illustrative NPS calculation. Verify applicable NPS rules.',
);

// ============================================================================
// FILE: calculators/savings_investment/ppf/ppf.dart
// ============================================================================

CalcResult calculatePpf(Map<String, double> v) {
var corpus=v['opening']!;
  for(var year=0;year<v['years']!.toInt();year++) {
    corpus=(corpus+v['annual']!)*(1+v['rate']!/100);
  }
  final deposits=v['annual']!*v['years']!;
  return CalcResult([
    CalcValue('Estimated Corpus',corpus),CalcValue('New Contributions',deposits),
    CalcValue('Estimated Interest',corpus-v['opening']!-deposits),
  ],explanation:'Assumes annual deposit at start of each year and constant user-entered rate. Actual PPF interest is calculated monthly and credited annually; verify current rules.');
}

final ppfDefinition = CalculatorDefinition(
  id: 'ppf',
  title: 'PPF Calculator',
  description: 'Calculate estimated Public Provident Fund maturity and returns.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.shieldCheck,
  fields: [
    amount('annual', 'Annual Contribution', min: 500, max: 150000, initial: '50000'),
    rate('rate', 'Assumed Annual Interest (%)', initial: '7.1'),
    count('years', 'Investment Years', min: 15, max: 50, initial: '15'),
    amount('opening', 'Existing Balance', initial: '0'),
  ],
  calculate: calculatePpf,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/savings_investment/rd/rd.dart
// ============================================================================

CalcResult calculateRd(Map<String, double> v) {
final months=v['months']!.toInt();
  final contributed=v['monthly']!*months;
  final future=futureValueMonthly(v['monthly']!,v['rate']!,months);
  return CalcResult([
    CalcValue('Estimated Maturity',future),CalcValue('Contributions',contributed),
    CalcValue('Interest Earned',future-contributed),
  ],explanation:'End-of-month deposits and monthly compounding assumption; banks may calculate RD interest differently.');
}

final rdDefinition = CalculatorDefinition(
  id: 'rd',
  title: 'RD Calculator',
  description: 'Calculate recurring deposit maturity amount and interest earned.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.piggyBank,
  fields: [
    amount('monthly', 'Monthly Deposit', min: 0.01),
    rate('rate', 'Annual Rate (%)', initial: '7'),
    count('months', 'Number of Months', max: 600),
  ],
  calculate: calculateRd,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/savings_investment/roi/roi.dart
// ============================================================================

CalcResult calculateRoi(Map<String, double> v) {
final gain=v['final']!-v['cost']!;
  return CalcResult([
    CalcValue('Return on Investment',ratioPct(gain,v['cost']!),type:CalcValueType.percent),
    CalcValue('Net Gain/Loss',gain),CalcValue('Final Value',v['final']!),
  ],explanation:'Include fees and taxes in investment cost if they apply.');
}

final roiDefinition = CalculatorDefinition(
  id: 'roi',
  title: 'ROI Calculator',
  description: 'Calculate percentage return on investment and net gain.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.percent,
  fields: [
    amount('cost', 'Total Investment Cost', min: 0.01),
    amount('final', 'Final Investment Value'),
  ],
  calculate: calculateRoi,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/savings_investment/savings_investment_registry.dart
// ============================================================================

final savingsInvestmentCalculators = <CalculatorDefinition>[
  sipDefinition,
  lumpsumDefinition,
  fdDefinition,
  rdDefinition,
  ppfDefinition,
  epfDefinition,
  compoundInterestDefinition,
  simpleInterestDefinition,
  roiDefinition,
  cagrDefinition,
  swpDefinition,
  npsDefinition,
  chitFundDefinition,
];

// ============================================================================
// FILE: calculators/savings_investment/simple_interest/simple_interest.dart
// ============================================================================

CalcResult calculateSimpleInterest(Map<String, double> v) {
final interest=v['principal']!*v['rate']!*v['years']!/100;
  return CalcResult([
    CalcValue('Simple Interest',interest),CalcValue('Total Amount',v['principal']!+interest),
    CalcValue('Principal',v['principal']!),
  ]);
}

final simpleInterestDefinition = CalculatorDefinition(
  id: 'simple_interest',
  title: 'Simple Interest Calculator',
  description: 'Calculate simple interest and total maturity value.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.calculator,
  fields: [
    amount('principal', 'Principal', min: 0.01),
    rate('rate', 'Annual Rate (%)', initial: '8'),
    numeric('years', 'Time (Years)', min: 0.01, max: 100),
  ],
  calculate: calculateSimpleInterest,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/savings_investment/sip/sip.dart
// ============================================================================

CalcResult calculateSip(Map<String, double> v) {
final months=v['years']!.toInt()*12;
  final total=v['monthly']!*months;
  final future=futureValueMonthly(v['monthly']!,v['return']!,months);
  return CalcResult([
    CalcValue('Estimated Future Value',future),CalcValue('Invested Amount',total),
    CalcValue('Estimated Gain',future-total),
  ],breakdown:[CalcValue('Invested',total),CalcValue('Gain',nonNegative(future-total))],
  explanation:'Assumes deposits at each month end and a constant return; mutual fund returns are not guaranteed.');
}

final sipDefinition = CalculatorDefinition(
  id: 'sip',
  title: 'SIP Calculator',
  description: 'Calculate estimated future value of monthly SIP investments.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.trendingUp,
  fields: [
    amount('monthly', 'Monthly SIP', min: 0.01),
    rate('return', 'Expected Annual Return (%)', initial: '12'),
    count('years', 'Investment Years', max: 60),
  ],
  calculate: calculateSip,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/savings_investment/swp/swp.dart
// ============================================================================

CalcResult calculateSwp(Map<String, double> v) {
var balance=v['principal']!;
  var withdrawn=0.0;
  var actual=0;
  for(var m=0;m<v['months']!.toInt();m++) {
    if(balance<=0.000001) break;
    balance*=1+v['rate']!/1200;
    final payment=math.min(balance,v['withdraw']!);
    balance=nonNegative(balance-payment);
    withdrawn+=payment;
    actual++;
  }
  return CalcResult([
    CalcValue('Remaining Corpus',balance),CalcValue('Total Withdrawn',withdrawn),
    CalcValue('Withdrawals Made',actual.toDouble(),type:CalcValueType.integer),
  ],explanation:'Withdrawals are applied at month-end; return is hypothetical and constant.');
}

final swpDefinition = CalculatorDefinition(
  id: 'swp',
  title: 'SWP Calculator',
  description: 'Calculate systematic monthly withdrawals and remaining corpus.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.wallet,
  fields: [
    amount('principal', 'Opening Investment Corpus', min: 0.01),
    amount('withdraw', 'Monthly Withdrawal', min: 0.01),
    rate('rate', 'Expected Annual Return (%)', initial: '7'),
    count('months', 'Withdrawal Months', max: 1200),
  ],
  calculate: calculateSwp,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/tax_salary/gratuity/gratuity.dart
// ============================================================================

CalcResult calculateGratuity(Map<String, double> v) {
final gross=v['salary']!*15/26*v['years']!;
  return CalcResult([
    CalcValue('Estimated Payable Gratuity',math.min(gross,v['cap']!)),
    CalcValue('Formula Amount Before Cap',gross),
  ],explanation:'Illustrative 15/26 formula for covered employees; eligibility, partial years, caps and exceptions depend on applicable law and employment terms.');
}

final gratuityDefinition = CalculatorDefinition(
  id: 'gratuity',
  title: 'Gratuity Calculator',
  description: 'Estimate statutory-style gratuity based on last drawn eligible salary and tenure.',
  category: CalculatorCategory.taxSalary,
  icon: LucideIcons.briefcaseBusiness,
  fields: [
    amount('salary', 'Last Drawn Monthly Basic + Eligible DA', min: 0.01),
    count('years', 'Completed Service Years', min: 5, max: 60),
    amount('cap', 'Applicable Maximum Gratuity', initial: '2000000', min: 0.01),
  ],
  calculate: calculateGratuity,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/tax_salary/gst/gst.dart
// ============================================================================

CalcResult calculateGst(Map<String, double> v) {
final base=v['mode']==1?v['amount']!/(1+v['gst']!/100):v['amount']!;
  final tax=base*v['gst']!/100;
  final inter=v['supply']==1;
  return CalcResult([
    CalcValue('Total Including GST',base+tax),CalcValue('Base Amount',base),
    CalcValue('Total GST',tax),CalcValue('CGST',inter?0:tax/2),
    CalcValue('SGST',inter?0:tax/2),CalcValue('IGST',inter?tax:0),
  ],explanation:'User-supplied GST rate and intra/inter-state treatment. Verify product classification and legal eligibility.');
}

final gstDefinition = CalculatorDefinition(
  id: 'gst',
  title: 'GST Calculator',
  description: 'Calculate GST-inclusive and GST-exclusive amounts with CGST/SGST split.',
  category: CalculatorCategory.taxSalary,
  icon: LucideIcons.receipt,
  fields: [
    amount('amount', 'Entered Amount', min: 0.01),
    rate('gst', 'GST Rate (%)', max: 40, initial: '18'),
    select('mode', 'Price Includes GST?', const [CalcOption(0, 'No, add GST'), CalcOption(1, 'Yes, extract GST')]),
    select('supply', 'Tax Type', const [CalcOption(0, 'Intra-State (CGST + SGST)'), CalcOption(1, 'Inter-State (IGST)')]),
  ],
  calculate: calculateGst,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/tax_salary/hra/hra.dart
// ============================================================================

CalcResult calculateHra(Map<String, double> v) {
final limit=v['salary']!*(v['metro']==1?0.5:0.4);
  final excess=nonNegative(v['rent']!-v['salary']!*0.10);
  final exemption=math.min(v['hra']!,math.min(excess,limit));
  return CalcResult([
    CalcValue('Estimated HRA Exemption',exemption),CalcValue('Taxable HRA',v['hra']!-exemption),
    CalcValue('Rent Minus 10% Salary',excess),CalcValue('40/50% Salary Limit',limit),
  ],explanation:'For eligible salaried residents under the old regime; city 50% eligibility depends on tax year and regulations. Use annual amounts for the same rental period.');
}

final hraDefinition = CalculatorDefinition(
  id: 'hra',
  title: 'HRA Calculator',
  description: 'Calculate eligible HRA tax exemption for rented accommodation.',
  category: CalculatorCategory.taxSalary,
  icon: LucideIcons.house,
  fields: [
    amount('salary', 'Annual Basic + Eligible DA', min: 0.01),
    amount('hra', 'Annual HRA Received'),
    amount('rent', 'Annual Rent Paid'),
    select('metro', 'Eligible 50% Metro City?', const [CalcOption(0, 'No (40%)'), CalcOption(1, 'Yes (50%)')]),
  ],
  calculate: calculateHra,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/tax_salary/income_tax/income_tax.dart
// ============================================================================

CalcResult calculateIncomeTax(Map<String, double> v) {
final isOld=v['regime']==1;
  final taxable=nonNegative(v['gross']!-(isOld?v['oldDed']!:v['newDed']!));
  final tax=isOld?oldTaxEstimate(taxable):newTaxEstimate(taxable);
  return CalcResult([
    CalcValue('Estimated Tax Including Cess',tax),CalcValue('Taxable Income',taxable),
    CalcValue('Estimated After-Tax Income',v['gross']!-tax),
  ],explanation:'Illustrative AY 2026â€“27 slabs for a resident individual below 60 on ordinary income; assumes rebate eligibility. No surcharge, special-rate gains, exemptions or marginal relief for surcharge. Verify tax-year rules before filing.');
}

final incomeTaxDefinition = CalculatorDefinition(
  id: 'income_tax',
  title: 'Income Tax Calculator',
  description: 'Estimate Indian individual income tax on ordinary income using selected regime.',
  category: CalculatorCategory.taxSalary,
  icon: LucideIcons.shieldCheck,
  fields: [
    amount('gross', 'Annual Gross Income', max: 5000000, min: 0),
    select('regime', 'Tax Regime', const [CalcOption(0, 'New'), CalcOption(1, 'Old')]),
    amount('newDed', 'New-Regime Eligible Deductions', max: 5000000, initial: '75000'),
    amount('oldDed', 'Old-Regime Eligible Deductions', max: 5000000, initial: '50000'),
  ],
  calculate: calculateIncomeTax,
  assumptions: 'Regime-specific Indian tax; illustrative AY 2026â€“27 slabs only. Not a filing-ready return. Income capped at â‚¹50 lakh to exclude surcharge cases.',
);

// ============================================================================
// FILE: calculators/tax_salary/leave_deduction/leave_deduction.dart
// ============================================================================

CalcResult calculateLeaveDeduction(Map<String, double> v) {
if(v['days']!>v['divisor']!) throw const CalculatorValidationException('Unpaid days cannot exceed selected payroll divisor.');
  final deduction=v['salary']!*v['days']!/v['divisor']!;
  return CalcResult([
    CalcValue('Leave Deduction',deduction),CalcValue('Salary After Deduction',v['salary']!-deduction),
    CalcValue('Per-Day Salary',v['salary']!/v['divisor']!),
  ],explanation:'Company payroll policies determine paid/unpaid leave and divisor days.');
}

final leaveDeductionDefinition = CalculatorDefinition(
  id: 'leave_deduction',
  title: 'Leave Deduction Calculator',
  description: 'Calculate unpaid leave salary deductions using your company policy.',
  category: CalculatorCategory.taxSalary,
  icon: LucideIcons.receipt,
  fields: [
    amount('salary', 'Monthly Salary', min: 0.01),
    numeric('days', 'Unpaid Leave Days', min: 0, max: 31),
    select('divisor', 'Payroll Days Divisor', const [CalcOption(26, '26 Days'), CalcOption(30, '30 Days'), CalcOption(31, '31 Days')], initial: '30'),
  ],
  calculate: calculateLeaveDeduction,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/tax_salary/salary/salary.dart
// ============================================================================

CalcResult calculateSalary(Map<String, double> v) {
final gross=v['ctc']!/12;
  final deducted=v['pf']!+v['pt']!+v['incomeTax']!/12+v['other']!;
  if(deducted>gross) throw const CalculatorValidationException('Monthly deductions exceed gross monthly salary.');
  return CalcResult([
    CalcValue('Estimated Monthly Take-Home',gross-deducted),
    CalcValue('Gross Monthly Salary',gross),CalcValue('Monthly Deductions',deducted),
    CalcValue('Estimated Annual Take-Home',(gross-deducted)*12),
  ],explanation:'Treat annual input as gross payable salary. If your CTC includes employer costs or non-cash benefits, adjust the input accordingly.');
}

final salaryDefinition = CalculatorDefinition(
  id: 'salary',
  title: 'Salary Calculator',
  description: 'Calculate gross CTC and estimated monthly take-home salary.',
  category: CalculatorCategory.taxSalary,
  icon: LucideIcons.briefcaseBusiness,
  fields: [
    amount('ctc', 'Annual Gross Salary / CTC', min: 0.01),
    amount('pf', 'Employee PF per Month', initial: '0'),
    amount('pt', 'Professional Tax per Month', initial: '0'),
    amount('incomeTax', 'Estimated Annual Income Tax', initial: '0'),
    amount('other', 'Other Monthly Deductions', initial: '0'),
  ],
  calculate: calculateSalary,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/tax_salary/salary_hike/salary_hike.dart
// ============================================================================

CalcResult calculateSalaryHike(Map<String, double> v) {
final increase=v['salary']!*v['hike']!/100;
  return CalcResult([
    CalcValue('New Annual Salary',v['salary']!+increase),CalcValue('Annual Increase',increase),
    CalcValue('New Monthly Salary',(v['salary']!+increase)/12),
  ]);
}

final salaryHikeDefinition = CalculatorDefinition(
  id: 'salary_hike',
  title: 'Salary Hike Calculator',
  description: 'Calculate salary increment amount and revised CTC.',
  category: CalculatorCategory.taxSalary,
  icon: LucideIcons.trendingUp,
  fields: [
    amount('salary', 'Current Annual Salary', min: 0.01),
    rate('hike', 'Increment Percentage (%)', initial: '10'),
  ],
  calculate: calculateSalaryHike,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/tax_salary/tax_regime/tax_regime.dart
// ============================================================================

CalcResult calculateTaxRegime(Map<String, double> v) {
final newTax=newTaxEstimate(nonNegative(v['gross']!-v['newDed']!));
  final oldTax=oldTaxEstimate(nonNegative(v['gross']!-v['oldDed']!));
  return CalcResult([
    CalcValue('Lower Estimated Tax',math.min(newTax,oldTax)),
    CalcValue('New Regime Tax',newTax),CalcValue('Old Regime Tax',oldTax),
    CalcValue('Tax Difference',(newTax-oldTax).abs()),
    CalcValue('Lower Tax Regime (1=New, 2=Old)',newTax<=oldTax?1:2,type:CalcValueType.integer),
  ],explanation:'Illustrative AY 2026â€“27 rates, below-60 resident individual, ordinary income. Enter actually eligible deductions; excludes surcharge and special-rate income.');
}

final taxRegimeDefinition = CalculatorDefinition(
  id: 'tax_regime',
  title: 'Old vs New Regime Calculator',
  description: 'Compare estimated Indian income tax liabilities under both regimes.',
  category: CalculatorCategory.taxSalary,
  icon: LucideIcons.scale,
  fields: [
    amount('gross', 'Annual Gross Income', max: 5000000),
    amount('newDed', 'New-Regime Eligible Deductions', initial: '75000', max: 5000000),
    amount('oldDed', 'Old-Regime Eligible Deductions', initial: '200000', max: 5000000),
  ],
  calculate: calculateTaxRegime,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: calculators/tax_salary/tax_salary_registry.dart
// ============================================================================


final taxSalaryCalculators = <CalculatorDefinition>[
  incomeTaxDefinition,
  taxRegimeDefinition,
  gstDefinition,
  hraDefinition,
  salaryDefinition,
  gratuityDefinition,
  tdsDefinition,
  salaryHikeDefinition,
  leaveDeductionDefinition,
];

// ============================================================================
// FILE: calculators/tax_salary/tds/tds.dart
// ============================================================================

CalcResult calculateTds(Map<String, double> v) {
final deduction=v['payment']!*v['tdsRate']!/100;
  return CalcResult([
    CalcValue('TDS Amount',deduction),CalcValue('Net Payment',v['payment']!-deduction),
    CalcValue('Gross Payment',v['payment']!),
  ],explanation:'Enter the appropriate tax rate; section-specific thresholds, PAN rules, and certificates are not automatically checked.');
}

final tdsDefinition = CalculatorDefinition(
  id: 'tds',
  title: 'TDS Calculator',
  description: 'Estimate tax deduction at source and net payable amount.',
  category: CalculatorCategory.taxSalary,
  icon: LucideIcons.percent,
  fields: [
    amount('payment', 'Gross Payment', min: 0.01),
    rate('tdsRate', 'Applicable TDS (%)', initial: '10'),
  ],
  calculate: calculateTds,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);

// ============================================================================
// FILE: models/calculators.dart
// ============================================================================


enum CalculatorCategory {
  loanDebt,
  savingsInvestment,
  taxSalary,
  financialPlanning,
  dailyFinance,
}

extension CalculatorCategoryExtension on CalculatorCategory {
  String get title {
    switch (this) {
      case CalculatorCategory.loanDebt:
        return 'Loan & Debt';
      case CalculatorCategory.savingsInvestment:
        return 'Savings & Investment';
      case CalculatorCategory.taxSalary:
        return 'Tax & Salary';
      case CalculatorCategory.financialPlanning:
        return 'Financial Planning';
      case CalculatorCategory.dailyFinance:
        return 'Daily Finance';
    }
  }
}

class CalculatorTopic {
  final String id;
  final String title;
  final String description;
  final CalculatorCategory category;
  final IconData icon;

  const CalculatorTopic({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.icon,
  });
}

// ============================================================================
// FILE: repositories/calculators_respository.dart
// ============================================================================

class CalculatorRepository {
  const CalculatorRepository();

  List<CalculatorTopic> getCalculators() {
    return CalculatorRegistry.all
        .map((definition) => definition.topic)
        .toList(growable: false);
  }
}

// ============================================================================
// FILE: services/calculator_report_service.dart
// ============================================================================




class CalculatorReportService {
  const CalculatorReportService();

  // Generate a safe file name
  String _fileName(CalculatorDefinition definition) {
    final id = definition.id.replaceAll(
      RegExp(r'[^a-zA-Z0-9_-]'),
      '_',
    );

    return 'falc_$id';
  }

  // Convert dropdown value into readable text
  String _fieldValue(CalcField field, String rawValue) {
    if (field.type != CalcFieldType.choice) {
      return rawValue;
    }

    final number = double.tryParse(rawValue);

    if (number == null) return rawValue;

    for (final option in field.options) {
      if (option.value == number) {
        return option.label;
      }
    }

    return rawValue;
  }

  // Validate report data
  void _validateResult(CalcResult result) {
    if (result.values.isEmpty) {
      throw StateError('No calculated result available.');
    }

    for (final value in [
      ...result.values,
      ...result.breakdown,
    ]) {
      if (!value.value.isFinite) {
        throw StateError('Invalid result value.');
      }
    }
  }

  // Protect CSV values from formula injection
  String _csvCell(String value) {
    var text = value
        .replaceAll('\r', ' ')
        .replaceAll('\n', ' ');

    if (RegExp(r'^\s*[=+\-@]').hasMatch(text)) {
      text = "'$text";
    }

    return '"${text.replaceAll('"', '""')}"';
  }

  // =========================================
  // GENERATE CSV
  // =========================================

  Uint8List buildCsv({
    required CalculatorDefinition definition,
    required Map<String, String> inputs,
    required CalcResult result,
  }) {
    _validateResult(result);

    final rows = <List<String>>[
      ['Calculator', definition.title],
      ['Section', 'Inputs'],
    ];

    for (final field in definition.fields) {
      final raw = inputs[field.key] ?? field.initial ?? '';

      rows.add([
        field.label,
        _fieldValue(field, raw),
      ]);
    }

    rows.add(['Section', 'Results']);

    for (final value in result.values) {
      rows.add([
        value.label,
        formatCalcValue(value),
      ]);
    }

    if (result.breakdown.isNotEmpty) {
      rows.add(['Section', 'Breakdown']);

      for (final item in result.breakdown) {
        rows.add([
          item.label,
          formatCalcValue(item),
        ]);
      }
    }

    rows.add(['Explanation', result.explanation]);
    rows.add(['Assumptions', definition.assumptions]);

    final csv = rows
        .map((row) => row.map(_csvCell).join(','))
        .join('\r\n');

    // UTF-8 BOM helps Excel recognize the â‚¹ symbol
    return Uint8List.fromList(
      utf8.encode('\uFEFF$csv\r\n'),
    );
  }

  // =========================================
  // EXPORT CSV
  // =========================================

  Future<void> saveCsv({
    required CalculatorDefinition definition,
    required Map<String, String> inputs,
    required CalcResult result,
  }) async {
    final bytes = buildCsv(
      definition: definition,
      inputs: inputs,
      result: result,
    );

    await FileSaver.instance.saveFile(
      name: _fileName(definition),
      bytes: bytes,
      fileExtension: 'csv',
      mimeType: MimeType.csv,
    );
  }

  // Built-in PDF fonts may not support â‚¹
  String _pdfText(String value) {
    return value
        .replaceAll('â‚¹', 'INR ')
        .replaceAll('â€“', '-')
        .replaceAll('â€”', '-')
        .replaceAll('â€™', "'");
  }

  // =========================================
  // GENERATE PDF
  // =========================================

  Future<Uint8List> buildPdf({
    required CalculatorDefinition definition,
    required Map<String, String> inputs,
    required CalcResult result,
  }) async {
    _validateResult(result);

    final pdf = pw.Document();

    final headingStyle = pw.TextStyle(
      fontSize: 15,
      fontWeight: pw.FontWeight.bold,
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          pw.Text(
            'FALC - ${_pdfText(definition.title)}',
            style: pw.TextStyle(
              fontSize: 22,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.green900,
            ),
          ),

          pw.SizedBox(height: 8),

          pw.Text(
            'Generated: ${DateTime.now().toLocal()}',
          ),

          pw.SizedBox(height: 22),

          pw.Text('Input Details', style: headingStyle),
          pw.Divider(),

          ...definition.fields.map((field) {
            final raw =
                inputs[field.key] ?? field.initial ?? '';

            return pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 8),
              child: pw.Text(
                '${_pdfText(field.label)}: '
                '${_pdfText(_fieldValue(field, raw))}',
              ),
            );
          }),

          pw.SizedBox(height: 20),

          pw.Text('Calculated Results', style: headingStyle),
          pw.Divider(),

          ...result.values.map((value) {
            return pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 8),
              child: pw.Text(
                '${_pdfText(value.label)}: '
                '${_pdfText(formatCalcValue(value))}',
              ),
            );
          }),

          if (result.breakdown.isNotEmpty) ...[
            pw.SizedBox(height: 20),
            pw.Text('Breakdown', style: headingStyle),
            pw.Divider(),

            ...result.breakdown.map((value) {
              return pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 8),
                child: pw.Text(
                  '${_pdfText(value.label)}: '
                  '${_pdfText(formatCalcValue(value))}',
                ),
              );
            }),
          ],

          pw.SizedBox(height: 20),

          if (result.explanation.isNotEmpty) ...[
            pw.Text('Explanation', style: headingStyle),
            pw.SizedBox(height: 6),
            pw.Text(_pdfText(result.explanation)),
            pw.SizedBox(height: 16),
          ],

          pw.Text('Assumptions', style: headingStyle),
          pw.SizedBox(height: 6),
          pw.Text(_pdfText(definition.assumptions)),
        ],
      ),
    );

    return pdf.save();
  }

  // =========================================
  // DOWNLOAD PDF
  // =========================================

  Future<void> savePdf({
    required CalculatorDefinition definition,
    required Map<String, String> inputs,
    required CalcResult result,
  }) async {
    final bytes = await buildPdf(
      definition: definition,
      inputs: inputs,
      result: result,
    );

    await FileSaver.instance.saveFile(
      name: _fileName(definition),
      bytes: bytes,
      fileExtension: 'pdf',
      mimeType: MimeType.pdf,
    );
  }

  // =========================================
  // PRINT REPORT
  // =========================================

  Future<bool> printReport({
    required CalculatorDefinition definition,
    required Map<String, String> inputs,
    required CalcResult result,
  }) async {
    final bytes = await buildPdf(
      definition: definition,
      inputs: inputs,
      result: result,
    );

    return Printing.layoutPdf(
      name: '${_fileName(definition)}.pdf',
      onLayout: (format) async => bytes,
    );
  }
}

// ============================================================================
// FILE: viewmodels/calculator_form_view_model.dart
// ============================================================================


class CalculatorFormState {
  final Map<String, String> inputs;
  final Map<String, String> errors;
  final String? message;
  // Null means not calculated. The UI shows a separate zero preview.
  final CalcResult? result;

  const CalculatorFormState({
    this.inputs = const {},
    this.errors = const {},
    this.message,
    this.result,
  });
}

final calculatorEngineProvider = Provider<CalculatorEngine>(
  (ref) => const CalculatorEngine(),
);

// Riverpod 2.x family provider.
final calculatorFormProvider = NotifierProvider.autoDispose.family<
    CalculatorFormNotifier,
    CalculatorFormState,
    String>(CalculatorFormNotifier.new);

class CalculatorFormNotifier
    extends AutoDisposeFamilyNotifier<CalculatorFormState, String> {
  late String _calculatorId;

  CalculatorDefinition get _definition {
    final found = CalculatorRegistry.byId(_calculatorId);
    if (found == null) {
      throw StateError('Calculator ID $_calculatorId is not registered.');
    }
    return found;
  }

  Map<String, String> _initialInputs() => {
        for (final field in _definition.fields)
          field.key: field.initial ?? '',
      };

  @override
  CalculatorFormState build(String calculatorId) {
    _calculatorId = calculatorId;
    // Start with a real null result, not a fabricated zero calculation.
    return CalculatorFormState(inputs: _initialInputs());
  }

  CalculatorFormState _evaluate(Map<String, String> inputs) {
    final complete = _definition.fields.every(
      (field) => field.optional ||
          (inputs[field.key] ?? '').trim().isNotEmpty,
    );
    if (!complete) {
      return CalculatorFormState(inputs: inputs);
    }

    final attempt = ref.read(calculatorEngineProvider).evaluate(
          _definition,
          inputs,
        );

    return CalculatorFormState(
      inputs: inputs,
      errors: attempt.fieldErrors,
      message: attempt.message,
      result: attempt.valid ? attempt.result : null,
    );
  }

  void setInput(String key, String value) {
    if (!_definition.fields.any((field) => field.key == key)) return;
    state = _evaluate({...state.inputs, key: value});
  }

  bool calculate() {
    state = _evaluate(state.inputs);
    return state.result != null;
  }

  void reset() {
    // Restore initial fields, but keep result null so the UI shows zero cards.
    state = CalculatorFormState(inputs: _initialInputs());
  }
}

// ============================================================================
// FILE: viewmodels/falc_page.dart
// ============================================================================



final calculatorRepositoryProvider = Provider<CalculatorRepository>(
  (ref) => const CalculatorRepository(),
);

class FalcState {
  final CalculatorCategory? selectedCategory;
  final String searchQuery;

  const FalcState({
    this.selectedCategory,
    this.searchQuery = '',
  });

  FalcState copyWith({
    CalculatorCategory? selectedCategory,
    bool clearCategory = false,
    String? searchQuery,
  }) {
    return FalcState(
      selectedCategory: clearCategory
          ? null
          : selectedCategory ?? this.selectedCategory,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

class FalcViewModel extends Notifier<FalcState> {
  @override
  FalcState build() => const FalcState();

  void selectCategory(CalculatorCategory? category) {
    state = state.copyWith(
      selectedCategory: category,
      clearCategory: category == null,
    );
  }

  void search(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void clearSearch() {
    state = state.copyWith(searchQuery: '');
  }
}

final falcViewModelProvider =
    NotifierProvider<FalcViewModel, FalcState>(
  FalcViewModel.new,
);

final filteredCalculatorsProvider =
    Provider<List<CalculatorTopic>>((ref) {
  final state = ref.watch(falcViewModelProvider);
  final repository = ref.watch(calculatorRepositoryProvider);

  final query = state.searchQuery.trim().toLowerCase();

  return repository.getCalculators().where((calculator) {
    final matchesCategory = state.selectedCategory == null ||
        calculator.category == state.selectedCategory;

    final matchesSearch = query.isEmpty ||
        calculator.title.toLowerCase().contains(query) ||
        calculator.description.toLowerCase().contains(query) ||
        calculator.category.title.toLowerCase().contains(query);

    return matchesCategory && matchesSearch;
  }).toList();
});

// ============================================================================
// FILE: views/calculator_dialog.dart
// ============================================================================



const _lightGreen = Color(0xFFF0FDF4);

// ========================================
// OPEN CALCULATOR
// ========================================

Future<void> showFalcCalculator(
  BuildContext context,
  String calculatorId,
) async {
  final definition = CalculatorRegistry.byId(calculatorId);

  if (definition == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('This calculator is not available.'),
      ),
    );
    return;
  }

  await showDialog<void>(
    context: context,
    builder: (_) => CalculatorDialog(
      definition: definition,
    ),
  );
}

// ========================================
// CALCULATOR DIALOG
// ========================================

class CalculatorDialog extends ConsumerStatefulWidget {
  const CalculatorDialog({
    super.key,
    required this.definition,
  });

  final CalculatorDefinition definition;

  @override
  ConsumerState<CalculatorDialog> createState() =>
      _CalculatorDialogState();
}

class _CalculatorDialogState
    extends ConsumerState<CalculatorDialog> {
  final _controllers = <String, TextEditingController>{};

  final _reportService = const CalculatorReportService();

  bool _busy = false;

  // ========================================
  // INITIALIZATION
  // ========================================

  @override
  void initState() {
    super.initState();

    for (final field in widget.definition.fields) {
      if (field.type != CalcFieldType.choice) {
        _controllers[field.key] = TextEditingController(
          text: field.initial ?? '',
        );
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }

    super.dispose();
  }

  // ========================================
  // RESET
  // ========================================

  void _reset() {
    if (_busy) return;

    ref
        .read(
          calculatorFormProvider(
            widget.definition.id,
          ).notifier,
        )
        .reset();

    for (final field in widget.definition.fields) {
      _controllers[field.key]?.text = field.initial ?? '';
    }
  }

  // ========================================
  // REPORT ACTION HANDLING
  // ========================================

  Future<void> _runReportAction(
    Future<String> Function() action,
  ) async {
    if (_busy) return;

    setState(() {
      _busy = true;
    });

    try {
      final feedback = await action();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(feedback)),
      );
    } catch (error) {
      debugPrint('Falc report export failed: $error');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to export or print the report. '
            'Please try again.',
          ),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // ========================================
  // MAIN UI
  // ========================================

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(
      calculatorFormProvider(widget.definition.id),
    );

    final notifier = ref.read(
      calculatorFormProvider(widget.definition.id).notifier,
    );

    final screen = MediaQuery.sizeOf(context);

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 12,
      ),
      backgroundColor: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1080),
        child: SizedBox(
          height: screen.height * 0.92,
          child: Column(
            children: [
              _header(),

              const Divider(height: 1),

              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.stretch,
                    children: [
                      // ==================================
                      // INPUT FORM + CONDITIONAL RESULTS
                      // ==================================

                      LayoutBuilder(
                        builder: (context, constraints) {
                          final left = _inputForm(
                            state,
                            notifier,
                          );

                          // All 46 calculators always show metric cards.
                          // Zero preview is display-only, not a calculation.
                          final right = _resultPanel(state);

                          // MOBILE LAYOUT
                          if (constraints.maxWidth < 760) {
                            return Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.stretch,
                              children: [
                                left,
                                const SizedBox(height: 20),
                                right,
                              ],
                            );
                          }

                          // DESKTOP LAYOUT
                          return Row(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Expanded(child: left),
                              const SizedBox(width: 26),
                              Expanded(child: right),
                            ],
                          );
                        },
                      ),

                      // ==================================
                      // EMI FULL REPAYMENT SCHEDULE
                      // ==================================

                      if (widget.definition.id == 'emi' &&
                          state.result != null) ...[
                        const SizedBox(height: 28),

                        EmiScheduleTable(
                          inputs: state.inputs,
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              const Divider(height: 1),

              // Fixed footer for all calculators
              _footer(state),
            ],
          ),
        ),
      ),
    );
  }

  // ========================================
  // HEADER
  // ========================================

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 22,
        vertical: 19,
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: const Color(0xFFDCF2E4),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              widget.definition.icon,
              color: _green,
            ),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.definition.title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: _darkGreen,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  widget.definition.description,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),

          IconButton(
            tooltip: 'Close',
            onPressed: _busy
                ? null
                : () => Navigator.of(context).pop(),
            icon: const Icon(
              LucideIcons.x,
              color: _darkGreen,
            ),
          ),
        ],
      ),
    );
  }

  // ========================================
  // INPUT FORM
  // ========================================

  Widget _inputForm(
    CalculatorFormState state,
    CalculatorFormNotifier notifier,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _lightGreen,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFDCF2E4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final field in widget.definition.fields) ...[
            Text(
              field.label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _darkGreen,
              ),
            ),

            const SizedBox(height: 8),

            if (field.type == CalcFieldType.choice)
              DropdownButtonFormField<double>(
                key: ValueKey(
                  '${widget.definition.id}_'
                  '${field.key}_'
                  '${state.inputs[field.key]}',
                ),

                value: double.tryParse(
                  state.inputs[field.key] ??
                      field.initial ??
                      '',
                ),

                decoration: _inputDecoration(
                  null,
                  state.errors[field.key],
                ),

                items: [
                  for (final option in field.options)
                    DropdownMenuItem<double>(
                      value: option.value,
                      child: Text(option.label),
                    ),
                ],

                onChanged: _busy
                    ? null
                    : (value) {
                        if (value != null) {
                          notifier.setInput(
                            field.key,
                            value.toString(),
                          );
                        }
                      },
              )
            else
              TextField(
                enabled: !_busy,
                controller: _controllers[field.key],
                keyboardType:
                    const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),

                decoration: _inputDecoration(
                  field.hint ?? 'Enter a value',
                  state.errors[field.key],
                ),

                onChanged: (value) {
                  notifier.setInput(
                    field.key,
                    value,
                  );
                },
              ),

            const SizedBox(height: 18),
          ],

          // Field validation errors remain supported.
          if (state.message != null)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                state.message!,
                style: const TextStyle(
                  color: Color(0xFFB91C1C),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ========================================
  // INPUT DECORATION
  // ========================================

  InputDecoration _inputDecoration(
    String? hint,
    String? error,
  ) {
    OutlineInputBorder outline(Color color) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: color),
      );
    }

    return InputDecoration(
      hintText: hint ?? 'Select an option',
      hintStyle: const TextStyle(
        color: Color(0xFF94A3B8),
        fontSize: 13,
      ),
      errorText: error,
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 15,
      ),
      border: outline(_border),
      enabledBorder: outline(_border),
      focusedBorder: outline(_green),
    );
  }

  // ========================================
  // RESULT PANEL
  // ========================================

  Widget _resultPanel(CalculatorFormState state) {
    final isPreview = state.result == null;
    final result = state.result ??
        CalculatorEmptyResults.forId(widget.definition.id);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final tileWidth = constraints.maxWidth > 420
                ? (constraints.maxWidth - 12) / 2
                : constraints.maxWidth;

            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (var i = 0;
                    i < result.values.length;
                    i++)
                  SizedBox(
                    width: tileWidth,
                    child: _metricTile(
                      result.values[i],
                      highlighted: i == 0,
                      isPreview: isPreview,
                    ),
                  ),
              ],
            );
          },
        ),

        if (result.breakdown.isNotEmpty) ...[
          const SizedBox(height: 18),
          _breakdown(result.breakdown, isPreview: isPreview),
        ],

        // Additional details only for EMI.
        if (widget.definition.id == 'emi') ...[
          const SizedBox(height: 18),
          isPreview ? _emptyEmiDetails() : _emiDetails(state),
        ],

        if (!isPreview && result.explanation.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            result.explanation,
            style: const TextStyle(
              color: Color(0xFF475569),
              fontStyle: FontStyle.italic,
              fontSize: 12,
            ),
          ),
        ],

        const SizedBox(height: 10),

        Text(
          widget.definition.assumptions,
          style: const TextStyle(
            color: Color(0xFF64748B),
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  // ========================================
  // EMI DETAILS
  // ========================================

  // Zero values are for display only. They are never exported.
  String _displayValue(CalcValue value, {bool isPreview = false}) {
    if (!isPreview) return formatCalcValue(value);
    switch (value.type) {
      case CalcValueType.currency:
        return 'â‚¹0';
      case CalcValueType.percent:
        return '0%';
      case CalcValueType.months:
        return '0 months';
      case CalcValueType.integer:
      case CalcValueType.decimal:
        return '0';
    }
  }

  // The EMI calculator also has a loan-detail summary card.
  Widget _emptyEmiDetails() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        children: [
          _detailRow('Loan Tenure', '0 months'),
          const Divider(height: 1),
          _detailRow('Interest Rate (p.a.)', '0%'),
          const Divider(height: 1),
          _detailRow('Interest Share', '0%'),
        ],
      ),
    );
  }

  Widget _emiDetails(CalculatorFormState state) {
    try {
      final schedule =
          const EmiScheduleService().fromInputs(
        state.inputs,
      );

      final tenure = double.parse(
        state.inputs['tenure']!,
      );

      final annualRate = double.parse(
        state.inputs['apr']!,
      );

      final unit = double.parse(
        state.inputs['unit'] ?? '1',
      );

      final tenureText =
          tenure == tenure.roundToDouble()
              ? tenure.toStringAsFixed(0)
              : tenure.toString();

      final tenureLabel = unit == 1
          ? '$tenureText years (${schedule.months} months)'
          : '${schedule.months} months';

      final share = schedule.totalRepayment == 0
          ? 0.0
          : 100 *
              schedule.totalInterest /
              schedule.totalRepayment;

      return Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: _border),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Column(
          children: [
            _detailRow(
              'Loan Tenure',
              tenureLabel,
            ),

            const Divider(height: 1),

            _detailRow(
              'Interest Rate (p.a.)',
              '${annualRate.toStringAsFixed(2)}%',
            ),

            const Divider(height: 1),

            _detailRow(
              'Interest Share',
              '${share.toStringAsFixed(1)}%',
            ),
          ],
        ),
      );
    } on EmiScheduleException {
      return const SizedBox.shrink();
    } on FormatException {
      return const SizedBox.shrink();
    }
  }

  Widget _detailRow(
    String label,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 12,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF64748B),
              ),
            ),
          ),

          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: _darkGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ========================================
  // RESULT METRIC CARD
  // ========================================

  Widget _metricTile(
    CalcValue value, {
    bool highlighted = false,
    bool isPreview = false,
  }) {
    return Container(
      constraints: const BoxConstraints(
        minHeight: 98,
      ),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: highlighted
            ? const Color(0xFFECFDF5)
            : Colors.white,
        border: Border.all(
          color: highlighted ? _green : _border,
        ),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value.label.toUpperCase(),
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 10,
              color: Color(0xFF64748B),
            ),
          ),

          const SizedBox(height: 10),

          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _displayValue(value, isPreview: isPreview),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 21,
                color: _darkGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ========================================
  // VISUAL BREAKDOWN
  // ========================================

  Widget _breakdown(
    List<CalcValue> pieces, {
    bool isPreview = false,
  }) {
    final positive = pieces
        .where(
          (item) =>
              item.value > 0 && item.value.isFinite,
        )
        .toList();

    final total = positive.fold<double>(
      0,
      (sum, item) => sum + item.value,
    );

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Visual Breakdown',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: _darkGreen,
            ),
          ),

          const SizedBox(height: 12),

          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 14,
              child: Row(
                children: [
                  if (total == 0)
                    Expanded(
                      child: Container(color: _border),
                    ),

                  if (total > 0)
                    for (var i = 0;
                        i < positive.length;
                        i++)
                      Expanded(
                        flex: (
                          (positive[i].value / total) * 10000
                        )
                            .round()
                            .clamp(1, 10000)
                            .toInt(),
                        child: Container(
                          color: i.isEven
                              ? _green
                              : const Color(0xFFE68A00),
                        ),
                      ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 10),

          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              for (final item in pieces)
                Text(
                  '${item.label}: ${_displayValue(item, isPreview: isPreview)}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: _darkGreen,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ========================================
  // FOOTER â€” ALL 46 CALCULATORS
  // ========================================

  Widget _footer(CalculatorFormState state) {
    final result = state.result;

    final canExport = result != null && !_busy;

    final definition = widget.definition;

    final inputs = Map<String, String>.of(
      state.inputs,
    );

    final buttons = <Widget>[
      // RESET
      OutlinedButton.icon(
        onPressed: _busy ? null : _reset,
        icon: const Icon(
          LucideIcons.refreshCw,
          size: 16,
        ),
        label: const Text('Reset'),
      ),

      // EXPORT CSV
      OutlinedButton.icon(
        onPressed: !canExport
            ? null
            : () => _runReportAction(() async {
                  await _reportService.saveCsv(
                    definition: definition,
                    inputs: inputs,
                    result: result,
                  );
                  return 'CSV export completed.';
                }),
        icon: const Icon(
          LucideIcons.fileText,
          size: 16,
        ),
        label: const Text('Export CSV'),
      ),

      // DOWNLOAD PDF
      FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: _green,
          foregroundColor: Colors.white,
        ),
        onPressed: !canExport
            ? null
            : () => _runReportAction(() async {
                  await _reportService.savePdf(
                    definition: definition,
                    inputs: inputs,
                    result: result,
                  );
                  return 'PDF export completed.';
                }),
        icon: const Icon(
          LucideIcons.download,
          size: 16,
        ),
        label: const Text('Download PDF'),
      ),

      // PRINT
      OutlinedButton.icon(
        onPressed: !canExport
            ? null
            : () => _runReportAction(() async {
                  final accepted =
                      await _reportService.printReport(
                    definition: definition,
                    inputs: inputs,
                    result: result,
                  );

                  return accepted
                      ? 'Print request accepted.'
                      : 'Printing cancelled.';
                }),
        icon: const Icon(
          LucideIcons.printer,
          size: 16,
        ),
        label: const Text('Print'),
      ),
    ];

    // CLOSE
    final close = OutlinedButton(
      onPressed: _busy
          ? null
          : () => Navigator.of(context).pop(),
      child: const Text('Close'),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 12,
      ),
      decoration: const BoxDecoration(
        color: _lightGreen,
        border: Border(
          top: BorderSide(color: _border),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // DESKTOP
          if (constraints.maxWidth >= 710) {
            return Row(
              children: [
                for (final button in buttons) ...[
                  button,
                  const SizedBox(width: 8),
                ],
                const Spacer(),
                close,
              ],
            );
          }

          // MOBILE
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment:
                WrapCrossAlignment.center,
            children: [
              ...buttons,
              close,
            ],
          );
        },
      ),
    );
  }
}

// ============================================================================
// FILE: views/falc_page.dart
// ============================================================================



class FalcPage extends ConsumerWidget {
  const FalcPage({super.key});

  static const Color primary = Color(0xFF166534);
  static const Color darkGreen = Color(0xFF064E3B);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textGray = Color(0xFF64748B);
  static const Color borderColor = Color(0xFFE2E8F0);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(falcViewModelProvider);
    final calculators = ref.watch(filteredCalculatorsProvider);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: 28,
          vertical: 30,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // PAGE HEADER
            _buildHeader(),

            const SizedBox(height: 30),

            // SEARCH BAR
            _buildSearchBar(ref),

            const SizedBox(height: 20),

            // CATEGORY TABS
            _buildCategoryTabs(ref, state),

            const SizedBox(height: 28),

            // CALCULATOR CARDS
            _buildCalculatorGrid(
              context,
              calculators,
            ),
          ],
        ),
      ),
    );
  }

  // ====================================
  // PAGE HEADER
  // ====================================

  Widget _buildHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: primary,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            LucideIcons.calculator,
            color: Colors.white,
            size: 25,
          ),
        ),
        const SizedBox(width: 16),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Falc',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: darkGreen,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Calculate, compare and plan your personal finances.',
                style: TextStyle(
                  fontSize: 14,
                  color: textGray,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ====================================
  // SEARCH BAR
  // ====================================

  Widget _buildSearchBar(WidgetRef ref) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 525),
      child: TextField(
        onChanged: (value) {
          ref.read(falcViewModelProvider.notifier).search(value);
        },
        decoration: InputDecoration(
          hintText: 'Search calculators...',
          hintStyle: const TextStyle(
            color: Color(0xFF94A3B8),
            fontSize: 14,
          ),
          prefixIcon: const Icon(
            LucideIcons.search,
            size: 19,
            color: Color(0xFF94A3B8),
          ),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 17,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: borderColor,
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: borderColor,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: primary,
              width: 1.5,
            ),
          ),
        ),
      ),
    );
  }

  // ====================================
  // CATEGORY TABS
  // ====================================

  Widget _buildCategoryTabs(
    WidgetRef ref,
    FalcState state,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _categoryButton(
              ref,
              'All Calculators',
              null,
              state.selectedCategory == null,
            ),

            ...CalculatorCategory.values.map((category) {
              return _categoryButton(
                ref,
                category.title,
                category,
                state.selectedCategory == category,
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _categoryButton(
    WidgetRef ref,
    String label,
    CalculatorCategory? category,
    bool selected,
  ) {
    return Padding(
      padding: const EdgeInsets.only(right: 3),
      child: InkWell(
        onTap: () {
          ref
              .read(falcViewModelProvider.notifier)
              .selectCategory(category);
        },
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 17,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            color: selected ? primary : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: selected
                  ? Colors.white
                  : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }

  // ====================================
  // RESPONSIVE CALCULATOR GRID
  // ====================================

  Widget _buildCalculatorGrid(
    BuildContext context,
    List<CalculatorTopic> calculators,
  ) {
    if (calculators.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 65),
        child: Center(
          child: Text(
            'No calculators found',
            style: TextStyle(
              fontSize: 15,
              color: textGray,
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        final int columns = width >= 1050
            ? 3
            : width >= 650
                ? 2
                : 1;

        const double gap = 20;

        final double cardWidth =
            (width - gap * (columns - 1)) / columns;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: calculators.map((calculator) {
            return SizedBox(
              width: cardWidth,
              child: _buildCalculatorCard(
                context,
                calculator,
              ),
            );
          }).toList(),
        );
      },
    );
  }

  // ====================================
  // CLICKABLE CALCULATOR CARD
  // ====================================

  Widget _buildCalculatorCard(
    BuildContext context,
    CalculatorTopic calculator,
  ) {
    return _ClickableCalculatorCard(
      key: ValueKey('falc-card-${calculator.id}'),
      calculator: calculator,
      onTap: () => showFalcCalculator(
        context,
        calculator.id,
      ),
    );
  }
}

// ========================================
// REUSABLE CLICKABLE CARD
// ALL 46 CALCULATORS
// ========================================

class _ClickableCalculatorCard extends StatefulWidget {
  const _ClickableCalculatorCard({
    super.key,
    required this.calculator,
    required this.onTap,
  });

  final CalculatorTopic calculator;
  final VoidCallback onTap;

  @override
  State<_ClickableCalculatorCard> createState() =>
      _ClickableCalculatorCardState();
}

class _ClickableCalculatorCardState
    extends State<_ClickableCalculatorCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(
      Radius.circular(18),
    );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 170),
      curve: Curves.easeOut,
      constraints: const BoxConstraints(
        minHeight: 185,
      ),
      decoration: BoxDecoration(
        // Hover background
        color: _isHovered
            ? const Color(0xFFF4FCF7)
            : Colors.white,

        borderRadius: radius,

        // Hover border
        border: Border.all(
          color: _isHovered
              ? FalcPage.primary
              : FalcPage.borderColor,
          width: _isHovered ? 1.4 : 1,
        ),

        // Hover shadow
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: _isHovered ? 0.06 : 0.015,
            ),
            blurRadius: _isHovered ? 15 : 8,
            offset: Offset(
              0,
              _isHovered ? 6 : 3,
            ),
          ),
        ],
      ),

      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,

        // Entire card is clickable.
        child: InkWell(
          onTap: widget.onTap,

          // Detect mouse hover.
          onHover: (hovered) {
            if (_isHovered != hovered) {
              setState(() {
                _isHovered = hovered;
              });
            }
          },

          // Change mouse pointer into hand icon.
          mouseCursor: SystemMouseCursors.click,

          borderRadius: radius,
          hoverColor: Colors.transparent,

          // Click ripple effect.
          splashColor: FalcPage.primary.withValues(
            alpha: 0.10,
          ),

          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // =================================
                // CARD ICON AND TITLE
                // =================================

                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCF2E4),
                        borderRadius:
                            BorderRadius.circular(11),
                      ),
                      child: Icon(
                        widget.calculator.icon,
                        color: FalcPage.primary,
                        size: 21,
                      ),
                    ),

                    const SizedBox(width: 14),

                    Expanded(
                      child: Text(
                        widget.calculator.title,
                        style: const TextStyle(
                          color: FalcPage.darkGreen,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // =================================
                // CARD DESCRIPTION
                // =================================

                Text(
                  widget.calculator.description,
                  style: const TextStyle(
                    color: FalcPage.textGray,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 18),

                // =================================
                // CALCULATE TEXT AND ARROW
                // The whole card handles the tap.
                // =================================

                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Calculate',
                      style: TextStyle(
                        color: FalcPage.primary,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),

                    SizedBox(width: 7),

                    Icon(
                      LucideIcons.arrowRight,
                      size: 16,
                      color: FalcPage.primary,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


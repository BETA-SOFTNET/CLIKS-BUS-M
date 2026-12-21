import 'emi/emi.dart';
import 'loan_eligibility/loan_eligibility.dart';
import 'loan_interest/loan_interest.dart';
import 'loan_prepayment/loan_prepayment.dart';
import 'loan_comparison/loan_comparison.dart';
import 'debt_to_income/debt_to_income.dart';
import 'credit_card_payoff/credit_card_payoff.dart';
import 'credit_card_minimum/credit_card_minimum.dart';
import 'credit_utilization/credit_utilization.dart';
import 'loan_processing_fee/loan_processing_fee.dart';
import 'home_loan/home_loan.dart';
import 'vehicle_loan/vehicle_loan.dart';
import '../core/calculators_definition.dart';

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
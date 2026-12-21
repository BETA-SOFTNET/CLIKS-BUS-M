import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

CalcResult calculateFinancialSimulator(Map<String, double> v) {
  final price = v['price']!;
  final isEmi = (v['paymentMethod'] ?? 0) >= 0.5;
  final cash = v['cash'] ?? 0;
  final inflow = v['inflow'] ?? 0;
  final bills = v['bills'] ?? 0;
  final existingEmis = v['existingEmis'] ?? 0;
  final plannedSavings = v['plannedSavings'] ?? 0;
  final reserve = v['reserve'] ?? 0;
  final down = (v['down'] ?? 0).clamp(0.0, price);
  final apr = v['apr'] ?? 12;
  final months = (v['months'] ?? 12).toInt().clamp(1, 600);

  final principal = nonNegative(price - down);
  final emi = principal > 0 ? loanEmi(principal, apr, months) : 0.0;
  final totalInterest = nonNegative((emi * months) - principal);
  final emiTotalCost = down + (emi * months);

  final immediatePayment = isEmi ? down : price;
  final monthlyEmiOut = isEmi ? emi : 0.0;
  final totalInterestOut = isEmi ? totalInterest : 0.0;
  final totalCostOut = isEmi ? emiTotalCost : price;

  final baseBeforeSavings = cash + inflow - bills - existingEmis;
  final projected30Day =
      baseBeforeSavings - immediatePayment - monthlyEmiOut - plannedSavings;
  final affordableSavings = nonNegative(
    baseBeforeSavings - immediatePayment - monthlyEmiOut,
  );
  final savingsImpact = affordableSavings >= plannedSavings
      ? 0.0
      : (plannedSavings - affordableSavings);
  final reserveImpact = projected30Day >= reserve ? 0.0 : (reserve - projected30Day);
  final remainingAvailable = projected30Day - reserve;

  return CalcResult(
    [
      CalcValue('Available Balance Before Purchase', cash),
      CalcValue('Immediate Purchase Payment', immediatePayment),
      CalcValue('Monthly EMI', monthlyEmiOut),
      CalcValue('Total Loan Interest', totalInterestOut),
      CalcValue('Total Purchase Cost', totalCostOut),
      CalcValue('Projected Balance After 30 Days', projected30Day),
      CalcValue('Savings Impact', savingsImpact),
      CalcValue('Emergency Reserve Impact', reserveImpact),
      CalcValue('Remaining Available Cash', remainingAvailable),
    ],
    explanation:
        'Simulation Only — No Real Transactions. The EMI scenario assumes one installment within 30 days. The 30-day balance subtracts planned savings once. The emergency reserve is earmarked from that balance. Difference means EMI minus Cash.',
  );
}

final financialSimulatorDefinition = CalculatorDefinition(
  id: 'financial_simulator',
  title: 'Financial Simulator',
  description:
      'Compare a cash purchase and EMI financing against your next 30 days of cash flow.',
  category: CalculatorCategory.financialPlanning,
  icon: LucideIcons.arrowLeftRight,
  fields: [
    textInput('purchaseName', 'Purchase Name'),
    amount('price', 'Purchase Amount', min: 0.01),
    select('paymentMethod', 'Payment Method', const [
      CalcOption(0, 'Cash'),
      CalcOption(1, 'EMI'),
    ], initial: '0'),
    amount('cash', 'Available Liquid Balance', min: 0, optional: true),
    amount('inflow', 'Expected Confirmed Income — Next 30 Days', optional: true),
    amount('bills', 'Upcoming Bills — Next 30 Days', optional: true),
    amount('existingEmis', 'Existing EMIs — Next 30 Days', optional: true),
    amount('plannedSavings', 'Planned Savings — Next 30 Days', optional: true),
    amount('reserve', 'Emergency Reserve', optional: true),
    amount('down', 'EMI Down Payment', optional: true),
    rate('apr', 'EMI Annual Rate (%)', initial: '12', optional: true),
    count('months', 'EMI Tenure (Months)', min: 1, max: 600, initial: '12', optional: true),
  ],
  calculate: calculateFinancialSimulator,
  assumptions:
      'Simulation Only — No Real Transactions. The EMI scenario assumes one installment within 30 days. The 30-day balance subtracts planned savings once. The emergency reserve is earmarked from that balance. Difference means EMI minus Cash.',
);
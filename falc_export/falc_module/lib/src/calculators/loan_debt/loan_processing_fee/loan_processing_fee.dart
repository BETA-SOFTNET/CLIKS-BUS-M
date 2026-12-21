import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../../models/calculators.dart';

CalcResult calculateLoanProcessingFee(Map<String, double> v) {
  final loanAmount = v['principal']!;
  final isPercentage = (v['feeType'] ?? 0) == 0;
  final feeValue = v['feeValue'] ?? 0;
  final processingFee = isPercentage ? (loanAmount * feeValue / 100) : feeValue;
  final taxPct = v['taxPct'] ?? 0;
  final taxOnFee = processingFee * taxPct / 100;
  final otherCharges = v['other'] ?? 0;
  final totalCharges = processingFee + taxOnFee + otherCharges;
  final isDeducted = (v['paymentMethod'] ?? 0) == 0;

  if (isDeducted && totalCharges > loanAmount) {
    throw const CalculatorValidationException('Charges exceed the loan amount.');
  }

  final netDisbursement = isDeducted ? (loanAmount - totalCharges) : loanAmount;
  final chargesPaidSeparately = isDeducted ? 0.0 : totalCharges;

  return CalcResult(
    [
      CalcValue('Processing Fee', processingFee),
      CalcValue('Tax on Processing Fee', taxOnFee),
      CalcValue('Total Charges', totalCharges),
      CalcValue('Net Loan Disbursement', netDisbursement),
    ],
    breakdown: [
      CalcValue('Other Charges', otherCharges),
      CalcValue(
        'Charges are',
        0,
        displayText: isDeducted ? 'Deducted from loan amount' : 'Paid separately',
      ),
      CalcValue('Charges paid separately', chargesPaidSeparately),
    ],
    explanation:
        'Tax is applied to the processing fee only. Other charges are added as entered; their tax treatment may differ by lender.',
  );
}

final loanProcessingFeeDefinition = CalculatorDefinition(
  id: 'loan_processing_fee',
  title: 'Loan Processing Fee Calculator',
  description: 'Estimate loan fees, taxes, other charges and net disbursement.',
  category: CalculatorCategory.loanDebt,
  icon: LucideIcons.receipt,
  fields: [
    amount('principal', 'Loan Amount', min: 0.01),
    select(
      'feeType',
      'Processing Fee Type',
      const [
        CalcOption(0, 'Percentage'),
        CalcOption(1, 'Flat Amount'),
      ],
      initial: '0',
    ),
    amount('feeValue', 'Processing Fee'),
    rate('taxPct', 'Tax on Processing Fee (%)', optional: true),
    amount('other', 'Other Charges', optional: true),
    select(
      'paymentMethod',
      'Fee Payment Method',
      const [
        CalcOption(0, 'Deducted from loan'),
        CalcOption(1, 'Paid separately'),
      ],
      initial: '0',
    ),
  ],
  calculate: calculateLoanProcessingFee,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);
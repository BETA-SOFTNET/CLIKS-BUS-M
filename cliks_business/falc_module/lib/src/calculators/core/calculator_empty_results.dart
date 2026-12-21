// Display-only preview metrics for the 46 Falc calculators.
// No calculation is performed and these values must NEVER be exported.
// Keep these metric labels in sync if a calculator formula changes its outputs.
import 'calculators_definition.dart';

class CalculatorEmptyResults {
  const CalculatorEmptyResults._();

  static const Map<String, CalcResult> _templates = {
    'debt_to_income': CalcResult(
      [
        CalcValue('Debt-to-Income Ratio', 0, type: CalcValueType.percent),
        CalcValue('Risk Band', 0, displayText: 'Not calculated'),
        CalcValue('Monthly Debt', 0),
        CalcValue('Remaining Income', 0),
      ],
    ),
    'credit_card_minimum': CalcResult(
      [
        CalcValue('Estimated Monthly Payment', 0),
        CalcValue('Total Interest', 0),
        CalcValue('Total Repayment', 0),
        CalcValue('Estimated Payoff Duration', 0, type: CalcValueType.months),
      ],
      explanation:
          'Payment is the greater of the entered percentage of the statement balance or the fixed minimum amount, capped at the amount due. No new purchases are included.',
    ),
    'loan_interest': CalcResult(
      [
        CalcValue('Total Interest', 0),
        CalcValue('Monthly EMI', 0),
        CalcValue('Total Repayment', 0),
        CalcValue('Effective Cost %', 0, type: CalcValueType.percent),
      ],
      breakdown: [
        CalcValue('Loan Tenure', 0, displayText: '0 months'),
      ],
    ),
    'emi': CalcResult(
      [
        CalcValue('Monthly EMI', 0),
        CalcValue('Principal Amount', 0),
        CalcValue('Total Interest', 0),
        CalcValue('Total Repayment', 0),
      ],
    ),
    'loan_prepayment': CalcResult(
      [
        CalcValue('Interest Saved', 0),
        CalcValue('Months Saved', 0, type: CalcValueType.integer),
        CalcValue('Original Interest', 0),
        CalcValue('New Interest', 0),
      ],
      breakdown: [
        CalcValue('Original Loan Tenure', 0, displayText: '0 months'),
        CalcValue('Regular Monthly EMI', 0),
        CalcValue('Extra Monthly Prepayment', 0),
        CalcValue('New Payoff Duration', 0, displayText: '0 months'),
      ],
      explanation:
          'Assumes consistent extra monthly principal prepayment with zero prepayment penalty.',
    ),
    'home_loan': CalcResult(
      [
        CalcValue('Monthly EMI', 0),
        CalcValue('Principal Amount', 0),
        CalcValue('Total Interest', 0),
        CalcValue('Total Repayment', 0),
      ],
    ),
    'loan_processing_fee': CalcResult(
      [
        CalcValue('Processing Fee', 0),
        CalcValue('Tax on Processing Fee', 0),
        CalcValue('Total Charges', 0),
        CalcValue('Net Loan Disbursement', 0),
      ],
      breakdown: [
        CalcValue('Other Charges', 0),
        CalcValue('Charges are', 0, displayText: 'Deducted from loan amount'),
        CalcValue('Charges paid separately', 0),
      ],
    ),
    'vehicle_loan': CalcResult(
      [
        CalcValue('Monthly EMI', 0),
        CalcValue('Principal Amount', 0),
        CalcValue('Total Interest', 0),
        CalcValue('Total Repayment', 0),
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
        CalcValue('Better Option', 0, displayText: 'Not calculated'),
        CalcValue('Total Savings', 0),
        CalcValue('Loan A EMI', 0),
        CalcValue('Loan B EMI', 0),
      ],
      breakdown: [
        CalcValue('Loan A Tenure', 0, displayText: '0 months'),
        CalcValue('Loan B Tenure', 0, displayText: '0 months'),
        CalcValue('Loan A Total Interest', 0),
        CalcValue('Loan B Total Interest', 0),
        CalcValue('Loan A Total Repayment', 0),
        CalcValue('Loan B Total Repayment', 0),
      ],
      explanation:
          'Compares total repayment outflow across two reducing-balance loan offers.',
    ),
    'loan_eligibility': CalcResult(
      [
        CalcValue('Eligible Loan Amount', 0),
        CalcValue('Max Affordable EMI', 0),
        CalcValue('Monthly Income', 0),
        CalcValue('Existing EMIs', 0),
      ],
      breakdown: [
        CalcValue('FOIR Ratio Applied', 0, displayText: '0%'),
        CalcValue('Interest Rate', 0, displayText: '0% p.a.'),
        CalcValue('Loan Tenure', 0, displayText: '0 months'),
      ],
      explanation:
          'Assumes 0% Fixed Obligation to Income Ratio (FOIR) net of existing EMIs.',
    ),
    'leave_deduction': CalcResult(
      [
        CalcValue('Leave Deduction', 0),
        CalcValue('Net Salary Payable', 0),
        CalcValue('Per-Day Rate', 0),
      ],
    ),
    'income_tax': CalcResult(
      [
        CalcValue('Total Tax Liability', 0),
        CalcValue('Taxable Income', 0),
        CalcValue('Standard Deduction', 0),
        CalcValue('Effective Tax Rate', 0, type: CalcValueType.percent),
      ],
      breakdown: [
        CalcValue('Financial Year', 2026, displayText: 'FY 2026-27 (AY 2027-28)'),
        CalcValue('Slab Tax (Before 87A Rebate)', 0),
        CalcValue('Section 87A Rebate', 0, displayText: '-₹0'),
        CalcValue('Surcharge', 0),
        CalcValue('Health & Education Cess (4%)', 0),
      ],
      explanation:
          'Calculated using verified Indian Income Tax slabs for FY 2026-27.',
    ),
    'salary_hike': CalcResult(
      [
        CalcValue('Revised Salary', 0),
        CalcValue('Increment Amount', 0),
        CalcValue('Annual Revised CTC', 0),
      ],
    ),
    'tax_regime': CalcResult(
      [
        CalcValue('Recommended Regime', 0, displayText: 'Not calculated'),
        CalcValue('Tax Saved', 0),
        CalcValue('New Regime Tax', 0),
        CalcValue('Old Regime Tax', 0),
      ],
      explanation:
          'Side-by-side comparison for FY 2026-27 using verified Indian tax slabs.',
    ),
    'gratuity': CalcResult(
      [
        CalcValue('Estimated Gratuity', 0),
        CalcValue('Eligibility Status', 0, displayText: 'Not calculated'),
        CalcValue('Monthly Basic + DA', 0),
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
        CalcValue('Total Amount (Incl. GST)', 0),
        CalcValue('Base Amount (Excl. GST)', 0),
        CalcValue('Total GST', 0),
        CalcValue('CGST / SGST (Each)', 0),
      ],
    ),
    'hra': CalcResult(
      [
        CalcValue('Exempt HRA (Sec 10(13A))', 0),
        CalcValue('Taxable HRA', 0),
        CalcValue('Rent Paid - 10% Basic', 0),
        CalcValue('50% of Basic', 0),
      ],
    ),
    'salary': CalcResult(
      [
        CalcValue('Estimated Monthly Take-Home', 0),
        CalcValue('Annual Take-Home', 0),
        CalcValue('Estimated Annual Tax (New)', 0),
        CalcValue('Annual EPF + Prof. Tax', 0),
      ],
      explanation:
          'Estimated under New Tax Regime (FY 2026-27) minus employee EPF and Professional Tax.',
    ),
    'fd': CalcResult(
      [
        CalcValue('Maturity Amount (Guaranteed)', 0),
        CalcValue('Principal Deposited', 0),
        CalcValue('Total Interest Earned', 0),
      ],
    ),
    'compound_interest': CalcResult(
      [
        CalcValue('Total Amount', 0),
        CalcValue('Principal', 0),
        CalcValue('Compound Interest', 0),
      ],
      explanation:
          'A = P × (1 + r/n)^(n×t) with n = 4 compounding periods/year.',
    ),
    'cagr': CalcResult(
      [
        CalcValue('CAGR %', 0, type: CalcValueType.percent),
        CalcValue('Total Growth', 0),
        CalcValue('Initial Value', 0),
        CalcValue('Final Value', 0),
      ],
    ),
    'lumpsum': CalcResult(
      [
        CalcValue('Estimated Maturity Value', 0),
        CalcValue('Invested Amount', 0),
        CalcValue('Estimated Returns', 0),
      ],
      explanation:
          'Market-linked returns are projected assuming annual compounding.',
    ),
    'epf': CalcResult(
      [
        CalcValue('Estimated EPF Corpus', 0),
        CalcValue('Total Contributions', 0),
        CalcValue('Interest Earned', 0),
        CalcValue('Monthly Contribution', 0),
      ],
      explanation:
          'Assumes constant basic salary and EPFO-notified annual interest rate.',
    ),
    'sip': CalcResult(
      [
        CalcValue('Estimated Maturity Value', 0),
        CalcValue('Total Invested', 0),
        CalcValue('Estimated Market Returns', 0),
      ],
      explanation:
          'Market-linked returns are estimated and not guaranteed; compounded monthly.',
    ),
    'chit_fund': CalcResult(
      [
        CalcValue('Total Contribution', 0),
        CalcValue('Estimated Dividend', 0),
        CalcValue('Estimated Net Payout', 0),
        CalcValue('Estimated Net Benefit', 0),
      ],
      breakdown: [
        CalcValue('Auction Discount Amount', 0),
        CalcValue('Foreman Commission (shown separately)', 0),
      ],
    ),
    'ppf': CalcResult(
      [
        CalcValue('PPF Maturity Value', 0),
        CalcValue('Total Invested', 0),
        CalcValue('Tax-Free Interest', 0),
      ],
      explanation:
          'Max ₹1,50,000/year PPF cap applied; EEE tax-exempt under Indian law.',
    ),
    'roi': CalcResult(
      [
        CalcValue('ROI %', 0, type: CalcValueType.percent),
        CalcValue('Net Gain / Loss', 0),
        CalcValue('Amount Invested', 0),
        CalcValue('Final Value', 0),
      ],
    ),
    'swp': CalcResult(
      [
        CalcValue('Remaining Balance', 0),
        CalcValue('Total Withdrawn', 0),
        CalcValue('Initial Corpus', 0),
      ],
      explanation:
          'Market-linked return assumption; withdrawals happen monthly at end of period.',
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
        CalcValue('Estimated NPS Corpus', 0),
        CalcValue('Lumpsum Withdrawal', 0),
        CalcValue('Annuity Corpus', 0),
        CalcValue('Total Invested', 0),
      ],
    ),
    'rd': CalcResult(
      [
        CalcValue('Maturity Amount', 0),
        CalcValue('Total Deposited', 0),
        CalcValue('Interest Earned', 0),
      ],
    ),
    'home_affordability': CalcResult(
      [
        CalcValue('Affordable Home Price', 0),
        CalcValue('Max Home Loan', 0),
        CalcValue('Max Monthly EMI (45%)', 0),
        CalcValue('Loan Tenure', 0, type: CalcValueType.months),
      ],
    ),
    'retirement': CalcResult(
      [
        CalcValue(
          'Years Until Retirement',
          0,
          type: CalcValueType.integer,
        ),
        CalcValue('Estimated Retirement Corpus', 0),
        CalcValue('Required Retirement Corpus', 0),
        CalcValue('Total Invested Amount', 0),
        CalcValue('Estimated Investment Returns', 0),
        CalcValue(
          'Inflation-Adjusted Monthly Retirement Expenses',
          0,
        ),
        CalcValue('Retirement Funding Surplus or Shortfall', 0),
        CalcValue('Required Monthly Investment', 0),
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
        CalcValue('Unallocated / Balance', 0),
        CalcValue('Total Allocated', 0),
        CalcValue('Savings Rate', 0, type: CalcValueType.percent),
      ],
    ),
    'financial_simulator': CalcResult(
      [
        CalcValue('Available Balance Before Purchase', 0),
        CalcValue('Immediate Purchase Payment', 0),
        CalcValue('Monthly EMI', 0),
        CalcValue('Total Loan Interest', 0),
        CalcValue('Total Purchase Cost', 0),
        CalcValue('Projected Balance After 30 Days', 0),
        CalcValue('Savings Impact', 0),
        CalcValue('Emergency Reserve Impact', 0),
        CalcValue('Remaining Available Cash', 0),
      ],
      explanation:
          'Simulation Only — No Real Transactions. The EMI scenario assumes one installment within 30 days. The 30-day balance subtracts planned savings once. The emergency reserve is earmarked from that balance. Difference means EMI minus Cash. Savings impact compares affordable planned savings against the baseline. Reserve impact shows any shortfall against the reserve target.',
    ),
    'price_comparison': CalcResult(
      [
        CalcValue('Better Value', 0, displayText: 'Not calculated'),
        CalcValue('Option A Unit Price', 0),
        CalcValue('Option B Unit Price', 0),
      ],
    ),
    'electricity_cost': CalcResult(
      [
        CalcValue('Monthly Electricity Cost', 0),
        CalcValue('Daily Units (kWh)', 0, type: CalcValueType.decimal),
        CalcValue('Daily Cost', 0),
        CalcValue('Annual Cost', 0),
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
        CalcValue('0% of 0', 0, type: CalcValueType.decimal),
        CalcValue('0 as % of 0', 0, type: CalcValueType.percent),
      ],
      explanation: 'Standard bidirectional percentage calculation.',
    ),
    'discount': CalcResult(
      [
        CalcValue('Final Price', 0),
        CalcValue('You Save', 0),
        CalcValue('Original Price', 0),
      ],
    ),
    'gold_purchase': CalcResult(
      [
        CalcValue('Gold Value', 0),
        CalcValue('Making Charges', 0),
        CalcValue('Wastage Amount', 0),
        CalcValue('Tax Amount', 0),
        CalcValue('Final Purchase Price', 0),
      ],
    ),
    'currency_converter': CalcResult(
      [
        CalcValue('Converted (INR)', 0, displayText: '₹0'),
        CalcValue('Manual Exchange Rate (1 USD)', 0, displayText: '0 INR'),
      ],
    ),
  };

  static bool hasTemplate(String calculatorId) => _templates.containsKey(calculatorId);

  static CalcResult forId(String calculatorId) =>
      _templates[calculatorId] ?? const CalcResult([CalcValue('Result', 0)]);
}

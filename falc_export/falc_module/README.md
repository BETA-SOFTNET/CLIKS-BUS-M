# Falc Module (`falc_module`)

Self-contained Flutter package containing the complete **Falc** financial calculator suite (UI, design system, Riverpod ViewModels, 46 calculators across 5 categories, EMI amortization schedule, and CSV/PDF/Print export).

## Categories & Calculators (46 Total)
1. **Loan & Debt (13)**: EMI, Home Loan, Vehicle Loan, Loan Interest, Loan Eligibility, Loan Prepayment, Loan Comparison, Loan Processing Fee, Debt-to-Income, Credit Card Payoff, Credit Card Minimum, Credit Utilization.
2. **Savings & Investment (13)**: SIP, Lumpsum, FD, RD, PPF, EPF, NPS, Compound Interest, Simple Interest, CAGR, ROI, SWP, Chit Fund.
3. **Tax & Salary (9)**: Income Tax, Tax Regime, GST, TDS, Salary, Salary Hike, HRA, Gratuity, Leave Deduction.
4. **Financial Planning (5)**: Retirement, Monthly Budget, Net Worth, Home Affordability, Financial Simulator.
5. **Daily Finance (7)**: Percentage, Discount, Currency Converter, Fuel Cost, Electricity Cost, Price Comparison, Gold Purchase.

## Usage
Add to your `pubspec.yaml`:
```yaml
dependencies:
  falc_module:
    path: ./falc_module
```

Wrap your app in `ProviderScope` and render `FalcPage()` (or open any calculator directly with `showFalcCalculator(context, calculator)`).

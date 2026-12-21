import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

double _slabTaxForSlabs(double taxable, List<(double limit, double rate)> slabs) {
  var remaining = taxable;
  var prev = 0.0;
  var tax = 0.0;
  for (final (limit, rate) in slabs) {
    if (remaining <= 0) break;
    final slice = limit.isInfinite
        ? remaining
        : (remaining > (limit - prev) ? (limit - prev) : remaining);
    if (slice > 0) {
      tax += slice * rate;
      remaining -= slice;
    }
    prev = limit;
  }
  return tax;
}

CalcResult calculateIncomeTax(Map<String, double> v) {
  final fy = (v['fy'] ?? 2026).round();
  final isOld = (v['regime'] ?? 0) == 1;
  final gross = v['gross']!;
  final via = isOld ? (v['via'] ?? 0.0) : 0.0;

  final fyLabel = switch (fy) {
    2026 => 'FY 2026-27 (AY 2027-28)',
    2025 => 'FY 2025-26 (AY 2026-27)',
    2024 => 'FY 2024-25 (AY 2025-26)',
    _ => 'FY 2023-24 (AY 2024-25)',
  };
  final fyShort = switch (fy) {
    2026 => 'FY 2026-27',
    2025 => 'FY 2025-26',
    2024 => 'FY 2024-25',
    _ => 'FY 2023-24',
  };

  final standardDeduction = gross <= 0
      ? 0.0
      : (isOld ? 50000.0 : (fy >= 2024 ? 75000.0 : 50000.0));
  final taxable = nonNegative(gross - standardDeduction - via);

  final double slabTax;
  final double rebate;
  if (isOld) {
    slabTax = _slabTaxForSlabs(taxable, const [
      (250000, 0.0),
      (500000, 0.05),
      (1000000, 0.20),
      (double.infinity, 0.30),
    ]);
    rebate = taxable <= 500000 ? slabTax : 0.0;
  } else if (fy >= 2025) {
    slabTax = _slabTaxForSlabs(taxable, const [
      (400000, 0.0),
      (800000, 0.05),
      (1200000, 0.10),
      (1600000, 0.15),
      (2000000, 0.20),
      (2400000, 0.25),
      (double.infinity, 0.30),
    ]);
    rebate = taxable <= 1200000 ? slabTax : 0.0;
  } else if (fy == 2024) {
    slabTax = _slabTaxForSlabs(taxable, const [
      (300000, 0.0),
      (700000, 0.05),
      (1000000, 0.10),
      (1200000, 0.15),
      (1500000, 0.20),
      (double.infinity, 0.30),
    ]);
    rebate = taxable <= 700000 ? slabTax : 0.0;
  } else {
    slabTax = _slabTaxForSlabs(taxable, const [
      (300000, 0.0),
      (600000, 0.05),
      (900000, 0.10),
      (1200000, 0.15),
      (1500000, 0.20),
      (double.infinity, 0.30),
    ]);
    rebate = taxable <= 700000 ? slabTax : 0.0;
  }

  final taxAfterRebate = nonNegative(slabTax - rebate);
  final surchargeRate = taxable > 50000000
      ? (isOld ? 0.37 : 0.25)
      : taxable > 20000000
          ? 0.25
          : taxable > 10000000
              ? 0.15
              : taxable > 5000000
                  ? 0.10
                  : 0.0;
  final surcharge = taxAfterRebate * surchargeRate;
  final cess = (taxAfterRebate + surcharge) * 0.04;
  final totalTax = taxAfterRebate + surcharge + cess;
  final effectiveRate = ratioPct(totalTax, gross);

  return CalcResult(
    [
      CalcValue('Total Tax Liability', totalTax),
      CalcValue('Taxable Income', taxable),
      CalcValue('Standard Deduction', standardDeduction),
      CalcValue('Effective Tax Rate', effectiveRate, type: CalcValueType.percent),
    ],
    breakdown: [
      CalcValue('Financial Year', fy.toDouble(), displayText: fyLabel),
      CalcValue('Slab Tax (Before 87A Rebate)', slabTax),
      CalcValue(
        'Section 87A Rebate',
        rebate,
        displayText: '-${formatCalcValue(CalcValue('', rebate))}',
      ),
      CalcValue('Surcharge', surcharge),
      CalcValue('Health & Education Cess (4%)', cess),
    ],
    explanation: 'Calculated using verified Indian Income Tax slabs for $fyShort.',
  );
}

final incomeTaxDefinition = CalculatorDefinition(
  id: 'income_tax',
  title: 'Income Tax Calculator',
  description: 'Estimate annual Indian income tax using verified FY slabs.',
  category: CalculatorCategory.taxSalary,
  icon: LucideIcons.shieldCheck,
  fields: [
    select(
      'fy',
      'Financial Year',
      const [
        CalcOption(2026, 'FY 2026-27 (AY 2027-28)'),
        CalcOption(2025, 'FY 2025-26 (AY 2026-27)'),
        CalcOption(2024, 'FY 2024-25 (AY 2025-26)'),
        CalcOption(2023, 'FY 2023-24 (AY 2024-25)'),
      ],
      initial: '2026',
    ),
    select(
      'regime',
      'Tax Regime',
      const [
        CalcOption(0, 'New Regime'),
        CalcOption(1, 'Old Regime'),
      ],
      initial: '0',
    ),
    amount('gross', 'Gross Annual Salary', min: 0),
    amount('via', 'Eligible VI-A Deductions (Old)', optional: true),
  ],
  calculate: calculateIncomeTax,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);
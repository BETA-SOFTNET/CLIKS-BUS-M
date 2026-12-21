import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

double _newRegimeTaxForFy(double taxable, int fy) {
  final slabs = fy >= 2025
      ? const [
          (400000.0, 0.0),
          (800000.0, 0.05),
          (1200000.0, 0.10),
          (1600000.0, 0.15),
          (2000000.0, 0.20),
          (2400000.0, 0.25),
          (double.infinity, 0.30),
        ]
      : fy == 2024
          ? const [
              (300000.0, 0.0),
              (700000.0, 0.05),
              (1000000.0, 0.10),
              (1200000.0, 0.15),
              (1500000.0, 0.20),
              (double.infinity, 0.30),
            ]
          : const [
              (300000.0, 0.0),
              (600000.0, 0.05),
              (900000.0, 0.10),
              (1200000.0, 0.15),
              (1500000.0, 0.20),
              (double.infinity, 0.30),
            ];
  var remaining = taxable;
  var prev = 0.0;
  var slabTax = 0.0;
  for (final (limit, rate) in slabs) {
    if (remaining <= 0) break;
    final slice = limit.isInfinite
        ? remaining
        : (remaining > (limit - prev) ? (limit - prev) : remaining);
    if (slice > 0) {
      slabTax += slice * rate;
      remaining -= slice;
    }
    prev = limit;
  }
  final rebateLimit = fy >= 2025 ? 1200000.0 : 700000.0;
  final afterRebate = taxable <= rebateLimit ? 0.0 : slabTax;
  return afterRebate * 1.04;
}

CalcResult calculateSalary(Map<String, double> v) {
  final fy = (v['fy'] ?? 2026).round();
  final fyShort = switch (fy) {
    2026 => 'FY 2026-27',
    2025 => 'FY 2025-26',
    2024 => 'FY 2024-25',
    _ => 'FY 2023-24',
  };
  final ctc = v['ctc']!;
  final epf = v['epf'] ?? 0.0;
  final pt = v['pt'] ?? 0.0;
  final stdDed = fy >= 2024 ? 75000.0 : 50000.0;
  final taxable = nonNegative(ctc - stdDed - pt);
  final annualTax = _newRegimeTaxForFy(taxable, fy);
  final epfPlusPt = epf + pt;

  if (annualTax + epfPlusPt > ctc) {
    throw const CalculatorValidationException(
      'Annual deductions exceed Annual CTC.',
    );
  }

  final annualTakeHome = nonNegative(ctc - annualTax - epfPlusPt);
  final monthlyTakeHome = annualTakeHome / 12;

  return CalcResult(
    [
      CalcValue('Estimated Monthly Take-Home', monthlyTakeHome),
      CalcValue('Annual Take-Home', annualTakeHome),
      CalcValue('Estimated Annual Tax (New)', annualTax),
      CalcValue('Annual EPF + Prof. Tax', epfPlusPt),
    ],
    explanation:
        'Estimated under New Tax Regime ($fyShort) minus employee EPF and Professional Tax.',
  );
}

final salaryDefinition = CalculatorDefinition(
  id: 'salary',
  title: 'Salary Calculator',
  description: 'Calculate gross CTC and estimated monthly take-home salary.',
  category: CalculatorCategory.taxSalary,
  icon: LucideIcons.briefcaseBusiness,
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
    amount('ctc', 'Annual CTC', min: 0.01),
    amount('epf', 'Annual Employee EPF', optional: true),
    amount('pt', 'Annual Professional Tax', optional: true),
  ],
  calculate: calculateSalary,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);
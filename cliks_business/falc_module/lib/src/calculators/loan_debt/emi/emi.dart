
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/calculators_definition.dart';
import '../../../models/calculators.dart';
import 'emi_schedule_service.dart';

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
    ),
    rate(
      'apr',
      'Interest Rate (% p.a.)',
    ),
    numeric(
      'tenure',
      'Loan Tenure',
      min: 0.01,
      max: 600,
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

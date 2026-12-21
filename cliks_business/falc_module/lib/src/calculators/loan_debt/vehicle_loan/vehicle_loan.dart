import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../../models/calculators.dart';
import '../emi/emi_schedule_service.dart';

CalcResult calculateVehicleLoan(Map<String, double> v) {
  try {
    final principal = v['principal']!;
    final annualRate = v['apr']!;
    final tenure = v['tenure']!;
    final unit = v['unit']!;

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
      explanation: 'Reducing balance monthly compounding EMI formula.',
    );
  } on EmiScheduleException catch (error) {
    throw CalculatorValidationException(error.message);
  }
}

final vehicleLoanDefinition = CalculatorDefinition(
  id: 'vehicle_loan',
  title: 'Vehicle Loan Calculator',
  description: 'Calculate car and bike loan monthly EMIs and interest.',
  category: CalculatorCategory.loanDebt,
  icon: LucideIcons.car,
  fields: [
    amount('principal', 'Vehicle Loan Amount', min: 0.01),
    rate('apr', 'Interest Rate (% p.a.)'),
    numeric('tenure', 'Loan Tenure', min: 0.01, max: 600),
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
  calculate: calculateVehicleLoan,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);
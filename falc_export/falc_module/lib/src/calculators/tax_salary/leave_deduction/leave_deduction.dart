import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../../models/calculators.dart';

CalcResult calculateLeaveDeduction(Map<String, double> v) {
  final salary = v['salary']!;
  final divisor = v['divisor']!;
  final days = v['days']!;
  if (days > divisor) {
    throw const CalculatorValidationException(
      'Unpaid leave days cannot exceed working days per month.',
    );
  }
  final perDay = salary / divisor;
  final deduction = perDay * days;
  return CalcResult(
    [
      CalcValue('Leave Deduction', deduction),
      CalcValue('Net Salary Payable', salary - deduction),
      CalcValue('Per-Day Rate', perDay),
    ],
    explanation:
        'Calculated using configured company policy (${divisor.toStringAsFixed(0)} billable days/month).',
  );
}

final leaveDeductionDefinition = CalculatorDefinition(
  id: 'leave_deduction',
  title: 'Leave Deduction Calculator',
  description: 'Calculate unpaid leave salary deductions using your company policy.',
  category: CalculatorCategory.taxSalary,
  icon: LucideIcons.receipt,
  fields: [
    amount('salary', 'Monthly Gross Salary', min: 0.01),
    numeric('divisor', 'Policy Working Days / Month', min: 1, max: 31, initial: '30'),
    numeric('days', 'Unpaid Leave Days', min: 0, max: 31),
  ],
  calculate: calculateLeaveDeduction,
  assumptions: 'Calculated using configured company policy.',
);
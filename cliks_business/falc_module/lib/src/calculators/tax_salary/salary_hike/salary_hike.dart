import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../../models/calculators.dart';

CalcResult calculateSalaryHike(Map<String, double> v) {
  final monthly = v['salary']!;
  final hike = v['hike'] ?? 0;
  final increment = monthly * hike / 100;
  final revisedMonthly = monthly + increment;
  return CalcResult(
    [
      CalcValue('Revised Salary', revisedMonthly),
      CalcValue('Increment Amount', increment),
      CalcValue('Annual Revised CTC', revisedMonthly * 12),
    ],
    explanation: 'Direct percentage increment on current monthly/annual salary.',
  );
}

final salaryHikeDefinition = CalculatorDefinition(
  id: 'salary_hike',
  title: 'Salary Hike Calculator',
  description: 'Calculate salary increment amount and revised CTC.',
  category: CalculatorCategory.taxSalary,
  icon: LucideIcons.trendingUp,
  fields: [
    amount('salary', 'Current Monthly Salary', min: 0.01),
    rate('hike', 'Hike Percentage (%)', initial: '0'),
  ],
  calculate: calculateSalaryHike,
  assumptions: 'Direct percentage increment on current monthly/annual salary.',
);
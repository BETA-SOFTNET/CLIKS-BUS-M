import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../../models/calculators.dart';

CalcResult calculateGratuity(Map<String, double> v) {
  final salary = v['salary']!;
  final years = v['years']!;
  final eligible = years >= 5;
  final gratuity = eligible ? (salary * 15 / 26 * years) : 0.0;
  final status = eligible ? 'Eligible (5+ yrs)' : 'Not Eligible (< 5 yrs)';

  return CalcResult(
    [
      CalcValue('Estimated Gratuity', gratuity),
      CalcValue('Eligibility Status', 0, displayText: status),
      CalcValue('Monthly Basic + DA', salary),
    ],
    explanation:
        'Payment of Gratuity Act formula: (Last Drawn Basic + DA) × (15/26) × Completed Years (5+ yrs required).',
  );
}

final gratuityDefinition = CalculatorDefinition(
  id: 'gratuity',
  title: 'Gratuity Calculator',
  description: 'Calculate eligible gratuity under the Payment of Gratuity Act.',
  category: CalculatorCategory.taxSalary,
  icon: LucideIcons.briefcaseBusiness,
  fields: [
    amount('salary', 'Last Drawn Monthly Basic + DA', min: 0.01),
    count('years', 'Completed Years of Service', min: 0, max: 60),
  ],
  calculate: calculateGratuity,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);
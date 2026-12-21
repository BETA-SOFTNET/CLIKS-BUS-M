
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/calculators_definition.dart';
import '../../../models/calculators.dart';

CalcResult calculateEpf(Map<String, double> values) {
  final monthlySalary = values['basic']!;
  final employeePercentage = values['employeePct']!;
  final employerPercentage = values['employerPct']!;
  final annualInterest = values['rate']!;
  final years = values['years']!.toInt();

  final monthlyContribution =
      monthlySalary * (employeePercentage + employerPercentage) / 100;
  final monthlyInterestRate = annualInterest / 1200;

  var corpus = 0.0;
  var totalContributions = 0.0;

  for (var year = 0; year < years; year++) {
    for (var month = 0; month < 12; month++) {
      corpus = (corpus + monthlyContribution) * (1 + monthlyInterestRate);
      totalContributions += monthlyContribution;
    }
  }

  final interestEarned = corpus - totalContributions;

  return CalcResult(
    [
      CalcValue('Estimated EPF Corpus', corpus),
      CalcValue('Total Contributions', totalContributions),
      CalcValue('Interest Earned', interestEarned),
      CalcValue('Monthly Contribution', monthlyContribution),
    ],
    explanation:
        'Assumes constant basic salary and EPFO-notified annual interest rate.',
  );
}

final epfDefinition = CalculatorDefinition(
  id: 'epf',
  title: 'EPF Calculator',
  description:
      'Calculate estimated Employee Provident Fund retirement corpus.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.briefcaseBusiness,
  fields: [
    amount(
      'basic',
      'Monthly Basic + DA',
      min: 0.01,
    ),
    rate(
      'employeePct',
      'Employee Share (%)',
    ),
    rate(
      'employerPct',
      'Employer EPF Share (%)',
    ),
    rate(
      'rate',
      'EPF Interest Rate (%)',
    ),
    count(
      'years',
      'Years to Retirement',
      max: 50,
    ),
  ],
  calculate: calculateEpf,
  assumptions:
      'Illustrative EPF projection, not an official EPFO statement.',
);

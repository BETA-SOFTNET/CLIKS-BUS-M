import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

CalcResult calculateCreditUtilization(Map<String, double> v) {
return CalcResult([
    CalcValue('Credit Utilization',ratioPct(v['used']!,v['limit']!),type:CalcValueType.percent),
    CalcValue('Available Limit',v['limit']!-v['used']!),
    CalcValue('Used Credit',v['used']!),
  ],explanation:'Utilization can exceed 100% if the balance exceeds the assigned limit.');
}

final creditUtilizationDefinition = CalculatorDefinition(
  id: 'credit_utilization',
  title: 'Credit Card Utilization Calculator',
  description: 'Calculate your credit utilization and remaining available limit.',
  category: CalculatorCategory.loanDebt,
  icon: LucideIcons.creditCard,
  fields: [
    amount('limit', 'Total Credit Limit', min: 0.01),
    amount('used', 'Outstanding Card Balance'),
  ],
  calculate: calculateCreditUtilization,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);
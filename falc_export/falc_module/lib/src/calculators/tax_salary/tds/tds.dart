import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../../models/calculators.dart';

CalcResult calculateTds(Map<String, double> v) {
final deduction=v['payment']!*v['tdsRate']!/100;
  return CalcResult([
    CalcValue('TDS Amount',deduction),CalcValue('Net Payment',v['payment']!-deduction),
    CalcValue('Gross Payment',v['payment']!),
  ],explanation:'Enter the appropriate tax rate; section-specific thresholds, PAN rules, and certificates are not automatically checked.');
}

final tdsDefinition = CalculatorDefinition(
  id: 'tds',
  title: 'TDS Calculator',
  description: 'Estimate tax deduction at source and net payable amount.',
  category: CalculatorCategory.taxSalary,
  icon: LucideIcons.percent,
  fields: [
    amount('payment', 'Gross Payment', min: 0.01),
    rate('tdsRate', 'Applicable TDS (%)', initial: '10'),
  ],
  calculate: calculateTds,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);
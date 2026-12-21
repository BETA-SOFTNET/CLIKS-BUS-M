import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../../models/calculators.dart';

CalcResult calculateElectricityCost(Map<String, double> v) {
  final dailyUnits = v['watts']! * v['hours']! / 1000;
  final dailyCost = dailyUnits * v['unitRate']!;
  final monthlyCost = dailyCost * 30;
  final annualCost = dailyCost * 365;
  return CalcResult(
    [
      CalcValue('Monthly Electricity Cost', monthlyCost),
      CalcValue('Daily Units (kWh)', dailyUnits, type: CalcValueType.decimal),
      CalcValue('Daily Cost', dailyCost),
      CalcValue('Annual Cost', annualCost),
    ],
    explanation: '1 kWh = 1,000 Watt-hours across 30 days/month.',
  );
}

final electricityCostDefinition = CalculatorDefinition(
  id: 'electricity_cost',
  title: 'Electricity Cost Calculator',
  description: 'Calculate daily and monthly appliance electricity costs.',
  category: CalculatorCategory.dailyFinance,
  icon: LucideIcons.zap,
  fields: [
    numeric('watts', 'Appliance Power (Watts)', min: 0.01),
    numeric('hours', 'Usage Hours / Day', min: 0.01, max: 24),
    amount('unitRate', 'Electricity Tariff / kWh', min: 0.01),
  ],
  calculate: calculateElectricityCost,
  assumptions: '1 kWh = 1,000 Watt-hours across 30 days/month.',
);
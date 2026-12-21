import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../../models/calculators.dart';

CalcResult calculateFuelCost(Map<String, double> v) {
final daily=v['km']!/v['efficiency']!*v['price']!;
  return CalcResult([
    CalcValue('Monthly Fuel Cost',daily*v['days']!),CalcValue('Daily Fuel Cost',daily),
    CalcValue('Annual Fuel Cost',daily*v['days']!*12),
    CalcValue('Monthly Fuel Consumption',v['km']!/v['efficiency']!*v['days']!,type:CalcValueType.decimal),
  ],explanation:'Assumes stable fuel price, travel distance and vehicle efficiency.');
}

final fuelCostDefinition = CalculatorDefinition(
  id: 'fuel_cost',
  title: 'Fuel Cost Calculator',
  description: 'Calculate daily, monthly and annual commuting fuel expenses.',
  category: CalculatorCategory.dailyFinance,
  icon: LucideIcons.fuel,
  fields: [
    numeric('km', 'Daily Travel Distance (km)', min: 0.01),
    numeric('efficiency', 'Fuel Efficiency (km/litre)', min: 0.01),
    amount('price', 'Price per Litre', min: 0.01),
    count('days', 'Commuting Days per Month', min: 1, max: 31, initial: '22'),
  ],
  calculate: calculateFuelCost,
  assumptions: 'Estimated result; actual terms and rounding may differ.',
);
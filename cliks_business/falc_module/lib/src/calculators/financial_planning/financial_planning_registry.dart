
import '../core/calculators_definition.dart';

import 'home_affordability/home_affordability.dart';
import 'monthly_budget/monthly_budget.dart';
import 'net_worth/net_worth.dart';
import 'financial_simulator/financial_simulator.dart';
import 'retirement/retirement.dart';

final financialPlanningCalculators = <CalculatorDefinition>[
  homeAffordabilityDefinition,
  monthlyBudgetDefinition,
  netWorthDefinition,
  financialSimulatorDefinition,
  retirementDefinition,
];

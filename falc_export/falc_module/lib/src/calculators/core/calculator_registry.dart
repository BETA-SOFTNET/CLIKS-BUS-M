import 'calculators_definition.dart';
import '../loan_debt/loan_debt_registry.dart';
import '../savings_investment/savings_investment_registry.dart';
import '../tax_salary/tax_salary_registry.dart';
import '../financial_planning/financial_planning_registry.dart';
import '../daily_finance/daily_finance_registry.dart';

class CalculatorRegistry {
  static final List<CalculatorDefinition> all = List.unmodifiable([
    ...loanDebtCalculators,
    ...savingsInvestmentCalculators,
    ...taxSalaryCalculators,
   ...financialPlanningCalculators,
    ...dailyFinanceCalculators,
  ]);
  static final Map<String, CalculatorDefinition> _definitions = {
    for (final definition in all) definition.id: definition,
  };
  static CalculatorDefinition? byId(String id) => _definitions[id];
}
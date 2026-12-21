import '../core/calculators_definition.dart';

import 'discount/discount.dart';
import 'percentage/percentage.dart';
import 'fuel_cost/fuel_cost.dart';
import 'electricity_cost/electricity_cost.dart';
import 'currency_converter/currency_converter.dart';
import 'price_comparison/price_comparison.dart';
import 'gold_purchase/gold_purchase.dart';

final dailyFinanceCalculators = <CalculatorDefinition>[
  discountDefinition,
  percentageDefinition,
  fuelCostDefinition,
  electricityCostDefinition,
  currencyConverterDefinition,
  priceComparisonDefinition,
  goldPurchaseDefinition,
];
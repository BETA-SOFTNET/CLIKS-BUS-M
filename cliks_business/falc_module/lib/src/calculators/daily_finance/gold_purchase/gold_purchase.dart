import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../../models/calculators.dart';

CalcResult calculateGoldPurchase(Map<String, double> v) {
  final gold = v['grams']! * v['gramRate']!;
  final isFixed = (v['makingType'] ?? 0) >= 0.5;
  final makingInput = v['makingCharges'] ?? 0;
  final making = isFixed ? makingInput : (gold * makingInput / 100);
  final wastage = gold * (v['wastage'] ?? 0) / 100;
  final taxable = gold + making + wastage;
  final tax = taxable * (v['gst'] ?? 0) / 100;
  final finalPrice = taxable + tax;
  return CalcResult(
    [
      CalcValue('Gold Value', gold),
      CalcValue('Making Charges', making),
      CalcValue('Wastage Amount', wastage),
      CalcValue('Tax Amount', tax),
      CalcValue('Final Purchase Price', finalPrice),
    ],
    explanation:
        'Making charges are calculated using the selected fixed or percentage method. Wastage is a percentage of gold value; GST is applied to gold value plus making and wastage charges.',
  );
}

final goldPurchaseDefinition = CalculatorDefinition(
  id: 'gold_purchase',
  title: 'Gold Purchase Calculator',
  description:
      'Estimate gold value, making and wastage charges, GST and final price.',
  category: CalculatorCategory.dailyFinance,
  icon: LucideIcons.coins,
  fields: [
    numeric('grams', 'Gold Weight (grams)', min: 0.001, max: 100000),
    amount('gramRate', 'Gold Price per Gram', min: 0.01),
    select('makingType', 'Making Charges Type', const [
      CalcOption(0, 'Percentage of gold value'),
      CalcOption(1, 'Fixed amount'),
    ]),
    amount('makingCharges', 'Making Charges', initial: '0'),
    rate('wastage', 'Wastage (%)', initial: '0'),
    rate('gst', 'GST (%)', initial: '3'),
  ],
  calculate: calculateGoldPurchase,
  assumptions:
      'Making charges are calculated using the selected fixed or percentage method. Wastage is a percentage of gold value; GST is applied to gold value plus making and wastage charges.',
);
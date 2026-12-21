import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../../models/calculators.dart';

const _fromCurrencies = ['USD', 'EUR', 'GBP', 'AED', 'INR'];
const _toCurrencies = ['INR', 'USD', 'EUR', 'GBP', 'AED'];

String _currencySymbol(String code) {
  switch (code) {
    case 'INR':
      return '₹';
    case 'USD':
      return r'$';
    case 'EUR':
      return '€';
    case 'GBP':
      return '£';
    default:
      return '$code ';
  }
}

CalcResult calculateCurrencyConverter(Map<String, double> v) {
  final amount = v['amount']!;
  final rate = v['rate']!;
  final fromIdx = (v['fromCurrency'] ?? 0).round().clamp(0, _fromCurrencies.length - 1);
  final toIdx = (v['toCurrency'] ?? 0).round().clamp(0, _toCurrencies.length - 1);
  final fromCode = _fromCurrencies[fromIdx];
  final toCode = _toCurrencies[toIdx];
  final converted = amount * rate;
  final sym = _currencySymbol(toCode);
  return CalcResult(
    [
      CalcValue(
        'Converted ($toCode)',
        converted,
        displayText: '$sym${converted.toStringAsFixed(2)}',
      ),
      CalcValue(
        'Manual Exchange Rate (1 $fromCode)',
        rate,
        displayText: '${rate.toStringAsFixed(2)} $toCode',
      ),
    ],
    explanation:
        'Manual exchange rate entry mode (no live FX feed connected; rate is user-specified).',
  );
}

final currencyConverterDefinition = CalculatorDefinition(
  id: 'currency_converter',
  title: 'Currency Converter',
  description:
      'Convert amounts between currencies using a user-entered exchange rate.',
  category: CalculatorCategory.dailyFinance,
  icon: LucideIcons.arrowLeftRight,
  fields: [
    amount('amount', 'Amount', min: 0.01),
    select(
      'fromCurrency',
      'From Currency',
      const [
        CalcOption(0, 'USD'),
        CalcOption(1, 'EUR'),
        CalcOption(2, 'GBP'),
        CalcOption(3, 'AED'),
        CalcOption(4, 'INR'),
      ],
      initial: '0',
    ),
    select(
      'toCurrency',
      'To Currency',
      const [
        CalcOption(0, 'INR'),
        CalcOption(1, 'USD'),
        CalcOption(2, 'EUR'),
        CalcOption(3, 'GBP'),
        CalcOption(4, 'AED'),
      ],
      initial: '0',
    ),
    numeric('rate', 'Exchange Rate', min: 0.00000001, max: 1000000000),
  ],
  calculate: calculateCurrencyConverter,
  assumptions:
      'Manual exchange rate entry mode (no live FX feed connected; rate is user-specified).',
);
import 'package:flutter/material.dart';
import '../../models/calculators.dart';

enum CalcFieldType { decimal, integer, choice, text }
enum CalcValueType { currency, percent, decimal, integer, months }

class CalcOption {
  final double value;
  final String label;
  const CalcOption(this.value, this.label);
}

class CalcField {
  final String key;
  final String label;
  final CalcFieldType type;
  final double min;
  final double max;
  final String? initial;
  final bool optional;
  final List<CalcOption> options;
  final String? hint;

  const CalcField({
    required this.key,
    required this.label,
    this.type = CalcFieldType.decimal,
    this.min = 0,
    this.max = 1000000000000,
    this.initial,
    this.optional = false,
    this.options = const [],
    this.hint,
  });
}

// Compact field constructors to keep 46 calculator modules readable.
CalcField amount(String key, String label, {double min = 0, double max = 1000000000000,
    String? initial, bool optional = false}) => CalcField(
  key: key, label: label, min: min, max: max,
  initial: initial, optional: optional, hint: 'Enter amount',
);
CalcField rate(String key, String label, {double min = 0, double max = 100,
    String? initial, bool optional = false}) => CalcField(
  key: key, label: label, min: min, max: max,
  initial: initial, optional: optional, hint: 'Enter percentage',
);
CalcField count(String key, String label, {double min = 1, double max = 600,
    String? initial, bool optional = false}) => CalcField(
  key: key, label: label, type: CalcFieldType.integer,
  min: min, max: max, initial: initial, optional: optional, hint: 'Enter whole number',
);
CalcField numeric(String key, String label, {double min = 0, double max = 1000000000000,
    String? initial, bool optional = false}) => CalcField(
  key: key, label: label, min: min, max: max, initial: initial, optional: optional,
);
CalcField select(String key, String label, List<CalcOption> options, {String? initial}) => CalcField(
  key: key, label: label, type: CalcFieldType.choice,
  options: options, initial: initial ?? options.first.value.toString(),
);
CalcField textInput(String key, String label, {bool optional = true}) => CalcField(
  key: key, label: label, type: CalcFieldType.text,
  optional: optional, hint: 'Enter a value',
);

class CalcValue {
  final String label;
  final double value;
  final CalcValueType type;
  final String? displayText;
  const CalcValue(
    this.label,
    this.value, {
    this.type = CalcValueType.currency,
    this.displayText,
  });
}

class CalcResult {
  final List<CalcValue> values;
  final String explanation;
  final List<CalcValue> breakdown;

  const CalcResult(this.values, {
    this.explanation = '',
    this.breakdown = const [],
  });
}

typedef CalculationFunction = CalcResult Function(Map<String, double> inputs);

class CalculatorDefinition {
  final String id;
  final String title;
  final String description;
  final CalculatorCategory category;
  final IconData icon;
  final List<CalcField> fields;
  final CalculationFunction calculate;
  final String assumptions;

  const CalculatorDefinition({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.icon,
    required this.fields,
    required this.calculate,
    this.assumptions = 'Illustrative estimate. Actual terms may differ.',
  });

  CalculatorTopic get topic => CalculatorTopic(
    id: id, title: title, description: description,
    category: category, icon: icon,
  );
}

class CalculatorValidationException implements Exception {
  final String message;
  const CalculatorValidationException(this.message);

  @override
  String toString() => message;
}

String formatCalcValue(CalcValue item) {
  if (item.displayText != null) return item.displayText!;
  final value = item.value;
  if (!value.isFinite) return '—';
  switch (item.type) {
    case CalcValueType.currency:
      return '₹${_indianNumber(value, 2)}';
    case CalcValueType.percent:
      return '${value.toStringAsFixed(2)}%';
    case CalcValueType.integer:
      return value.toStringAsFixed(0);
    case CalcValueType.months:
      return '${value.toStringAsFixed(0)} months';
    case CalcValueType.decimal:
      return value.toStringAsFixed(2);
  }
}

String _indianNumber(double value, int fractionDigits) {
  final fixed = value.abs().toStringAsFixed(fractionDigits);
  final components = fixed.split('.');
  final digits = components[0];
  String grouped;
  if (digits.length <= 3) {
    grouped = digits;
  } else {
    final tail = digits.substring(digits.length - 3);
    final leading = digits.substring(0, digits.length - 3);
    final parts = <String>[];
    for (var index = leading.length; index > 0; index -= 2) {
      final begin = index >= 2 ? index - 2 : 0;
      parts.insert(0, leading.substring(begin, index));
    }
    grouped = '${parts.join(',')},$tail';
  }
  return '${value < 0 ? '-' : ''}$grouped.${components[1]}';
}
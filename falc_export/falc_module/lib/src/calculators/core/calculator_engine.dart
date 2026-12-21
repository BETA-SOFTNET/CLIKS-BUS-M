import 'calculators_definition.dart';

class CalcAttempt {
  final CalcResult? result;
  final Map<String, String> fieldErrors;
  final String? message;

  const CalcAttempt({this.result, this.fieldErrors = const {}, this.message});
  bool get valid => result != null && fieldErrors.isEmpty && message == null;
}

class CalculatorEngine {
  const CalculatorEngine();

  CalcAttempt evaluate(CalculatorDefinition definition, Map<String, String> raw) {
    final parsed = <String, double>{};
    final errors = <String, String>{};
    for (final field in definition.fields) {
      if (field.type == CalcFieldType.text) {
        continue;
      }
      final input = (raw[field.key] ?? field.initial ?? '').trim().replaceAll(',', '');
      if (input.isEmpty) {
        if (field.optional) {
          parsed[field.key] = 0;
        } else {
          errors[field.key] = 'This field is required.';
        }
        continue;
      }
      // Reject whitespace-only, nonfinite, values with currency symbols, etc.
      final number = double.tryParse(input);
      if (number == null || !number.isFinite) {
        errors[field.key] = 'Enter a valid number.';
        continue;
      }
      if (field.type == CalcFieldType.integer && number != number.truncateToDouble()) {
        errors[field.key] = 'Enter a whole number.';
      } else if (field.type == CalcFieldType.choice &&
          !field.options.any((option) => option.value == number)) {
        errors[field.key] = 'Choose a valid option.';
      } else if (number < field.min || number > field.max) {
        errors[field.key] = 'Enter a value from ${field.min} to ${field.max}.';
      } else {
        parsed[field.key] = number;
      }
    }
    if (errors.isNotEmpty) return CalcAttempt(fieldErrors: errors);
    try {
      final result = definition.calculate(Map.unmodifiable(parsed));
      if (result.values.isEmpty || result.values.any((item) =>
          !item.value.isFinite || item.value.abs() > 1e18) ||
          result.breakdown.any((item) => !item.value.isFinite)) {
        return const CalcAttempt(message: 'This calculation exceeds supported limits. Reduce the input values.');
      }
      return CalcAttempt(result: result);
    } on CalculatorValidationException catch (e) {
      return CalcAttempt(message: e.message);
    } on RangeError {
      return const CalcAttempt(message: 'A calculation value is outside the supported range.');
    } on FormatException {
      return const CalcAttempt(message: 'A calculation contains an invalid number format.');
    } catch (_) {
      // Never expose internal exceptions or stack traces to an end-user.
      return const CalcAttempt(message: 'Calculation failed. Check the values and try again.');
    }
  }
}
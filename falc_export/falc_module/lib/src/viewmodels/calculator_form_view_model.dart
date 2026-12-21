import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../calculators/core/calculators_definition.dart';
import '../calculators/core/calculator_engine.dart';
import '../calculators/core/calculator_registry.dart';

class CalculatorFormState {
  final Map<String, String> inputs;
  final Map<String, String> errors;
  final String? message;
  // Null means not calculated. The UI shows a separate zero preview.
  final CalcResult? result;

  const CalculatorFormState({
    this.inputs = const {},
    this.errors = const {},
    this.message,
    this.result,
  });
}

final calculatorEngineProvider = Provider<CalculatorEngine>(
  (ref) => const CalculatorEngine(),
);

// Riverpod 2.x family provider.
final calculatorFormProvider = NotifierProvider.autoDispose.family<
    CalculatorFormNotifier,
    CalculatorFormState,
    String>(CalculatorFormNotifier.new);

class CalculatorFormNotifier
    extends AutoDisposeFamilyNotifier<CalculatorFormState, String> {
  late String _calculatorId;

  CalculatorDefinition get _definition {
    final found = CalculatorRegistry.byId(_calculatorId);
    if (found == null) {
      throw StateError('Calculator ID $_calculatorId is not registered.');
    }
    return found;
  }

  Map<String, String> _initialInputs() => {
        for (final field in _definition.fields)
          field.key: field.initial ?? '',
      };

  @override
  CalculatorFormState build(String calculatorId) {
    _calculatorId = calculatorId;
    // Start with a real null result, not a fabricated zero calculation.
    return CalculatorFormState(inputs: _initialInputs());
  }

  CalculatorFormState _evaluate(Map<String, String> inputs) {
    final complete = _definition.fields.every(
      (field) => field.optional ||
          (inputs[field.key] ?? '').trim().isNotEmpty,
    );
    if (!complete) {
      return CalculatorFormState(inputs: inputs);
    }

    final attempt = ref.read(calculatorEngineProvider).evaluate(
          _definition,
          inputs,
        );

    return CalculatorFormState(
      inputs: inputs,
      errors: attempt.fieldErrors,
      message: attempt.message,
      result: attempt.valid ? attempt.result : null,
    );
  }

  void setInput(String key, String value) {
    if (!_definition.fields.any((field) => field.key == key)) return;
    state = _evaluate({...state.inputs, key: value});
  }

  bool calculate() {
    state = _evaluate(state.inputs);
    return state.result != null;
  }

  void reset() {
    // Restore initial fields, but keep result null so the UI shows zero cards.
    state = CalculatorFormState(inputs: _initialInputs());
  }
}

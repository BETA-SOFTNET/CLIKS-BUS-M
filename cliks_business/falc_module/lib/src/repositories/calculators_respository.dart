import '../models/calculators.dart';
import '../calculators/core/calculator_registry.dart';

class CalculatorRepository {
  const CalculatorRepository();

  List<CalculatorTopic> getCalculators() {
    return CalculatorRegistry.all
        .map((definition) => definition.topic)
        .toList(growable: false);
  }
}
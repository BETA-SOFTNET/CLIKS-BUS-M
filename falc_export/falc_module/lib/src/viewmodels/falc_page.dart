
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/calculators.dart';
import '../repositories/calculators_respository.dart';

final calculatorRepositoryProvider = Provider<CalculatorRepository>(
  (ref) => const CalculatorRepository(),
);

class FalcState {
  final CalculatorCategory? selectedCategory;
  final String searchQuery;

  const FalcState({
    this.selectedCategory,
    this.searchQuery = '',
  });

  FalcState copyWith({
    CalculatorCategory? selectedCategory,
    bool clearCategory = false,
    String? searchQuery,
  }) {
    return FalcState(
      selectedCategory: clearCategory
          ? null
          : selectedCategory ?? this.selectedCategory,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

class FalcViewModel extends Notifier<FalcState> {
  @override
  FalcState build() => const FalcState();

  void selectCategory(CalculatorCategory? category) {
    state = state.copyWith(
      selectedCategory: category,
      clearCategory: category == null,
    );
  }

  void search(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void clearSearch() {
    state = state.copyWith(searchQuery: '');
  }
}

final falcViewModelProvider =
    NotifierProvider<FalcViewModel, FalcState>(
  FalcViewModel.new,
);

final filteredCalculatorsProvider =
    Provider<List<CalculatorTopic>>((ref) {
  final state = ref.watch(falcViewModelProvider);
  final repository = ref.watch(calculatorRepositoryProvider);

  final query = state.searchQuery.trim().toLowerCase();

  return repository.getCalculators().where((calculator) {
    final matchesCategory = state.selectedCategory == null ||
        calculator.category == state.selectedCategory;

    final matchesSearch = query.isEmpty ||
        calculator.title.toLowerCase().contains(query) ||
        calculator.description.toLowerCase().contains(query) ||
        calculator.category.title.toLowerCase().contains(query);

    return matchesCategory && matchesSearch;
  }).toList();
});

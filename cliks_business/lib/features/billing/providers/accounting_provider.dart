import 'package:flutter_riverpod/flutter_riverpod.dart';
export '../accounting/providers/accounting_state_provider.dart';

class AccountingEntry {
  final String id;
  final String title;
  final String category;
  final String entryType; // 'Income / Sales', 'Expense', 'Journal Entry', 'Transfer', 'Asset Purchase'
  final double amount;
  final String paymentMode;
  final String date;
  final String notes;

  AccountingEntry({
    required this.id,
    required this.title,
    required this.category,
    required this.entryType,
    required this.amount,
    required this.paymentMode,
    required this.date,
    required this.notes,
  });
}

class AccountingEntriesNotifier extends StateNotifier<List<AccountingEntry>> {
  AccountingEntriesNotifier() : super(const []);

  void addEntry(AccountingEntry entry) {
    state = [entry, ...state];
  }
}

final accountingEntriesProvider =
    StateNotifierProvider<AccountingEntriesNotifier, List<AccountingEntry>>((ref) {
  return AccountingEntriesNotifier();
});

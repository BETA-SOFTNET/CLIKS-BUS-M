import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:clicks_business_frontend/features/billing/expenses/models/expenses_models.dart';
import 'package:clicks_business_frontend/features/billing/expenses/providers/expenses_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/expenses/repositories/expenses_repository.dart';
import 'package:clicks_business_frontend/features/billing/expenses/services/expenses_api_service.dart';
import 'package:clicks_business_frontend/features/billing/pages/expenses_page.dart';

class _FakeExpensesNotifier extends ExpensesStateNotifier {
  _FakeExpensesNotifier(ExpensesState initial)
      : super(
          repository: ExpensesRepository(
            apiService: ExpensesApiService(baseUrl: 'http://localhost'),
          ),
        ) {
    state = initial;
  }

  @override
  Future<void> loadTabIfNeeded(int tabIndex, {bool force = false}) async {}
}

List<ExpenseApiRecord> _buildSampleExpenses(int count) {
  return List.generate(count, (i) {
    final idx = i + 1;
    return ExpenseApiRecord(
      id: 'exp-$idx',
      voucherNo: 'VCH-${100 + idx}',
      date: '2026-12-21',
      category: 'Operations',
      title: 'Expense Item #$idx',
      description: 'Expense Item #$idx',
      payee: 'Vendor $idx',
      subtotal: 1000.0 + idx,
      gstRate: '18%',
      gstAmount: 180.0,
      itcClaim: 180.0,
      totalPaid: 1180.0 + idx,
      paymentMode: 'UPI',
      ref: 'REF-$idx',
    );
  });
}

void main() {
  for (final viewport in [
    ('Desktop', const Size(1280, 800)),
    ('Mobile', const Size(390, 844)),
  ]) {
    testWidgets(
      '${viewport.$1}: ExpensesPage paginates 10 items per page and navigates next/prev',
      (tester) async {
        tester.view.physicalSize = viewport.$2;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final sample = _buildSampleExpenses(15);
        final initialState = ExpensesState.fresh(
          accountKey: 'test@bnxmail.com',
          branchScope: 'All Showrooms',
          generation: 1,
        ).copyWith(
          expenses: ExpensesResourceState<List<ExpenseApiRecord>>(
            data: sample,
            status: ExpensesLoadStatus.loaded,
            lastFetchedAt: DateTime.now(),
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              expensesStateProvider.overrideWith(
                (_) => _FakeExpensesNotifier(initialState),
              ),
            ],
            child: const MaterialApp(home: ExpensesPage()),
          ),
        );

        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Page 1 shows 1-10 of 15
        expect(find.text('Showing 1 - 10 of 15 expenses'), findsOneWidget);
        expect(find.text('1 / 2'), findsOneWidget);
        expect(find.text('Expense Item #1'), findsOneWidget);
        expect(find.text('Expense Item #10'), findsOneWidget);
        expect(find.text('Expense Item #11'), findsNothing);

        // Tap Next page
        final nextBtn = find.byTooltip('Next page');
        final scrollView = find.byType(CustomScrollView).evaluate().isNotEmpty
            ? find.byType(CustomScrollView).first
            : find.byType(SingleChildScrollView).first;
        await tester.dragUntilVisible(
          nextBtn,
          scrollView,
          const Offset(0, -400),
        );
        await tester.drag(scrollView, const Offset(0, -160));
        await tester.pumpAndSettle();
        await tester.tap(nextBtn);
        await tester.pumpAndSettle();

        expect(find.text('Showing 11 - 15 of 15 expenses'), findsOneWidget);
        expect(find.text('2 / 2'), findsOneWidget);
        expect(find.text('Expense Item #11'), findsOneWidget);
        expect(find.text('Expense Item #15'), findsOneWidget);
        expect(find.text('Expense Item #1'), findsNothing);

        // Tap Previous page
        final prevBtn = find.byTooltip('Previous page');
        await tester.dragUntilVisible(
          prevBtn,
          scrollView,
          const Offset(0, -400),
        );
        await tester.drag(scrollView, const Offset(0, -160));
        await tester.pumpAndSettle();
        await tester.tap(prevBtn);
        await tester.pumpAndSettle();

        expect(find.text('Showing 1 - 10 of 15 expenses'), findsOneWidget);
        expect(find.text('1 / 2'), findsOneWidget);
      },
    );
  }
}

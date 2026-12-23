import 'package:clicks_business_frontend/features/billing/widgets/pos_product_pagination_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PosProductPaginationBar', () {
    test('paginate slices items and clamps out-of-range pages', () {
      final items = List.generate(25, (i) => i + 1);
      expect(PosProductPaginationBar.paginate<int>(const [], 0), isEmpty);
      expect(
        PosProductPaginationBar.paginate(items, 0),
        List.generate(12, (i) => i + 1),
      );
      expect(
        PosProductPaginationBar.paginate(items, 1),
        List.generate(12, (i) => i + 13),
      );
      expect(PosProductPaginationBar.paginate(items, 2), [25]);
      expect(PosProductPaginationBar.paginate(items, 99), [25]);
      expect(
        PosProductPaginationBar.paginate(items, -3),
        List.generate(12, (i) => i + 1),
      );
    });

    testWidgets('hides page controls when all products fit on one page', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PosProductPaginationBar(
              totalItems: 5,
              currentPage: 0,
              onPageChanged: (_) {},
            ),
          ),
        ),
      );

      expect(find.text('Showing 1–5 of 5 products'), findsOneWidget);
      expect(find.byTooltip('Previous page'), findsNothing);
      expect(find.byTooltip('Next page'), findsNothing);
    });

    testWidgets('renders controls and navigates across multiple pages', (
      tester,
    ) async {
      int currentPage = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return PosProductPaginationBar(
                  totalItems: 25,
                  currentPage: currentPage,
                  onPageChanged: (next) => setState(() => currentPage = next),
                );
              },
            ),
          ),
        ),
      );

      expect(find.text('Showing 1–12 of 25 products'), findsOneWidget);
      expect(find.text('1 / 3'), findsOneWidget);

      await tester.tap(find.byTooltip('Next page'));
      await tester.pump();
      expect(find.text('Showing 13–24 of 25 products'), findsOneWidget);
      expect(find.text('2 / 3'), findsOneWidget);

      await tester.tap(find.byTooltip('Next page'));
      await tester.pump();
      expect(find.text('Showing 25–25 of 25 products'), findsOneWidget);
      expect(find.text('3 / 3'), findsOneWidget);

      await tester.tap(find.byTooltip('Previous page'));
      await tester.pump();
      expect(find.text('Showing 13–24 of 25 products'), findsOneWidget);
      expect(find.text('2 / 3'), findsOneWidget);
    });
  });
}

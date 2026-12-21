import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:clicks_business_frontend/core/navigation/navigation_provider.dart';
import 'package:clicks_business_frontend/core/widgets/pagination_footer.dart';
import 'package:clicks_business_frontend/features/navigation/widgets/top_nav_bar.dart';

void main() {
  testWidgets(
    'PaginationFooter paginates 15 items at 10 per page without overflow on 390x844 mobile',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final items = List.generate(15, (i) => 'Item ${i + 1}');
      int currentPage = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                final paged = paginateItems(items, currentPage);
                return Column(
                  children: [
                    ...paged.map((e) => Text(e)),
                    PaginationFooter(
                      totalItems: items.length,
                      currentPage: currentPage,
                      itemLabel: 'invoices',
                      onPageChanged: (p) => setState(() => currentPage = p),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Showing 1 - 10 of 15 invoices'), findsOneWidget);
      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('Item 10'), findsOneWidget);
      expect(find.text('Item 11'), findsNothing);

      await tester.tap(find.byTooltip('Next page'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Showing 11 - 15 of 15 invoices'), findsOneWidget);
      expect(find.text('2 / 2'), findsOneWidget);
      expect(find.text('Item 11'), findsOneWidget);
      expect(find.text('Item 15'), findsOneWidget);
      expect(find.text('Item 1'), findsNothing);
    },
  );

  testWidgets(
    'TopNavBar on AppRoute.expenses does not show top-right Record button',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(navigationProvider.notifier).setRoute(AppRoute.expenses);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              appBar: PreferredSize(
                preferredSize: Size.fromHeight(64),
                child: TopNavBar(),
              ),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
      expect(find.text('Record'), findsNothing);
      expect(find.text('Add Subs'), findsNothing);
    },
  );
}

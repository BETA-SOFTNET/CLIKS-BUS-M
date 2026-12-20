import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:clicks_business_frontend/core/navigation/navigation_provider.dart';
import 'package:clicks_business_frontend/features/social/pages/beta_club_page.dart';

void main() {
  test('setRoute(AppRoute.tradingDocs) keeps AppModule.social', () {
    final notifier = NavigationNotifier();
    notifier.setModuleAndRoute(AppModule.social, AppRoute.betaClub);
    notifier.setRoute(AppRoute.tradingDocs);

    expect(notifier.state.currentRoute, AppRoute.tradingDocs);
    expect(notifier.state.currentModule, AppModule.social);
  });

  testWidgets('BetaClubPage renders Partner Launch Desk (PLD) cleanly on desktop and mobile', (
    tester,
  ) async {
    Future<void> pumpAtSize(Size size) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: BetaClubPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Partner Launch Desk (PLD)'), findsOneWidget);
      expect(find.text('Coming Soon'), findsOneWidget);
      expect(
        find.text('Stay tuned! Something exciting is on the way.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    }

    await pumpAtSize(const Size(1360, 860));
    await pumpAtSize(const Size(360, 800));
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:clicks_business_frontend/features/billing/pages/marketing_page.dart';

Widget _wrapPage(Size size) {
  return MediaQuery(
    data: MediaQueryData(size: size),
    child: const MaterialApp(
      home: MarketingPage(),
    ),
  );
}

void main() {
  testWidgets(
      'MarketingPage renders cleanly with zero overflow across desktop, tablet, and mobile',
      (tester) async {
    final errors = <FlutterErrorDetails>[];
    final prevOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      errors.add(details);
      prevOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = prevOnError);

    for (final size in const [
      Size(1360, 860),
      Size(800, 800),
      Size(360, 800),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(_wrapPage(size));
      await tester.pumpAndSettle();

      expect(find.text('Email Campaigns & Engagement'), findsOneWidget);
      expect(find.text('Trigger Automations'), findsOneWidget);
      expect(find.text('Birthday Wish'), findsOneWidget);
      expect(errors, isEmpty, reason: 'Unexpected layout errors at $size');
    }
  });

  testWidgets(
      'MarketingPage tabs, trigger execution, custom template, and campaign compose work end-to-end',
      (tester) async {
    tester.view.physicalSize = const Size(1360, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(_wrapPage(const Size(1360, 860)));
    await tester.pumpAndSettle();

    // 1. Run Trigger -> Confirm -> Sent increments from 45 to 50
    expect(find.text('Sent: 45'), findsOneWidget);
    await tester.tap(find.text('Run Trigger').first);
    await tester.pumpAndSettle();
    expect(find.text('Please Confirm'), findsOneWidget);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Sent: 50'), findsOneWidget);

    // 2. Configure New Trigger -> adds new automation & updates Active Automations KPI (3 -> 4)
    expect(find.text('3'), findsOneWidget);
    await tester.tap(find.text('Configure New Trigger'));
    await tester.pumpAndSettle();
    expect(find.text('Configure New Trigger Automation'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField).first,
      'VIP Welcome Bonus',
    );
    await tester.enterText(
      find.byType(TextFormField).last,
      'Welcome {name} to {company}!',
    );
    await tester.tap(find.text('Save & Activate Trigger'));
    await tester.pumpAndSettle();
    expect(find.text('VIP Welcome Bonus'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);

    // 3. Switch to Message Templates tab & create Custom Template
    await tester.tap(find.text('Message Templates'));
    await tester.pumpAndSettle();
    expect(find.text('Festival Discount Newsletter'), findsOneWidget);
    expect(find.text('All (5)'), findsOneWidget);

    await tester.tap(find.text('Create Custom Template'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Flash Sale');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      '24-Hour Flash Sale!',
    );
    await tester.enterText(
      find.byType(TextFormField).at(2),
      'Hi {name}, grab 30% OFF today!',
    );
    await tester.tap(find.text('Save Custom Template'));
    await tester.pumpAndSettle();
    expect(find.text('All (6)'), findsOneWidget);
    expect(find.text('Custom (1)'), findsOneWidget);
    expect(find.text('Flash Sale'), findsOneWidget);

    // 4. Use This Template -> opens Compose Email Campaign dialog prefilled -> Save Draft
    await tester.tap(find.text('Use This Template').first);
    await tester.pumpAndSettle();
    expect(find.text('Compose Email Campaign'), findsOneWidget);
    expect(find.text('SELECTED RECIPIENT EMAILS'), findsOneWidget);
    await tester.tap(find.text('Save Campaign as Draft'));
    await tester.pumpAndSettle();

    // Switches to All Campaigns and shows the newly saved campaign
    expect(find.text('Filter Status:'), findsOneWidget);
    expect(find.text('Flash Sale'), findsOneWidget);

    // 5. Open Campaign Details modal & close it
    await tester.tap(find.text('Details').first);
    await tester.pumpAndSettle();
    expect(find.text('REAL-TIME CAMPAIGN ANALYTICS'), findsOneWidget);
    expect(find.text('CONTENT & COPYWRITING'), findsOneWidget);
    expect(find.text('CAMPAIGN OWNERSHIP'), findsOneWidget);
    await tester.tap(find.text('Close Details Panel'));
    await tester.pumpAndSettle();

    // 6. Switch to Advanced ROI Reports tab
    await tester.tap(find.text('Advanced ROI Reports'));
    await tester.pumpAndSettle();
    expect(find.text('Email Category Campaign ROI Analysis'), findsOneWidget);
    expect(find.text('Bulk Marketing Emails'), findsOneWidget);
    expect(find.text('Transactional Emails'), findsOneWidget);
    expect(find.text('Trigger & Auto-Flows'), findsOneWidget);
  });
}

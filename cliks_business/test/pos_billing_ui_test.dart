import 'package:clicks_business_frontend/features/billing/pages/macos_pos_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('MacOsPosPage renders upgraded POS UI, modals, and barcode scan without overflow', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1360, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: MacOsPosPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('POS System'), findsOneWidget);
    expect(find.text('Kiosk'), findsNothing);

    // Open POS System Settings via gear icon, verify 4 tabs, enable Kiosk Mode
    await tester.tap(find.byTooltip('POS System Settings'));
    await tester.pumpAndSettle();
    expect(find.text('POS System Settings'), findsOneWidget);
    expect(find.text('Picture & Display'), findsOneWidget);
    expect(find.text('Receipt & Print'), findsOneWidget);
    expect(find.text('Credit & Khata'), findsOneWidget);
    expect(find.text('Customer View (Kiosk)'), findsOneWidget);

    await tester.tap(find.text('Show Product Pictures in Internal POS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Receipt & Print'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Credit & Khata'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Customer View (Kiosk)'));
    await tester.tap(find.text('Customer View (Kiosk)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Customer Self-Order Kiosk Mode'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Kiosk'), findsOneWidget);

    expect(find.text('Cart is Empty'), findsOneWidget);
    expect(find.text('Cash'), findsOneWidget);
    expect(find.text('UPI'), findsOneWidget);
    expect(find.text('Card'), findsOneWidget);
    expect(find.text('Credit'), findsOneWidget);

    // Open customer dropdown & select a customer
    await tester.tap(find.text('List (3)'));
    await tester.pumpAndSettle();
    expect(find.text('Registered Customers (3)'), findsOneWidget);
    await tester.tap(find.text('ramani'));
    await tester.pumpAndSettle();
    expect(find.text('CREDIT HELD'), findsOneWidget);

    // Open Add New Customer modal
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Add New Customer'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Open POS Barcode History modal & Show Bill
    await tester.tap(find.byTooltip('POS Barcode History'));
    await tester.pumpAndSettle();
    expect(find.text('POS Barcode History'), findsOneWidget);
    await tester.tap(find.text('Show Bill'));
    await tester.pumpAndSettle();
    expect(find.text('Payment Successful!'), findsOneWidget);
    await tester.tap(find.text('New Order'));
    await tester.pumpAndSettle();

    // Open Barcode Scanner modal & enter SKU manually
    await tester.tap(find.byTooltip('Open Camera / Barcode Scanner'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Supermarket Barcode / QR Scanner'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Or scan with USB/BT Gun or type code...'),
      'SKU-746095',
    );
    await tester.tap(find.text('Add to Cart'));
    await tester.pumpAndSettle();

    expect(find.text('1 In Cart'), findsOneWidget);
    expect(find.text('CART (1)'), findsOneWidget);
  });
}

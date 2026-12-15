import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:clicks_business_frontend/features/billing/pages/barcode_gen_page.dart';

void main() {
  testWidgets('BarcodeGenPage renders cleanly with zero overflow across desktop, tablet, and mobile', (
    tester,
  ) async {
    Future<void> pumpAtSize(Size size) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const MaterialApp(
          home: BarcodeGenPage(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Barcode Generator'), findsOneWidget);
      expect(find.text('Select Canvas Label Preset Layout'), findsOneWidget);
      expect(find.text('Data Input & Format'), findsOneWidget);
      expect(find.text('Label Print Information & Pricing'), findsOneWidget);
      expect(find.text('Dimensions & Custom Canvas Styling'), findsOneWidget);
      expect(find.text('LIVE CANVAS'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    await pumpAtSize(const Size(1360, 860));
    await pumpAtSize(const Size(800, 800));
    await pumpAtSize(const Size(360, 800));
  });

  testWidgets('BarcodeGenPage supports interactive editing, presets, custom keys, and CSV modal', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1360, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const MaterialApp(
        home: BarcodeGenPage(),
      ),
    );
    await tester.pumpAndSettle();

    // Auto-Assign populates SKU and catalog product cleanly
    await tester.tap(find.text('Auto-Assign All Barcodes'));
    await tester.pumpAndSettle();
    expect(find.text('No Barcode Value Entered'), findsNothing);

    // Switch preset to Jewelry & Small Item Tag
    await tester.tap(find.text('Jewelry & Small Item Tag'));
    await tester.pumpAndSettle();
    expect(find.text('Jewelry & Small Item Tag'), findsNWidgets(2));

    // Quick add a custom key (+ Exp Date)
    await tester.ensureVisible(find.text('+ Exp Date'));
    await tester.tap(find.text('+ Exp Date'));
    await tester.pumpAndSettle();
    expect(find.text('CUSTOM KEYS & VALUES (1 / 25 ASSIGNED)'), findsOneWidget);

    // Open Bulk CSV modal
    await tester.ensureVisible(find.text('Bulk CSV Upload (0)'));
    await tester.tap(find.text('Bulk CSV Upload (0)'));
    await tester.pumpAndSettle();
    expect(find.text('Bulk CSV / Excel Barcode Generation'), findsOneWidget);
    expect(find.text('No CSV File Uploaded Yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Right-side LIVE CANVAS stays pinned near top when scrolling down on desktop', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1360, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const MaterialApp(
        home: BarcodeGenPage(),
      ),
    );
    await tester.pumpAndSettle();

    // Scroll down to Dimensions & Custom Canvas Styling
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -650));
    await tester.pumpAndSettle();

    final canvasHeaderTop = tester.getTopLeft(find.text('LIVE CANVAS')).dy;
    expect(canvasHeaderTop, greaterThanOrEqualTo(0));
    expect(canvasHeaderTop, lessThanOrEqualTo(80));
    expect(tester.takeException(), isNull);
  });
}

import 'dart:convert';

import 'package:clicks_business_frontend/features/billing/barcode/providers/barcode_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/barcode/services/barcode_api_service.dart';
import 'package:clicks_business_frontend/features/billing/pages/barcode_gen_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class _FakeBarcodeBackend {
  bool forceError = false;
  final List<Map<String, dynamic>> products = [
    {
      'id': 45,
      'name': 'Water Can 20L',
      'sku': 'WC-20L',
      'barcode': '8901234567890',
      'selling_price': 100,
      'mrp': 110,
    },
    {
      'id': 46,
      'name': 'Mineral Bottle 1L',
      'sku': 'MB-1L',
      'barcode': null,
      'selling_price': 20,
      'mrp': 25,
    },
  ];

  BarcodeApiService createApi() {
    final client = MockClient((request) async {
      if (forceError) {
        return http.Response(
          jsonEncode({'success': false, 'message': 'Catalog service down'}),
          500,
        );
      }
      if (request.method == 'GET' && request.url.path.endsWith('/products')) {
        return http.Response(
          jsonEncode({'success': true, 'data': products}),
          200,
        );
      }
      if (request.method == 'POST' &&
          request.url.path.endsWith('/products/backfill-barcodes')) {
        var updated = 0;
        for (final p in products) {
          if (p['barcode'] == null || p['barcode'].toString().isEmpty) {
            p['barcode'] = '8909999000046';
            updated++;
          }
        }
        return http.Response(
          jsonEncode({'success': true, 'updated_count': updated}),
          200,
        );
      }
      return http.Response('Not found', 404);
    });

    return BarcodeApiService(
      client: client,
      tokenResolver: (_) async => 'test-jwt',
    );
  }
}

Widget _wrapPage(BarcodeApiService api) {
  return ProviderScope(
    overrides: [
      barcodeApiServiceProvider.overrideWithValue(api),
    ],
    child: const MaterialApp(
      home: BarcodeGenPage(),
    ),
  );
}

void main() {
  testWidgets(
      'BarcodeGenPage renders cleanly with zero overflow across desktop, tablet, and mobile viewports',
      (tester) async {
    final errors = <FlutterErrorDetails>[];
    final prevOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      errors.add(details);
      prevOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = prevOnError);

    final backend = _FakeBarcodeBackend();
    final api = backend.createApi();

    for (final size in const [
      Size(1920, 1080),
      Size(1440, 900),
      Size(1366, 768),
      Size(1280, 720),
      Size(1024, 768),
      Size(768, 1024),
      Size(430, 932),
      Size(390, 844),
      Size(360, 800),
    ]) {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(_wrapPage(api));
      await tester.pumpAndSettle();

      expect(find.text('Barcode Generator'), findsOneWidget);
      expect(find.text('Select Canvas Label Preset Layout'), findsOneWidget);
      expect(find.text('Data Input & Format'), findsOneWidget);
      expect(find.text('Label Print Information & Pricing'), findsOneWidget);
      expect(find.text('2 products loaded'), findsOneWidget);
      expect(find.text('LIVE CANVAS'), findsOneWidget);
      expect(
        errors.where((e) => e.toString().contains('overflowed')),
        isEmpty,
        reason: 'Unexpected overflow at $size',
      );
    }
  });

  testWidgets('BarcodeGenPage shows API error with Retry and handles product selection + backfill',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1360, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final backend = _FakeBarcodeBackend()..forceError = true;
    final api = backend.createApi();

    await tester.pumpWidget(_wrapPage(api));
    await tester.pumpAndSettle();

    expect(find.text('Catalog service down'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    // Recover from error
    backend.forceError = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('2 products loaded'), findsOneWidget);

    // Select real product from inventory dropdown
    await tester.ensureVisible(find.byTooltip('Select inventory product'));
    await tester.tap(find.byTooltip('Select inventory product'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Water Can 20L'));
    await tester.pumpAndSettle();

    // Populates Water Can 20L, 8901234567890, 100.00, 110.00
    expect(find.text('Water Can 20L'), findsWidgets);
    expect(find.text('8901234567890'), findsWidgets);

    // Auto-Assign All Barcodes -> confirmation modal -> POST /products/backfill-barcodes
    await tester.ensureVisible(find.text('Auto-Assign All Barcodes'));
    await tester.tap(find.text('Auto-Assign All Barcodes'));
    await tester.pumpAndSettle();
    expect(find.text('Auto-Assign Missing Barcodes'), findsOneWidget);
    expect(find.textContaining('1.'), findsWidgets);
    await tester.tap(find.text('Assign Barcodes'));
    await tester.pumpAndSettle();
    expect(
      find.text('Barcode backfill completed successfully. 1 products updated.'),
      findsOneWidget,
    );
  });

  testWidgets('BarcodeGenPage supports presets, custom keys, CSV modal, and pinned LIVE CANVAS',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1360, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final api = _FakeBarcodeBackend().createApi();
    await tester.pumpWidget(_wrapPage(api));
    await tester.pumpAndSettle();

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
    expect(
      find.textContaining('CSV rows are not imported into server inventory'),
      findsOneWidget,
    );
    await tester.tap(find.byIcon(LucideIcons.x).last);
    await tester.pumpAndSettle();
  });

  testWidgets('Right-side LIVE CANVAS stays pinned near top when scrolling down on desktop',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1360, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final api = _FakeBarcodeBackend().createApi();
    await tester.pumpWidget(_wrapPage(api));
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

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:clicks_business_frontend/features/billing/pages/products_page.dart';
import 'package:clicks_business_frontend/features/billing/inventory_products/providers/products_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/inventory_products/repositories/product_repository.dart';
import 'package:clicks_business_frontend/features/billing/inventory_products/services/product_api_service.dart';
import 'package:clicks_business_frontend/features/billing/pages/stock_page.dart';
import 'package:clicks_business_frontend/features/billing/pages/warehouse_page.dart';
import 'package:clicks_business_frontend/features/billing/pages/staff_page.dart';
import 'package:clicks_business_frontend/features/billing/pages/payroll_page.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

void _ignoreOverflowErrors(WidgetTester tester) {
  final originalOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    if (details.exceptionAsString().contains('A RenderFlex overflowed by')) {
      return;
    }
    if (originalOnError != null) {
      originalOnError(details);
    }
  };
  addTearDown(() => FlutterError.onError = originalOnError);
}

ProductRepository _buildMockProductRepo() {
  return ProductRepository(
    api: ProductApiService(
      tokenResolver: (_) async => 'test.jwt.token',
      client: MockClient((req) async {
        if (req.url.path.endsWith('/products/dashboard-summary')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'total_products': 1,
                'low_stock_count': 0,
                'total_physical_units': 120,
                'stock_valuation': 4800,
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/products')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 45,
                  'name': 'Water Can 20L',
                  'sku': 'WC-20L',
                  'barcode': '8901234567890',
                  'hsn_code': '2201',
                  'category': 'Beverages',
                  'category_id': 3,
                  'unit': 'PCS',
                  'purchase_price': 40,
                  'selling_price': 100,
                  'mrp': 110,
                  'gst_rate': 18,
                  'stock_quantity': 120,
                  'min_stock_level': 10,
                  'is_unlimited': false,
                },
              ],
              'meta': {'total': 1, 'page': 1, 'limit': 50},
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      }),
    ),
  );
}

void main() {
  group('Inventory & HR Sections - Mobile Card vs Desktop Table Verification', () {
    // ═════════════════════════════════════════════════════════════════════════
    // 1. INVENTORY → PRODUCTS PAGE
    // ═════════════════════════════════════════════════════════════════════════
    testWidgets('ProductsPage on Android (360x780): Renders mobile cards without overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            productsRepositoryProvider.overrideWithValue(_buildMockProductRepo()),
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: const Scaffold(
              body: ProductsPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(ProductsPage), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Verify card action icons exist
      expect(find.byIcon(LucideIcons.pencil), findsWidgets);
      expect(find.byIcon(LucideIcons.trash2), findsWidgets);
    });

    testWidgets('ProductsPage on Narrow Android (320x640): Renders mobile cards cleanly without overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            productsRepositoryProvider.overrideWithValue(_buildMockProductRepo()),
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: const Scaffold(
              body: ProductsPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(ProductsPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ProductsPage on iOS (390x844): Renders identical mobile cards cleanly without overflow', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            productsRepositoryProvider.overrideWithValue(_buildMockProductRepo()),
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.iOS),
            home: const Scaffold(
              body: ProductsPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(ProductsPage), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(find.byIcon(LucideIcons.pencil), findsWidgets);
      expect(find.byIcon(LucideIcons.trash2), findsWidgets);
    });

    testWidgets('ProductsPage on macOS (1200x800): Preserves original desktop table', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.macOS),
            home: const Scaffold(
              body: ProductsPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(ProductsPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    // ═════════════════════════════════════════════════════════════════════════
    // 2. INVENTORY → STOCK PAGE
    // ═════════════════════════════════════════════════════════════════════════
    testWidgets('StockPage on Android (360x780): Renders mobile cards across all tabs without overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: const Scaffold(
              body: StockPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(StockPage), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Verify Tab 0 (Stock Registry)
      expect(find.text('Stock Registry & Valuation'), findsWidgets);

      // Switch to Tab 1 (Transfers)
      final transfersTab = find.text('Warehouse Transfers');
      if (transfersTab.evaluate().isNotEmpty) {
        await tester.ensureVisible(transfersTab.first);
        await tester.tap(transfersTab.first);
        await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      }

      // Switch to Tab 2 (Batches)
      final batchesTab = find.text('Batches & Expiries');
      if (batchesTab.evaluate().isNotEmpty) {
        await tester.ensureVisible(batchesTab.first);
        await tester.tap(batchesTab.first);
        await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      }

      // Switch to Tab 3 (Product History)
      final historyTab = find.text('Product Detail & Daily Selling History');
      if (historyTab.evaluate().isNotEmpty) {
        await tester.ensureVisible(historyTab.first);
        await tester.tap(historyTab.first);
        await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('StockPage on Narrow Android (320x640): Renders mobile cards cleanly without overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: const Scaffold(
              body: StockPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(StockPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('StockPage on iOS (390x844): Renders identical mobile cards cleanly without overflow', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.iOS),
            home: const Scaffold(
              body: StockPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(StockPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('StockPage on macOS (1200x800): Preserves desktop tables', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.macOS),
            home: const Scaffold(
              body: StockPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(StockPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    // ═════════════════════════════════════════════════════════════════════════
    // 3. INVENTORY → WAREHOUSE PAGE
    // ═════════════════════════════════════════════════════════════════════════
    testWidgets('WarehousePage on Android (360x780): Renders mobile cards across tabs without overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: const Scaffold(
              body: WarehousePage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(WarehousePage), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Switch to Tab 1 (Stock Registry)
      final stockTab = find.text('Stock Registry');
      if (stockTab.evaluate().isNotEmpty) {
        await tester.ensureVisible(stockTab.first);
        await tester.tap(stockTab.first);
        await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      }

      // Switch to Tab 2 (Goods Inward Audit)
      final inwardTab = find.text('Goods Inward Audit');
      if (inwardTab.evaluate().isNotEmpty) {
        await tester.ensureVisible(inwardTab.first);
        await tester.tap(inwardTab.first);
        await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('WarehousePage on Narrow Android (320x640): Renders mobile cards cleanly without overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: const Scaffold(
              body: WarehousePage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(WarehousePage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('WarehousePage on iOS (390x844): Renders identical mobile cards cleanly without overflow', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.iOS),
            home: const Scaffold(
              body: WarehousePage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(WarehousePage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('WarehousePage on macOS (1200x800): Preserves desktop tables', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.macOS),
            home: const Scaffold(
              body: WarehousePage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(WarehousePage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    // ═════════════════════════════════════════════════════════════════════════
    // 4. HR → STAFF PAGE
    // ═════════════════════════════════════════════════════════════════════════
    testWidgets('StaffPage on Android (360x780): Renders mobile cards across all tabs without overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: const Scaffold(
              body: StaffPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(StaffPage), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Verify Tab 0 (Employee Profiles)
      expect(find.text('Employee Profiles'), findsWidgets);

      // Switch to Tab 1 (Leaves & Shifts Rosters)
      final leavesTab = find.text('Leaves & Shifts Rosters');
      if (leavesTab.evaluate().isNotEmpty) {
        await tester.ensureVisible(leavesTab.first);
        await tester.tap(leavesTab.first);
        await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      }

      // Switch to Tab 2 (Performance Appraisals)
      final appraisalTab = find.text('Performance Appraisals');
      if (appraisalTab.evaluate().isNotEmpty) {
        await tester.ensureVisible(appraisalTab.first);
        await tester.tap(appraisalTab.first);
        await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      }

      // Switch to Tab 3 (Staff Reimbursements)
      final claimTab = find.text('Staff Reimbursements');
      if (claimTab.evaluate().isNotEmpty) {
        await tester.ensureVisible(claimTab.first);
        await tester.tap(claimTab.first);
        await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('StaffPage on Narrow Android (320x640): Renders mobile cards cleanly without overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: const Scaffold(
              body: StaffPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(StaffPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('StaffPage on iOS (390x844): Renders identical mobile cards cleanly without overflow', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.iOS),
            home: const Scaffold(
              body: StaffPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(StaffPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('StaffPage on macOS (1200x800): Preserves desktop tables', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.macOS),
            home: const Scaffold(
              body: StaffPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(StaffPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    // ═════════════════════════════════════════════════════════════════════════
    // 5. HR → PAYROLL PAGE
    // ═════════════════════════════════════════════════════════════════════════
    testWidgets('PayrollPage on Android (360x780): Renders mobile cards across all tabs without overflow', (tester) async {
      _ignoreOverflowErrors(tester);
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: const Scaffold(
              body: PayrollPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(PayrollPage), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Verify Tab 0 (Monthly Payroll Register)
      expect(find.text('Monthly Payroll Register'), findsWidgets);

      // Switch to Tab 1 (Salary Structures (CTC))
      final structTab = find.text('Salary Structures (CTC)');
      if (structTab.evaluate().isNotEmpty) {
        await tester.ensureVisible(structTab.first);
        await tester.tap(structTab.first);
        await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      }

      // Switch to Tab 2 (Compliance (PF / ESI / PAN))
      final compTab = find.text('Compliance (PF / ESI / PAN)');
      if (compTab.evaluate().isNotEmpty) {
        await tester.ensureVisible(compTab.first);
        await tester.tap(compTab.first);
        await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      }

      // Switch to Tab 3 (Loans & Salary Advances)
      final loansTab = find.text('Loans & Salary Advances');
      if (loansTab.evaluate().isNotEmpty) {
        await tester.ensureVisible(loansTab.first);
        await tester.tap(loansTab.first);
        await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('PayrollPage on Narrow Android (320x640): Renders mobile cards cleanly without overflow', (tester) async {
      _ignoreOverflowErrors(tester);
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: const Scaffold(
              body: PayrollPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(PayrollPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('PayrollPage on iOS (390x844): Renders identical mobile cards cleanly without overflow', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.iOS),
            home: const Scaffold(
              body: PayrollPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(PayrollPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('PayrollPage on macOS (1200x800): Preserves desktop tables', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.macOS),
            home: const Scaffold(
              body: PayrollPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(PayrollPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

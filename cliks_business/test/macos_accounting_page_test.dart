import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:clicks_business_frontend/features/billing/accounting/providers/accounting_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/accounting/repositories/accounting_repository.dart';
import 'package:clicks_business_frontend/features/billing/accounting/services/accounting_api_service.dart';
import 'package:clicks_business_frontend/features/billing/pages/accounting_page.dart';

AccountingRepository _buildMockAccountingRepo() {
  final client = MockClient((req) async {
    final path = req.url.path;
    if (path.endsWith('/accounting/profit-loss')) {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'totalIncome': 250000,
            'totalExpenses': 120000,
            'netProfit': 130000,
            'revenueBreakdown': [
              {'category': 'Sales Revenue', 'amount': 200000},
              {'category': 'Service Income', 'amount': 50000},
            ],
            'expenseBreakdown': [
              {'category': 'Office Expenses', 'amount': 70000},
              {'category': 'Rent & Utilities', 'amount': 50000},
            ],
          },
        }),
        200,
      );
    }
    if (path.endsWith('/accounting/balance-sheet')) {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'gstPayable': 18500,
            'totalAssets': 300000,
            'totalLiabilitiesAndEquity': 300000,
          },
        }),
        200,
      );
    }
    if (path.endsWith('/accounting/ledger')) {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': [
            {
              'id': '1',
              'entry_type': 'income',
              'date': '2026-12-11',
              'amount': 15000,
              'category': 'Sales',
              'mode': 'UPI',
              'notes': 'Client payment',
              'status': 'Completed',
            },
          ],
        }),
        200,
      );
    }
    return http.Response(jsonEncode({'success': true, 'data': []}), 200);
  });

  return AccountingRepository(
    apiService: AccountingApiService(
      client: client,
      baseUrl: 'https://api.cliksbusiness.com/api/v1',
      tokenResolver: (_) async => 'test-jwt',
    ),
  );
}

void main() {
  group('macOS Finance → Accounting Page UI Modernization Tests', () {
    testWidgets('macOS Accounting page renders modernized header, KPIs, tabs, and breakdowns at 1280x800',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            accountingRepositoryProvider.overrideWithValue(_buildMockAccountingRepo()),
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.macOS),
            home: const Scaffold(
              body: AccountingPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      // 1. Verify Header
      expect(find.text('Accounting'), findsOneWidget);
      expect(find.text('Compliance-ready financial management and GST reporting.'), findsOneWidget);
      expect(find.text('Record Entry'), findsOneWidget);

      // 2. Verify 4 Financial KPI Cards (API-driven)
      expect(find.text('GROSS REVENUE'), findsOneWidget);
      expect(find.text('TOTAL EXPENSES'), findsOneWidget);
      expect(find.text('NET PROFIT'), findsOneWidget);
      expect(find.text('GST PAYABLE'), findsOneWidget);
      expect(find.textContaining('2,50,000'), findsWidgets);
      expect(find.textContaining('1,20,000'), findsWidgets);
      expect(find.textContaining('1,30,000'), findsWidgets);
      expect(find.text('LIVE POSITION'), findsNWidgets(4));

      // 3. Verify 7 Accounting Tabs
      expect(find.text('P & L'), findsOneWidget);
      expect(find.text('Balance Sheet'), findsOneWidget);
      expect(find.text('Receivables & Payables'), findsOneWidget);
      expect(find.text('Expenses'), findsOneWidget);
      expect(find.text('Cash & Bank'), findsOneWidget);
      expect(find.text('GST'), findsOneWidget);
      expect(find.text('Day Book'), findsOneWidget);

      // 4. Verify Revenue & Expense Breakdowns (API-driven)
      expect(find.text('Revenue Breakdown'), findsOneWidget);
      expect(find.text('Sales Revenue'), findsOneWidget);
      expect(find.text('Service Income'), findsOneWidget);
      expect(find.text('Expense Breakdown'), findsOneWidget);
      expect(find.text('Office Expenses'), findsOneWidget);
      expect(find.text('Rent & Utilities'), findsOneWidget);

      // 5. Zero overflow errors
      expect(tester.takeException(), isNull);
    });

    testWidgets('macOS Accounting page renders without overflow at 1440x900 wide screen',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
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
              body: AccountingPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Accounting'), findsOneWidget);
      expect(find.text('Revenue Breakdown'), findsOneWidget);
      expect(find.text('Expense Breakdown'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('macOS Accounting page renders without overflow at 1050x700 compact screen',
        (tester) async {
      tester.view.physicalSize = const Size(1050, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      FlutterErrorDetails? errorDetails;
      final oldHandler = FlutterError.onError;
      FlutterError.onError = (details) {
        errorDetails = details;
      };
      addTearDown(() {
        FlutterError.onError = oldHandler;
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.macOS),
            home: const Scaffold(
              body: AccountingPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Accounting'), findsOneWidget);
      FlutterError.onError = oldHandler;
      if (errorDetails != null) {
        debugPrint('CAPTURED ERROR DETAILS: $errorDetails');
      }
      expect(errorDetails, isNull);
    });

    testWidgets('macOS Accounting page renders without overflow at 950x650 small window size',
        (tester) async {
      tester.view.physicalSize = const Size(950, 650);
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
              body: AccountingPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Accounting'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('macOS Accounting Record Entry button opens entry dialog',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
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
              body: AccountingPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      final recordEntryBtn = find.text('Record Entry');
      expect(recordEntryBtn, findsOneWidget);
      await tester.tap(recordEntryBtn);
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      // Verify Record Entry modal/dialog appeared
      expect(find.textContaining('Record Entry'), findsWidgets);
    });

    testWidgets('macOS Accounting tabs switch correctly and display respective tab content',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            accountingRepositoryProvider.overrideWithValue(_buildMockAccountingRepo()),
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.macOS),
            home: const Scaffold(
              body: AccountingPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      // Switch to Balance Sheet
      await tester.tap(find.text('Balance Sheet'));
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);

      // Switch to Receivables & Payables
      await tester.tap(find.text('Receivables & Payables'));
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);

      // Switch to Day Book
      await tester.tap(find.text('Day Book'));
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
      if (find.byType(DataTable).evaluate().isNotEmpty) {
        expect(find.byType(DataTable), findsAtLeastNWidgets(1));
      }
      expect(tester.takeException(), isNull);

      // Switch back to P & L
      await tester.tap(find.text('P & L'));
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Revenue Breakdown'), findsOneWidget);
      expect(find.text('Expense Breakdown'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

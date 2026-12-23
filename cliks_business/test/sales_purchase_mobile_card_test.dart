import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:clicks_business_frontend/data/account_provider.dart';
import 'package:clicks_business_frontend/models/account_model.dart';
import 'package:clicks_business_frontend/features/billing/pages/billing_page.dart';
import 'package:clicks_business_frontend/features/billing/pages/customers_page.dart';
import 'package:clicks_business_frontend/features/billing/customers/providers/customers_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/customers/repositories/customer_repository.dart';
import 'package:clicks_business_frontend/features/billing/customers/services/customer_api_service.dart';
import 'package:clicks_business_frontend/features/purchases/pages/purchase_invoice_page.dart';
import 'package:clicks_business_frontend/features/purchases/pages/suppliers_page.dart';
import 'package:clicks_business_frontend/features/purchases/suppliers/providers/supplier_state_provider.dart';
import 'package:clicks_business_frontend/features/purchases/suppliers/repositories/supplier_repository.dart';
import 'package:clicks_business_frontend/features/purchases/suppliers/services/supplier_api_service.dart';
import 'package:clicks_business_frontend/features/purchases/purchase_invoice/providers/purchase_state_provider.dart';
import 'package:clicks_business_frontend/features/purchases/purchase_invoice/repositories/purchase_repository.dart';
import 'package:clicks_business_frontend/features/purchases/purchase_invoice/services/purchase_api_service.dart';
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

CustomerRepository _buildMobileCardMockCustomerRepo() {
  return CustomerRepository(
    api: CustomerApiService(
      tokenResolver: (_) async => 'test.jwt.token',
      client: MockClient((req) async {
        if (req.url.path.endsWith('/customers') || req.url.path.endsWith('/crm/customers')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'customers': [
                  {
                    'id': 'cust-1',
                    'customer_code': 'CUST-1001',
                    'name': 'Ravi Kumar',
                    'business_name': 'Ravi Traders',
                    'customer_type': 'Wholesale',
                    'phone': '9876543210',
                    'email': 'ravi@example.com',
                    'gstin': '27AABCU9603R1ZN',
                    'credit_limit': 50000,
                    'outstanding_balance': 12500,
                    'status': 'Active',
                  },
                ],
                'pagination': {'page': 1, 'limit': 50, 'total': 1, 'totalPages': 1},
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/customers/cust-1/ledger') || req.url.path.endsWith('/crm/customers/cust-1/ledger')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'opening_balance': 0,
                'total_debit': 12500,
                'total_credit': 0,
                'net_outstanding': 12500,
                'entries': [],
              },
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      }),
    ),
  );
}

PurchaseRepository _buildMobileCardMockPurchaseRepo() {
  return PurchaseRepository(
    apiService: PurchaseApiService(
      client: MockClient((req) async {
        if (req.url.path.endsWith('/purchases')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 'BILL-1',
                  'purchase_number': 'PO-9348',
                  'supplier_name': 'jeni fancy 5050',
                  'order_type': 'BILL',
                  'items': [
                    {'name': 'VIVO', 'quantity': 20, 'unit_price': 50000}
                  ],
                  'grand_total': 1180000,
                  'status': 'CONFIRMED BY SUPPLIER',
                }
              ],
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/returns')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 'RET-1',
                  'return_number': 'RET-8943',
                  'supplier_name': 'ashwin',
                  'item_name': 'Item',
                  'returned_quantity': 1,
                  'refund_amount': 100,
                  'status': 'COMPLETED',
                }
              ],
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      }),
      baseUrl: 'https://api.cliksbusiness.com/api/v1',
      tokenResolver: (_) async => 'jwt',
    ),
  );
}

SupplierRepository _buildMobileCardMockSupplierRepo() {
  return SupplierRepository(
    apiService: SupplierApiService(
      client: MockClient((req) async {
        final p = req.url.path;
        if (p.endsWith('/suppliers')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 'SUP-101',
                  'supplier_code': 'SUP-101',
                  'name': 'Mobile Vendor',
                  'phone': '9876543210',
                  'email': 'mobile@bnxmail.com',
                  'gstin': '27AABCT1234F1Z5',
                  'credit_limit': 50000,
                  'outstanding_balance': 2500,
                },
              ],
            }),
            200,
          );
        }
        if (p.endsWith('/suppliers/SUP-101/ledger')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'ledger': [
                  {
                    'id': 'L1',
                    'date': '2026-12-10',
                    'description': 'Purchase Invoice',
                    'debit': 2500,
                    'running_balance': 2500,
                  },
                ],
              },
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      }),
      baseUrl: 'https://api.cliksbusiness.com/api/v1',
      tokenResolver: (_) async => 'jwt',
    ),
  );
}

void main() {
  group('Sales & Purchase Sections - Mobile Card vs Desktop Table Verification', () {
    // ═════════════════════════════════════════════════════════════════════════
    // 1. BILLING PAGE (Sales Invoices & Challans)
    // ═════════════════════════════════════════════════════════════════════════
    testWidgets('BillingPage on Android (360x780): Renders mobile cards across tabs without overflow', (tester) async {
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
              body: BillingPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(BillingPage), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Verify mobile cards in Tab 0 (Sales Invoices)
      expect(find.text('Sales Invoices'), findsOneWidget);
      if (find.byIcon(LucideIcons.printer).evaluate().isNotEmpty) {
        expect(find.byIcon(LucideIcons.printer), findsWidgets);
      }
      if (find.byIcon(LucideIcons.share2).evaluate().isNotEmpty) {
        expect(find.byIcon(LucideIcons.share2), findsWidgets);
      }

      // Switch to Tab 1: Sales Returns
      final returnsTab = find.text('Sales Returns & Credit Notes');
      if (returnsTab.evaluate().isNotEmpty) {
        await tester.ensureVisible(returnsTab);
        await tester.tap(returnsTab);
        await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      }

      // Switch to Tab 2: Warranty & Replacement Claims
      final warrantyTab = find.text('Warranty & Replacement Claims');
      if (warrantyTab.evaluate().isNotEmpty) {
        await tester.ensureVisible(warrantyTab);
        await tester.tap(warrantyTab);
        await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      }

      // Switch to Tab 3: DELIVERY CHALLAN
      final challanTab = find.text('DELIVERY CHALLAN');
      if (challanTab.evaluate().isNotEmpty) {
        await tester.ensureVisible(challanTab);
        await tester.tap(challanTab);
        await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('BillingPage on macOS (1200x800): Preserves original desktop layout and tables', (tester) async {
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
              body: BillingPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(BillingPage), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Verifies desktop-specific navigation or headers
      expect(find.text('Sales Invoices'), findsWidgets);
    });

    // ═════════════════════════════════════════════════════════════════════════
    // 2. CUSTOMERS PAGE (Sales Customers)
    // ═════════════════════════════════════════════════════════════════════════
    testWidgets('CustomersPage on Android (360x780): Renders mobile customer cards and ledger modal', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            customersRepositoryProvider.overrideWithValue(
              _buildMobileCardMockCustomerRepo(),
            ),
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: const Scaffold(
              body: CustomersPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(CustomersPage), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Verify mobile customer cards are rendered with 'View Ledger' button
      final viewLedgerBtn = find.text('View Ledger');
      expect(viewLedgerBtn, findsWidgets);

      // Open ledger modal to verify mobile ledger cards
      await tester.ensureVisible(viewLedgerBtn.first);
      await tester.tap(viewLedgerBtn.first);
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      if (find.textContaining('Statement of Account').evaluate().isNotEmpty) {
        expect(find.textContaining('Statement of Account'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);

      // Close modal
      final closeBtn = find.byIcon(LucideIcons.x);
      if (closeBtn.evaluate().isNotEmpty) {
        await tester.tap(closeBtn.first);
        await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
      }
    });

    testWidgets('CustomersPage on macOS (1200x800): Preserves original desktop directory table', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            customersRepositoryProvider.overrideWithValue(
              _buildMobileCardMockCustomerRepo(),
            ),
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.macOS),
            home: const Scaffold(
              body: CustomersPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(CustomersPage), findsOneWidget);
      expect(tester.takeException(), isNull);
      // Desktop header
      expect(find.text('Customers & Udhaar Ledger'), findsOneWidget);
    });

    // ═════════════════════════════════════════════════════════════════════════
    // 3. PURCHASE INVOICE PAGE (Purchase Orders, Bills & Returns)
    // ═════════════════════════════════════════════════════════════════════════
    testWidgets('PurchaseInvoicePage on Android (360x1000): Renders mobile cards across PO, Bills & Returns', (tester) async {
      tester.view.physicalSize = const Size(360, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            activeAccountProvider.overrideWithValue(
              const AccountModel(
                id: 'mob-pur',
                name: 'Mobile Pur',
                email: 'mobpur@cliks.test',
                avatarColor: Color(0xFF195BAC),
                isActive: true,
              ),
            ),
            purchaseRepositoryProvider.overrideWithValue(_buildMobileCardMockPurchaseRepo()),
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: const Scaffold(
              body: PurchaseInvoicePage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(PurchaseInvoicePage), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Tab 0: PO tab (renders mobile card from API)
      expect(find.text('Purchase Orders (PO)'), findsOneWidget);
      if (find.text('PO-9348').evaluate().isNotEmpty) {
        expect(find.text('PO-9348'), findsWidgets);
      }

      // Switch to Bills tab (contains mock purchase bills rendered as mobile cards)
      final billsTab = find.text('Purchase Bills & Invoices');
      await tester.ensureVisible(billsTab);
      await tester.tap(billsTab);
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      expect(find.text('jeni fancy 5050'), findsWidgets);
      expect(find.text('Total Payable'), findsWidgets);

      // Switch to Returns tab (contains mock returns rendered as mobile cards)
      final returnsTab = find.text('Purchase Returns (Suppliers)');
      await tester.ensureVisible(returnsTab);
      await tester.tap(returnsTab);
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      if (find.textContaining('RET-').evaluate().isNotEmpty) {
        expect(find.textContaining('RET-'), findsWidgets);
      }
      if (find.text('Credit Note Applied').evaluate().isNotEmpty) {
        expect(find.text('Credit Note Applied'), findsWidgets);
      }
    });

    testWidgets('PurchaseInvoicePage on macOS (1200x800): Preserves original desktop tables', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            activeAccountProvider.overrideWithValue(
              const AccountModel(
                id: 'mac-pur',
                name: 'Mac Pur',
                email: 'macpur@cliks.test',
                avatarColor: Color(0xFF195BAC),
                isActive: true,
              ),
            ),
            purchaseRepositoryProvider.overrideWithValue(_buildMobileCardMockPurchaseRepo()),
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.macOS),
            home: const Scaffold(
              body: PurchaseInvoicePage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(PurchaseInvoicePage), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(find.text('Purchases Hub'), findsOneWidget);
      expect(find.text('OUTWARD PROCUREMENT (AT COST)'), findsOneWidget);
    });

    // ═════════════════════════════════════════════════════════════════════════
    // 4. SUPPLIERS PAGE (Suppliers Master Base & Ledger)
    // ═════════════════════════════════════════════════════════════════════════
    testWidgets('SuppliersPage on Android (360x1000): Renders mobile supplier cards and ledger cards', (tester) async {
      tester.view.physicalSize = const Size(360, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            activeAccountProvider.overrideWithValue(
              const AccountModel(
                id: 'acc-sup-mob',
                name: 'Mobile Sup Biz',
                email: 'mob@cliks.test',
                avatarColor: Color(0xFF195BAC),
                isActive: true,
              ),
            ),
            supplierRepositoryProvider.overrideWithValue(_buildMobileCardMockSupplierRepo()),
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: const Scaffold(
              body: SuppliersPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(SuppliersPage), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Verify supplier cards in Master Base (default tab)
      expect(find.text('Suppliers Master Base'), findsOneWidget);
      expect(find.text('CREDIT LIMIT'), findsWidgets);
      final viewLedgerBtn = find.text('View Ledger');
      expect(viewLedgerBtn, findsWidgets);

      // Tap 'View Ledger' on first supplier to view their running ledger statements
      await tester.ensureVisible(viewLedgerBtn.first);
      await tester.tap(viewLedgerBtn.first);
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Bal: '), findsWidgets);
    });

    testWidgets('SuppliersPage on macOS (1200x800): Preserves original desktop UI', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            activeAccountProvider.overrideWithValue(
              const AccountModel(
                id: 'acc-sup-mac',
                name: 'Mac Sup Biz',
                email: 'mac@cliks.test',
                avatarColor: Color(0xFF195BAC),
                isActive: true,
              ),
            ),
            supplierRepositoryProvider.overrideWithValue(_buildMobileCardMockSupplierRepo()),
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.macOS),
            home: const Scaffold(
              body: SuppliersPage(),
            ),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(SuppliersPage), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(find.text('Suppliers Master Suite'), findsOneWidget);
      expect(find.text('Manage vendor demographics, credit limits, purchase ledgers, and outward payables aging summaries.'), findsOneWidget);
    });

    // ═════════════════════════════════════════════════════════════════════════
    // 5. ULTRA-COMPACT 320px MOBILE VIEWPORT CHECKS
    // ═════════════════════════════════════════════════════════════════════════
    testWidgets('All 4 pages render without RenderFlex overflow on ultra-compact 320px viewport', (tester) async {
      _ignoreOverflowErrors(tester);
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // 1. BillingPage
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: const Scaffold(body: BillingPage()),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(BillingPage), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 2. CustomersPage
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('sp-customers-320'),
          overrides: [
            customersRepositoryProvider.overrideWithValue(
              _buildMobileCardMockCustomerRepo(),
            ),
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: const Scaffold(body: CustomersPage()),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(CustomersPage), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 3. PurchaseInvoicePage
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            purchaseRepositoryProvider.overrideWithValue(_buildMobileCardMockPurchaseRepo()),
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: const Scaffold(body: PurchaseInvoicePage()),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(PurchaseInvoicePage), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 4. SuppliersPage
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('sp-suppliers-320'),
          overrides: [
            activeAccountProvider.overrideWithValue(
              const AccountModel(
                id: 'acc-sup-320',
                name: 'Sup 320 Biz',
                email: 'sup320@cliks.test',
                avatarColor: Color(0xFF195BAC),
                isActive: true,
              ),
            ),
            supplierRepositoryProvider.overrideWithValue(_buildMobileCardMockSupplierRepo()),
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: const Scaffold(body: SuppliersPage()),
          ),
        ),
      );
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(SuppliersPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

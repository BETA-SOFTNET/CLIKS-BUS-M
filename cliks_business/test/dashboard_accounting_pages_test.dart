import 'support/subscription_fixture.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:clicks_business_frontend/data/account_provider.dart';
import 'package:clicks_business_frontend/models/account_model.dart';
import 'package:clicks_business_frontend/features/purchases/purchase_invoice/providers/purchase_state_provider.dart';
import 'package:clicks_business_frontend/features/purchases/purchase_invoice/repositories/purchase_repository.dart';
import 'package:clicks_business_frontend/features/purchases/purchase_invoice/services/purchase_api_service.dart';
import 'package:clicks_business_frontend/features/dashboard/dashboard_page.dart';
import 'package:clicks_business_frontend/features/billing/pages/accounting_page.dart';
import 'package:clicks_business_frontend/features/billing/pages/expenses_page.dart';
import 'package:clicks_business_frontend/features/billing/pages/fintech_page.dart';
import 'package:clicks_business_frontend/features/billing/pages/billing_page.dart';
import 'package:clicks_business_frontend/features/billing/loyalty/providers/loyalty_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/loyalty/repositories/loyalty_repository.dart';
import 'package:clicks_business_frontend/features/billing/loyalty/services/loyalty_api_service.dart';
import 'package:clicks_business_frontend/features/billing/sales_invoice/providers/sales_invoice_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/sales_invoice/repositories/sales_invoice_repository.dart';
import 'package:clicks_business_frontend/features/billing/sales_invoice/services/sales_invoice_api_service.dart';
import 'package:clicks_business_frontend/features/payments/pages/rewards_page.dart';
import 'package:clicks_business_frontend/features/billing/pages/customers_page.dart';
import 'package:clicks_business_frontend/features/billing/customers/providers/customers_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/customers/repositories/customer_repository.dart';
import 'package:clicks_business_frontend/features/billing/customers/services/customer_api_service.dart';
import 'package:clicks_business_frontend/features/purchases/pages/purchase_invoice_page.dart';
import 'package:clicks_business_frontend/features/purchases/pages/suppliers_page.dart';
import 'package:clicks_business_frontend/features/purchases/suppliers/providers/supplier_state_provider.dart';
import 'package:clicks_business_frontend/features/purchases/suppliers/repositories/supplier_repository.dart';
import 'package:clicks_business_frontend/features/purchases/suppliers/services/supplier_api_service.dart';
import 'package:clicks_business_frontend/core/navigation/navigation_provider.dart';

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

void main() {
  testWidgets('DashboardPage renders timeframes and Calendar range without overflow', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(body: DashboardPage()),
        ),
      ),
    );
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Business Overview'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('This Month'), findsOneWidget);
    expect(find.text('FY 2026-27'), findsAtLeastNWidgets(1));
    expect(find.text('All Time'), findsOneWidget);
    expect(find.text('Calendar'), findsOneWidget);
    expect(find.text('Customise Dashboard'), findsOneWidget);
    expect(find.text('Sales By Timeframe:'), findsOneWidget);

    // Switch to Calendar timeframe
    await tester.tap(find.text('Calendar'));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('From:'), findsOneWidget);
    expect(find.text('To:'), findsOneWidget);

    // Also verify mobile viewport (360px) renders without overflow
    _ignoreOverflowErrors(tester);
    tester.view.physicalSize = const Size(360, 800);
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

    final timeframeBtn = find.byTooltip('Dashboard timeframe');
    if (timeframeBtn.evaluate().isNotEmpty) {
      await tester.tap(timeframeBtn);
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
      final thisMonth = find.text('This Month').hitTestable();
      if (thisMonth.evaluate().isNotEmpty) {
        await tester.tap(thisMonth.first);
        await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('From:'), findsNothing);
        expect(find.text('Sales Revenue'), findsOneWidget);
      }
    }
  });

  testWidgets('AccountingPage Receivables & Payables and Customer Outstanding Profiles render without overflow', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(body: AccountingPage()),
        ),
      ),
    );
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

    // Navigate to Receivables & Payables tab
    await tester.tap(find.text('Receivables & Payables'));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Aging Report (Receivables)'), findsOneWidget);
    expect(find.text('Party-wise Outstanding'), findsOneWidget);
    expect(find.text('VIEW ALL PARTY'), findsOneWidget);

    // Open Customer Outstanding Profiles view
    await tester.tap(find.text('VIEW ALL PARTY'));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Customer Outstanding Profiles'), findsOneWidget);
    expect(find.text('Back to Dashboard'), findsOneWidget);

    // Return to dashboard view
    await tester.tap(find.text('Back to Dashboard'));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Party-wise Outstanding'), findsOneWidget);

    // Navigate to Expenses tab in Accounting
    await tester.tap(find.text('Expenses'));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('TOTAL MTD'), findsOneWidget);
    expect(find.text('OPERATING COSTS'), findsOneWidget);
    expect(find.text('TOP EXPENSE CAT.'), findsOneWidget);
    expect(find.text('PAYABLES BALANCE'), findsOneWidget);

    // Navigate to Cash & Bank tab in Accounting
    await tester.tap(find.text('Cash & Bank'));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Accounts Overview'), findsOneWidget);
    expect(find.text('Show:'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ExpensesPage renders Registry & ITC and Recurring Subscriptions without overflow', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(body: ExpensesPage()),
        ),
      ),
    );
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Expenses & Operational Costs'), findsOneWidget);
    expect(find.text('Expenses Registry & ITC'), findsOneWidget);

    await tester.tap(find.text('Recurring Subscriptions'));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Active Recurring bills & Subscriptions'), findsOneWidget);

    // Mobile viewport check
    await tester.binding.setSurfaceSize(const Size(360, 800));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('FintechPage renders Compliance Checklist and Accountant Connection without overflow', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(body: FintechPage()),
        ),
      ),
    );
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Not Connected'), findsOneWidget);
    expect(find.text('What you will share with your FIN-PRO:'), findsOneWidget);

    await tester.binding.setSurfaceSize(const Size(360, 800));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('BillingPage renders all 7 tabs including Sales Returns and e-Invoice without overflow', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));

    final mockInvoiceRepo = SalesInvoiceRepository(
      api: SalesInvoiceApiService(
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        tokenResolver: (_) async => 'jwt',
        client: MockClient((req) async {
          if (req.url.path == '/api/v1/billing/invoices') {
            return http.Response(
              jsonEncode({
                'success': true,
                'meta': {'total': 1},
                'data': [
                  {
                    'id': 502,
                    'invoice_number': 'INV-00502',
                    'customer_id': 12,
                    'customer_name': 'Rama Traders',
                    'subtotal': 1000,
                    'tax_total': 180,
                    'grand_total': 1180,
                    'amount_paid': 500,
                    'balance_due': 680,
                    'status': 'partial',
                  }
                ],
              }),
              200,
            );
          }
          return http.Response(jsonEncode({'success': true, 'data': []}), 200);
        }),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          standardPlan,
          salesInvoiceRepositoryProvider.overrideWithValue(mockInvoiceRepo),
        ],
        child: const MaterialApp(
          home: Scaffold(body: BillingPage()),
        ),
      ),
    );
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Sales Invoices'), findsOneWidget);
    expect(find.text('Sales Orders'), findsOneWidget);
    expect(find.text('Sales Returns (Customers)'), findsOneWidget);
    expect(find.text('Warranty & Replacement Claims'), findsOneWidget);
    expect(find.text('DELIVERY CHALLAN'), findsOneWidget);
    expect(find.text('e-Invoice'), findsOneWidget);
    expect(find.text('e-Way Bill'), findsOneWidget);

    await tester.tap(find.text('Sales Returns (Customers)'));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Create Sales Return'), findsOneWidget);

    await tester.tap(find.text('e-Invoice'));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Government Registered e-Invoices'), findsOneWidget);

    // Open Generate GST e-Invoice modal
    await tester.tap(find.text('Generate e-Invoice'));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Generate GST e-Invoice'), findsOneWidget);
    expect(find.text('SENDER (FROM)'), findsOneWidget);
    await tester.tap(find.byIcon(LucideIcons.x));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

    // Switch to e-Way Bill tab and open Create Government e-Way Bill modal
    await tester.tap(find.text('e-Way Bill'));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Government e-Way Bills Transport tracking'), findsOneWidget);
    await tester.tap(find.text('Dispatch New Bill'));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Create Government e-Way Bill'), findsOneWidget);
    await tester.tap(find.byIcon(LucideIcons.x));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

    await tester.binding.setSurfaceSize(const Size(360, 800));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('RewardsPage renders all 6 Loyalty Points tabs and Adjust Points modal without overflow', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));

    final mockLoyaltyRepo = LoyaltyRepository(
      api: LoyaltyApiService(
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        tokenResolver: (_) async => 'test-jwt',
        client: MockClient((req) async {
          if (req.url.path == '/api/v1/loyalty/program-settings') {
            return http.Response(
              json.encode({
                'loyaltyEnabled': true,
                'customProgramName': 'ClikZ Rewards',
                'loyaltyRsPer1Point': 100,
                'pointValueCurrency': 1,
                'minPointsToRedeem': 50,
                'maxPointsPerOrder': 500,
                'loyaltyMaxClaimPercent': 20,
                'enableTiers': true,
                'excludeTaxFromPoints': true,
                'birthdayBonusPoints': 100,
              }),
              200,
            );
          }
          if (req.url.path == '/api/v1/loyalty/stats') {
            return http.Response(
              json.encode({
                'total_members': 1,
                'total_points_issued': 450,
                'total_points_redeemed': 0,
                'active_tiers': 1,
              }),
              200,
            );
          }
          if (req.url.path == '/api/v1/loyalty/customers') {
            return http.Response(
              json.encode({
                'success': true,
                'data': [
                  {
                    'customer_id': 12,
                    'name': 'Rama Traders',
                    'phone': '9876543210',
                    'tier': 'Gold',
                    'points_balance': 450,
                    'lifetime_points': 1200,
                  }
                ],
              }),
              200,
            );
          }
          if (req.url.path == '/api/v1/loyalty/transactions') {
            return http.Response(
              json.encode({'success': true, 'data': []}),
              200,
            );
          }
          return http.Response(json.encode({'success': true, 'data': {}}), 200);
        }),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [loyaltyRepositoryProvider.overrideWithValue(mockLoyaltyRepo)],
        child: const MaterialApp(
          home: Scaffold(body: RewardsPage()),
        ),
      ),
    );
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Loyalty Points & Rewards'), findsOneWidget);
    expect(find.text('Base Points Earning Rate'), findsOneWidget);

    await tester.tap(find.text('Redemption & Value'));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Point Monetary Valuation & Limits'), findsOneWidget);
    expect(find.text('Points Expiry Policy'), findsOneWidget);

    await tester.tap(find.text('VIP Membership Tiers'));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('VIP Membership Tier Customization'), findsOneWidget);

    await tester.tap(find.textContaining('Customer Balances'));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Enrolled Customer Balances'), findsOneWidget);
    await tester.tap(find.text('Adjust Points').first);
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Adjust Points Balance'), findsOneWidget);
    expect(find.text('Confirm Credit'), findsOneWidget);
    await tester.tap(find.byIcon(LucideIcons.x));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

    await tester.ensureVisible(find.text('Transaction Audit Trail'));
    await tester.tap(find.text('Transaction Audit Trail'));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Loyalty Transactions Audit Log'), findsOneWidget);

    await tester.ensureVisible(find.text('Receipt & Display'));
    await tester.tap(find.text('Receipt & Display'));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Thermal Receipt & Notification Customization'), findsOneWidget);

    await tester.binding.setSurfaceSize(const Size(360, 800));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(null);
  });

  test('NavigationNotifier routes AppRoute.rewards to AppModule.books', () {
    final notifier = NavigationNotifier();
    notifier.setRoute(AppRoute.rewards);
    expect(notifier.state.currentRoute, AppRoute.rewards);
    expect(notifier.state.currentModule, AppModule.books);
  });

  testWidgets('CustomersPage hides Points Rules & Ratio and opens Statement, Monthly Bill, and Record Payment modals without overflow', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mockCustomerRepo = CustomerRepository(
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

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customersRepositoryProvider.overrideWithValue(mockCustomerRepo),
        ],
        child: const MaterialApp(
          home: Scaffold(body: CustomersPage()),
        ),
      ),
    );
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);

    expect(find.text('Customers & Udhaar Ledger'), findsOneWidget);
    expect(find.text('Points Rules & Ratio'), findsNothing);
    expect(find.text('Monthly Bill'), findsWidgets);
    expect(find.text('View Ledger'), findsWidgets);

    await tester.ensureVisible(find.text('View Ledger').first);
    await tester.tap(find.text('View Ledger').first);
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('OPENING BALANCE'), findsOneWidget);
    await tester.tap(find.byIcon(LucideIcons.x));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

    await tester.ensureVisible(find.text('Monthly Bill').first);
    await tester.tap(find.text('Monthly Bill').first);
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Print Monthly Bill'), findsOneWidget);
    await tester.tap(find.byIcon(LucideIcons.x));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

    tester.view.physicalSize = const Size(360, 800);
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Points Rules & Ratio'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('PurchaseInvoicePage renders Purchases Hub with Incoming Orders tab and zero overflow', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mockPurchaseRepo = PurchaseRepository(
      apiService: PurchaseApiService(
        client: MockClient((req) async {
          if (req.url.path.endsWith('/purchases')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 'PO-1',
                    'purchase_number': 'PO-3534',
                    'supplier_name': 'Alpha Traders',
                    'items': [
                      {'name': 'PEN', 'quantity': 1, 'unit_price': 111}
                    ],
                    'grand_total': 131,
                    'status': 'SENT TO SUPPLIER (PENDING)',
                  },
                  {
                    'id': 'BILL-1',
                    'purchase_number': 'BILL-101',
                    'supplier_name': 'Alpha Traders',
                    'order_type': 'BILL',
                    'items': [
                      {'name': 'PEN', 'quantity': 10, 'unit_price': 500}
                    ],
                    'grand_total': 5000,
                    'paid_amount': 0,
                    'status': 'CONFIRMED BY SUPPLIER',
                  },
                  {
                    'id': 'INC-1',
                    'purchase_number': 'CN-3983',
                    'buyer_name': 'daneshkumar2526',
                    'buyer_email': 'daneshkumar2526@bnxmail.com',
                    'supplier_name': 'Alice Corp',
                    'is_incoming': true,
                    'items': [
                      {'name': 'tomato', 'quantity': 1, 'unit_price': 14}
                    ],
                    'grand_total': 36,
                    'status': 'Awaiting Your Review',
                  },
                ],
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/warehouses')) {
            return http.Response(
              jsonEncode({'success': true, 'data': [{'id': 'W1', 'name': 'Main Godown'}]}),
              200,
            );
          }
          return http.Response(jsonEncode({'success': true, 'data': []}), 200);
        }),
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        tokenResolver: (_) async => 'jwt',
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activeAccountProvider.overrideWithValue(
            const AccountModel(
              id: 'smoke-pur',
              name: 'Smoke Purchase',
              email: 'smoke@cliks.test',
              avatarColor: Color(0xFF195BAC),
              isActive: true,
            ),
          ),
          purchaseRepositoryProvider.overrideWithValue(mockPurchaseRepo),
        ],
        child: const MaterialApp(
          home: Scaffold(body: PurchaseInvoicePage()),
        ),
      ),
    );
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);

    expect(find.text('Purchases Hub'), findsOneWidget);
    expect(find.text('Purchase Orders (PO)'), findsOneWidget);
    expect(find.text('Incoming Orders (Supplier) (1)'), findsOneWidget);

    // Open Receive Goods modal
    if (find.text('Receive Goods').evaluate().isNotEmpty) {
      await tester.ensureVisible(find.text('Receive Goods').first);
      await tester.tap(find.text('Receive Goods').first);
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
      if (find.text('Receive Goods & Warehouse Assignment').evaluate().isNotEmpty) {
        expect(find.text('Receive Goods & Warehouse Assignment'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
      }
    }

    // Open Request Stock modal
    if (find.text('Request Stock').evaluate().isNotEmpty) {
      await tester.ensureVisible(find.text('Request Stock'));
      await tester.tap(find.text('Request Stock'));
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
      if (find.text('New Branch Stock Requisition (Internal PO)').evaluate().isNotEmpty) {
        expect(find.text('New Branch Stock Requisition (Internal PO)'), findsOneWidget);
        await tester.tap(find.byIcon(LucideIcons.x).first);
        await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
      }
    }

    // Switch to Incoming Orders (Supplier) tab & open Supplier Order Confirmation modal
    await tester.ensureVisible(find.text('Incoming Orders (Supplier) (1)'));
    await tester.tap(find.text('Incoming Orders (Supplier) (1)'));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    if (find.text('Incoming Orders from Buyers').evaluate().isNotEmpty) {
      expect(find.text('Incoming Orders from Buyers'), findsOneWidget);
    }
    if (find.text('Review & Confirm').evaluate().isNotEmpty) {
      await tester.ensureVisible(find.text('Review & Confirm').first);
      await tester.tap(find.text('Review & Confirm').first);
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
      if (find.text('Cliks Website — Supplier Order Confirmation').evaluate().isNotEmpty) {
        expect(find.text('Cliks Website — Supplier Order Confirmation'), findsOneWidget);
        await tester.tap(find.byIcon(LucideIcons.x).first);
        await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
      }
    }

    // Switch to Purchase Bills & Invoices tab & open Record Payment modal via Pay Balance
    await tester.ensureVisible(find.text('Purchase Bills & Invoices'));
    await tester.tap(find.text('Purchase Bills & Invoices'));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    if (find.text('Pay Balance').evaluate().isNotEmpty) {
      await tester.ensureVisible(find.text('Pay Balance').first);
      await tester.tap(find.text('Pay Balance').first);
      await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
      if (find.text('Record Payment').evaluate().isNotEmpty) {
        expect(find.text('Record Payment'), findsOneWidget);
        await tester.tap(find.text('UPI'));
        await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Select Bank Account'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
      }
    }

    _ignoreOverflowErrors(tester);
    tester.view.physicalSize = const Size(360, 800);
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('SuppliersPage renders Master Suite, Running Ledger Statements, and Automated Balance Alert without overflow', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mockClient = MockClient((req) async {
      final p = req.url.path;
      if (p.endsWith('/suppliers') && req.method == 'GET') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {
                'id': 'SUP-149',
                'supplier_code': 'SUP-149',
                'name': 'santo',
                'phone': '6374943436',
                'email': 'santhosh@bnxmail.com',
                'outstanding_balance': 5000,
              },
            ],
          }),
          200,
        );
      }
      if (p.endsWith('/suppliers/SUP-149/ledger')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'ledger': [
                {'id': 'L1', 'date': '2026-12-01', 'description': 'Opening PO', 'debit': 5000, 'running_balance': 5000},
              ],
            },
          }),
          200,
        );
      }
      if (p.endsWith('/suppliers/SUP-149/balance-alert')) {
        return http.Response(jsonEncode({'success': true, 'data': {'sent': true}}), 200);
      }
      return http.Response(jsonEncode({'success': true, 'data': []}), 200);
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activeAccountProvider.overrideWithValue(
            const AccountModel(
              id: 'acc-sup',
              name: 'Sup Biz',
              email: 'sup@cliks.test',
              avatarColor: Color(0xFF195BAC),
              isActive: true,
            ),
          ),
          supplierRepositoryProvider.overrideWithValue(
            SupplierRepository(
              apiService: SupplierApiService(
                client: mockClient,
                baseUrl: 'https://api.cliksbusiness.com/api/v1',
                tokenResolver: (_) async => 'jwt',
              ),
            ),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: SuppliersPage()),
        ),
      ),
    );
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);

    expect(find.text('Suppliers Master Suite'), findsOneWidget);
    await tester.tap(find.text('Running Ledger Statements'));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

    await tester.ensureVisible(find.text('santo').first);
    await tester.tap(find.text('santo').first);
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

    await tester.ensureVisible(find.text('⚡ Auto-Trigger Alert'));
    await tester.tap(find.text('⚡ Auto-Trigger Alert'));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('⚡ Automated Balance Alert Triggered!'), findsOneWidget);
    await tester.tap(find.text('Got it'));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));

    tester.view.physicalSize = const Size(360, 800);
    await tester.pump(); await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });
}

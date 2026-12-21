import 'dart:convert';

import 'package:clicks_business_frontend/core/navigation/navigation_provider.dart';
import 'package:clicks_business_frontend/features/navigation/shell_layout.dart';
import 'package:clicks_business_frontend/features/navigation/widgets/sidebar.dart';
import 'package:clicks_business_frontend/features/billing/pages/orders_page.dart';
import 'package:clicks_business_frontend/features/billing/sales_invoice/models/sales_invoice_models.dart';
import 'package:clicks_business_frontend/features/billing/sales_invoice/providers/sales_invoice_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/sales_invoice/services/sales_invoice_api_service.dart';
import 'package:clicks_business_frontend/features/billing/sales_orders/providers/sales_orders_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/sales_orders/services/sales_orders_api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/subscription_fixture.dart';

const _invoices = [
  {
    'id': 3,
    'invoice_number': 'POS-000001',
    'client_name': 'Walk-in Customer',
    'amount': '0',
    'status': 'Paid',
    'created_at': '2026-12-21T05:29:30.436Z',
    'due_date': '2026-12-21',
    'invoice_type': 'POS',
    'total_amount': 0,
    'tax_amount': 0,
    'paid_amount': 0,
    'due_amount': 0,
    'billed_by': 'Fixture Cashier',
    'items': [
      {
        'product_id': 4,
        'name': 'Fixture Product',
        'qty': 4,
        'rate': 34,
        'gst_rate': 0,
        'total': 136,
      },
    ],
  },
  {
    'id': 1,
    'invoice_number': 'INV-000001',
    'client_name': 'Fixture Client',
    'amount': '5000',
    'status': 'Paid',
    'created_at': '2026-12-19T09:37:42.543Z',
    'due_date': '2026-12-19',
    'invoice_type': null,
    'total_amount': 5000,
    'paid_amount': 5000,
    'due_amount': 0,
    'items': [],
  },
];

void main() {
  test(
    'invoice totals and KPIs use the recorded amounts, including POS zero',
    () {
      final invoices = _invoices.map(SalesInvoiceModel.fromJson).toList();
      expect(invoices.first.isPos, isTrue);
      expect(invoices.first.billedBy, 'Fixture Cashier');
      expect(invoices.first.grandTotal, 0);
      expect(invoices.first.items.single.total, 136);
      expect(invoices.last.isPos, isFalse);
      final totals = InvoiceDashboardKpis.fromInvoices(invoices);
      expect(totals.totalInvoiced, 5000);
      expect(totals.paidRevenue, 5000);
      expect(totals.outstandingBalance, 0);
      expect(totals.activeClientsCount, 2);
    },
  );

  for (final width in [1440.0, 360.0]) {
    testWidgets('Invoices and Sales Orders load independently at ${width}px', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final invoicePaths = <String>[];
      final orderPaths = <String>[];
      http.Response success(Object data) =>
          http.Response(jsonEncode({'success': true, 'data': data}), 200);
      final invoiceApi = SalesInvoiceApiService(
        tokenResolver: (_) async => 'invoice-test-token',
        client: MockClient((req) async {
          invoicePaths.add(req.url.path);
          return success(
            req.url.path.endsWith('/billing/invoices') ? _invoices : [],
          );
        }),
      );
      final orderApi = SalesOrdersApiService(
        tokenResolver: (_) async => 'orders-test-token',
        client: MockClient((req) async {
          orderPaths.add(req.url.path);
          return success(
            req.url.path.endsWith('/orders')
                ? [
                    {
                      'id': 77,
                      'order_number': 'ORDER-FIXTURE-77',
                      'customer_name': 'Order Customer',
                      'status': 'confirmed',
                      'grand_total': 2000,
                    },
                  ]
                : [],
          );
        }),
      );
      final container = ProviderContainer(
        overrides: [
          standardPlan,
          salesInvoiceApiServiceProvider.overrideWithValue(invoiceApi),
          salesOrdersApiServiceProvider.overrideWithValue(orderApi),
        ],
      );
      addTearDown(container.dispose);
      final navigation = container.read(navigationProvider.notifier);
      navigation.setRoute(AppRoute.billing);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: ShellLayout()),
        ),
      );
      await tester.pumpAndSettle();
      expect(invoicePaths, contains('/api/v1/billing/invoices'));
      expect(orderPaths, isEmpty);
      expect(find.text('POS-000001'), findsOneWidget);
      expect(find.text('INV-000001'), findsOneWidget);
      expect(find.text('POS BILLED PRODUCT'), findsOneWidget);
      expect(find.text('Billed by: Fixture Cashier'), findsOneWidget);

      final ordersTab = find.text('Sales Orders').first;
      await tester.ensureVisible(ordersTab);
      await tester.tap(ordersTab);
      await tester.pumpAndSettle();
      expect(orderPaths, contains('/api/v1/orders'));
      expect(find.byType(OrdersPage), findsOneWidget);
      expect(find.text('ORDER-FIXTURE-77'), findsOneWidget);
      expect(find.text('Order Reports'), findsOneWidget);
      expect(find.text('POS-000001'), findsNothing);

      if (width < 950) {
        final shell = tester
            .stateList<ScaffoldState>(find.byType(Scaffold))
            .firstWhere((scaffold) => scaffold.hasDrawer);
        shell.openDrawer();
        await tester.pumpAndSettle();
      }
      final sidebar = find.byType(Sidebar);
      expect(
        find.descendant(of: sidebar, matching: find.text('Sales Orders')),
        findsNothing,
      );
      final invoiceLink = find.descendant(
        of: sidebar,
        matching: find.text('Sales Invoice'),
      );
      await tester.ensureVisible(invoiceLink);
      await tester.tap(invoiceLink);
      await tester.pumpAndSettle();
      expect(find.byType(OrdersPage), findsNothing);
      expect(find.text('POS-000001'), findsOneWidget);
      navigation.setRoute(AppRoute.sales);
      await tester.pumpAndSettle();
      expect(find.byType(OrdersPage), findsOneWidget);
      expect(find.text('ORDER-FIXTURE-77'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

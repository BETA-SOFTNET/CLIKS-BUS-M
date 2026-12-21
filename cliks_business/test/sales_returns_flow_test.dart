import 'dart:convert';

import 'package:clicks_business_frontend/features/billing/pages/billing_page.dart';
import 'package:clicks_business_frontend/features/billing/sales_invoice/models/sales_invoice_models.dart';
import 'package:clicks_business_frontend/features/billing/sales_invoice/providers/sales_invoice_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/sales_invoice/services/sales_invoice_api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/subscription_fixture.dart';

void main() {
  for (final width in [1440.0, 360.0]) {
    testWidgets(
      'sales returns and warranty claims save and reload at ${width}px',
      (tester) async {
        tester.view.physicalSize = Size(width, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final submissions = <Map<String, dynamic>>[];
        final records = <Map<String, dynamic>>[
          {
            'id': 91,
            'return_type': 'purchase',
            'return_number': 'EXCLUDED-PURCHASE',
          },
        ];
        final listQueries = <String?>[];
        var rejectFirstClaim = true;
        final client = MockClient((request) async {
          Object data = <String, dynamic>{};
          var status = 200;
          switch (request.url.path) {
            case '/api/v1/billing/invoices':
              data = [
                {
                  'id': 42,
                  'invoice_number': 'INV-FIXTURE-42',
                  'customer_id': 8,
                  'customer_name': 'Fixture Customer',
                  'status': 'Paid',
                  'grand_total': '236',
                  'items': [
                    {
                      'product_id': '6',
                      'product_name': 'Fixture Product',
                      'quantity': 2,
                      'price': '100',
                      'gst_percentage': '18',
                      'total': '236',
                      'serial_number': 'SERIAL-42',
                      'warranty_period': '2 Years',
                    },
                  ],
                },
              ];
            case '/api/v1/returns':
              if (request.method == 'POST') {
                final payload =
                    jsonDecode(request.body) as Map<String, dynamic>;
                submissions.add(payload);
                final kind = payload['return_type'];
                if (kind == 'warranty' && rejectFirstClaim) {
                  rejectFirstClaim = false;
                  submissions.removeLast();
                  return http.Response(
                    jsonEncode({
                      'success': false,
                      'message': 'Fixture claim rejected',
                    }),
                    422,
                  );
                }
                expect(request.headers['Authorization'], 'Bearer test-token');
                final item = (payload['items'] as List).single as Map;
                final saved = <String, dynamic>{
                  'id': submissions.length,
                  'return_type': kind,
                  'return_number': kind == 'warranty'
                      ? 'CLAIM-FROM-API'
                      : 'CREDIT-FROM-API',
                  'return_date': payload['return_date'],
                  'client_name': payload['client_name'],
                  'invoice_id': payload['invoice_number'],
                  'refund_amount': payload['refund_amount'].toString(),
                  'status': 'Pending',
                  'claim_type': null,
                  'inspection_status': 'Pending Check',
                  'items': [
                    {
                      'product_id': item['product_id'].toString(),
                      'product_name': item['product_name'],
                      'serial_number': item['serial_number'],
                      'return_quantity': item['return_quantity'],
                      'price': '100',
                      'gst_percentage': '18',
                      'total': item['total'].toString(),
                    },
                  ],
                };
                records.add(saved);
                data = saved;
                status = 201;
              } else {
                listQueries.add(request.url.queryParameters['type']);
                // A mixed response must still keep each tab's records separate.
                data = {'returns': records};
              }
            case '/api/v1/products':
              data = [
                {
                  'id': 6,
                  'name': 'Fixture Product',
                  'warranty_period': '2 Years',
                },
              ];
            case '/api/v1/customers':
              data = [];
          }
          return http.Response(
            jsonEncode({'success': true, 'data': data}),
            status,
          );
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              standardPlan,
              salesInvoiceApiServiceProvider.overrideWithValue(
                SalesInvoiceApiService(
                  client: client,
                  tokenResolver: (_) async => 'test-token',
                ),
              ),
            ],
            child: const MaterialApp(home: BillingPage()),
          ),
        );
        await tester.pumpAndSettle();

        Future<void> selectInvoice() async {
          await tester.tap(
            find.byType(DropdownButtonFormField<SalesInvoiceModel>),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('INV-FIXTURE-42 — Fixture Customer').last);
          await tester.pumpAndSettle();
        }

        Future<void> submit() async {
          final save = find.text('Submit & Save Record');
          await tester.ensureVisible(save);
          await tester.tap(save);
          await tester.pumpAndSettle();
        }

        Future<void> tapVisible(Finder finder) async {
          await tester.ensureVisible(finder);
          await tester.tap(finder);
          await tester.pumpAndSettle();
        }

        await tapVisible(find.text('Warranty & Replacement Claims'));
        await tester.pumpAndSettle();
        await tapVisible(find.text('Log Warranty Claim'));
        await tester.pumpAndSettle();
        await selectInvoice();
        await tester.tap(find.byType(DropdownButtonFormField<int>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Fixture Product').last);
        await tester.pumpAndSettle();
        expect(find.text('SERIAL-42'), findsOneWidget);
        expect(find.text('2 Years'), findsOneWidget);
        final amount = find.widgetWithText(TextFormField, 'Return amount (₹)');
        await tester.ensureVisible(amount);
        await tester.enterText(amount, '75.5');
        await submit();
        expect(find.text('Fixture claim rejected'), findsOneWidget);
        expect(find.text('75.5'), findsOneWidget);
        expect(find.text('CLAIM-FROM-API'), findsNothing);
        await submit();

        expect(submissions.single['return_type'], 'warranty');
        expect(submissions.single['invoice_number'], 'INV-FIXTURE-42');
        expect(submissions.single['serial_number'], 'SERIAL-42');
        expect(submissions.single['warranty_period'], '2 Years');
        expect(submissions.single['refund_amount'], 75.5);
        expect(
          DateTime.parse(submissions.single['return_date'] as String).isUtc,
          isTrue,
        );
        final claimItem = (submissions.single['items'] as List).single as Map;
        expect(claimItem['product_id'], 6);
        expect(claimItem['product_name'], 'Fixture Product');
        expect(claimItem['return_quantity'], 1);
        expect(claimItem['gst_percentage'], 18);
        expect(find.text('CLAIM-FROM-API'), findsOneWidget);

        await tapVisible(find.byTooltip('Refresh warranty claims'));
        await tester.pumpAndSettle();
        expect(find.text('CLAIM-FROM-API'), findsOneWidget);
        expect(find.text('EXCLUDED-PURCHASE'), findsNothing);
        expect(find.textContaining('2 Years'), findsOneWidget);

        await tapVisible(find.text('Sales Returns (Customers)'));
        await tester.pumpAndSettle();
        expect(find.text('CLAIM-FROM-API'), findsNothing);
        await tapVisible(find.text('Create Sales Return'));
        await tester.pumpAndSettle();
        await selectInvoice();
        await tester.tap(find.byType(CheckboxListTile));
        await tester.pumpAndSettle();
        await submit();

        expect(submissions, hasLength(2));
        expect(submissions.last['return_type'], 'sales');
        expect(submissions.last['invoice_id'], 42);
        expect(submissions.last['total_amount'], 118);
        expect(find.text('CREDIT-FROM-API'), findsOneWidget);
        expect(find.text('CLAIM-FROM-API'), findsNothing);
        expect(listQueries, containsAll(['warranty', 'sales']));
        expect(tester.takeException(), isNull);
      },
    );
  }

  test('return model uses the server quantity, tax, and serial fields', () {
    final record = SalesReturnModel.fromJson({
      'id': 4,
      'return_number': 'CLAIM-4',
      'return_type': 'warranty',
      'invoice_id': 'POS-9',
      'client_name': 'Fixture Customer',
      'refund_amount': '100',
      'status': 'Pending',
      'items': [
        {
          'product_id': '4',
          'product_name': 'Fixture Product',
          'serial_number': 'IMEI-9',
          'return_quantity': 2,
          'quantity': 5,
          'price': '34',
          'gst_percentage': '18',
          'total': '68',
        },
      ],
    });
    expect(record.isWarranty, isTrue);
    expect(record.invoiceNumber, 'POS-9');
    expect(record.totalAmount, 100);
    expect(record.productName, 'Fixture Product');
    expect(record.serialNumber, 'IMEI-9');
    expect(record.items.single.qty, 2);
    expect(record.items.single.gstRate, 18);
    expect(record.items.single.total, 68);
  });
}

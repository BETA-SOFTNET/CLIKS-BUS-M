import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:clicks_business_frontend/features/billing/providers/invoice_settings_provider.dart';
import 'package:clicks_business_frontend/features/billing/sales_invoice/providers/sales_invoice_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/sales_invoice/repositories/sales_invoice_repository.dart';
import 'package:clicks_business_frontend/features/billing/sales_invoice/services/sales_invoice_api_service.dart';
import 'package:clicks_business_frontend/widgets/modals/invoice_settings_modal.dart';

void main() {
  group('Invoice Settings & Next Number API Integration', () {
    test('fetchNextInvoiceNumber parses exact backend next-number response', () async {
      final repo = SalesInvoiceRepository(
        api: SalesInvoiceApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'jwt-token',
          client: MockClient((req) async {
            expect(req.method, 'GET');
            expect(req.url.path, '/api/v1/billing/next-number');
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'invoice_number': 'INV-000002',
                  'prefix': 'INV-',
                  'doc_type': 'INVOICE',
                },
                'message': 'Next invoice number fetched successfully',
              }),
              200,
            );
          }),
        ),
      );

      final nextNo = await repo.fetchNextInvoiceNumber(
        type: 'GST',
        prefix: 'INV-',
      );
      expect(nextNo, 'INV-000002');
    });

    test('InvoiceSettingsNotifier loads from GET /settings and saves via PATCH /settings', () async {
      Map<String, dynamic>? savedPatchBody;
      final repo = SalesInvoiceRepository(
        api: SalesInvoiceApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'jwt-token',
          client: MockClient((req) async {
            if (req.url.path == '/api/v1/settings' && req.method == 'GET') {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'configuration': {
                      'invoice_settings': {
                        'invoice_types': ['GST', 'Proforma Invoice'],
                        'invoice_statuses': ['Draft', 'Unpaid', 'Paid'],
                        'payment_modes': ['Cash', 'UPI', 'Bank'],
                        'terms_list': ['Due on Receipt', 'Net 15 Days'],
                        'units_list': ['Pcs', 'Box'],
                        'gst_rates': ['0%', '5%', '18%'],
                        'discount_types': ['Percentage'],
                      },
                    },
                  },
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/settings' && req.method == 'PATCH') {
              savedPatchBody = jsonDecode(req.body) as Map<String, dynamic>;
              return http.Response(
                jsonEncode({'success': true, 'data': savedPatchBody}),
                200,
              );
            }
            return http.Response(jsonEncode({'success': true, 'data': []}), 200);
          }),
        ),
      );

      final container = ProviderContainer(
        overrides: [salesInvoiceRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final notifier = container.read(invoiceSettingsProvider.notifier);
      await notifier.loadFromApi(force: true);

      var current = container.read(invoiceSettingsProvider);
      expect(current.invoiceTypes, ['GST', 'Proforma Invoice']);
      expect(current.unitsList, ['Pcs', 'Box']);
      expect(current.gstRates, ['0%', '5%', '18%']);

      await notifier.saveToApi(
        current.copyWith(unitsList: ['Pcs', 'Box', 'Kg']),
      );

      expect(savedPatchBody, isNotNull);
      expect(savedPatchBody!['units_list'], ['Pcs', 'Box', 'Kg']);
      expect(
        (savedPatchBody!['invoice_settings'] as Map)['units_list'],
        ['Pcs', 'Box', 'Kg'],
      );
      expect(
        container.read(invoiceSettingsProvider).unitsList,
        ['Pcs', 'Box', 'Kg'],
      );
    });

    testWidgets('InvoiceSettingsModal saves changes via PATCH /settings on Save Changes tap', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      bool patchCalled = false;
      final repo = SalesInvoiceRepository(
        api: SalesInvoiceApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'jwt-token',
          client: MockClient((req) async {
            if (req.url.path == '/api/v1/settings' && req.method == 'PATCH') {
              patchCalled = true;
              return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
            }
            return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
          }),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [salesInvoiceRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => showDialog(
                    context: context,
                    builder: (_) => const InvoiceSettingsModal(),
                  ),
                  child: const Text('Open Settings'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Settings'));
      await tester.pumpAndSettle();

      expect(find.text('Invoice Settings'), findsOneWidget);
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(patchCalled, isTrue);
      expect(find.text('Invoice Settings'), findsNothing);
    });
  });
}

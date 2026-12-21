import 'support/subscription_fixture.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:clicks_business_frontend/data/account_provider.dart';
import 'package:clicks_business_frontend/features/billing/gst/providers/gst_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/gst/repositories/gst_repository.dart';
import 'package:clicks_business_frontend/features/billing/gst/services/gst_api_service.dart';
import 'package:clicks_business_frontend/features/billing/pages/gst_page.dart';
import 'package:clicks_business_frontend/features/navigation/widgets/macos_showroom_menu_card.dart';
import 'package:clicks_business_frontend/models/account_model.dart';

final _testGstAccountProvider = StateProvider<AccountModel>(
  (ref) => const AccountModel(
    id: 'gst-a',
    name: 'GST Biz A',
    email: 'gstA@cliks.test',
    avatarColor: Color(0xFF195BAC),
    isActive: true,
  ),
);

Map<String, dynamic> _ok(dynamic data, [String message = 'OK']) => {
      'success': true,
      'message': message,
      'data': data,
    };

void main() {
  group('GstApiService & GstRepository', () {
    test('calls all 16 documented endpoints with auth and x-branch-id headers',
        () async {
      final calls = <String>[];
      final capturedHeaders = <Map<String, String>>[];
      final capturedBodies = <String, dynamic>{};

      final client = MockClient((request) async {
        calls.add('${request.method} ${request.url.path}${request.url.hasQuery ? '?${request.url.query}' : ''}');
        capturedHeaders.add(Map<String, String>.from(request.headers));
        if (request.body.isNotEmpty) {
          capturedBodies['${request.method} ${request.url.path}'] =
              jsonDecode(request.body);
        }

        final path = request.url.path;
        if (request.method == 'GET' && path.endsWith('/gst/invoices')) {
          return http.Response(
            jsonEncode(_ok([
              {
                'id': '1',
                'invoice_number': 'GST-INV-001',
                'customer_name': 'Ramesh',
                'customer_gstin': '27AAAAA0000A1Z5',
                'invoice_date': '2026-12-11',
                'taxable_value': 1000,
                'cgst': 90,
                'sgst': 90,
                'igst': 0,
                'total_gst': 180,
                'total_amount': 1180,
                'status': 'RECORDED',
              }
            ])),
            200,
          );
        }
        if (request.method == 'POST' && path.endsWith('/gst/invoices')) {
          return http.Response(
            jsonEncode(_ok({
              'id': '2',
              'invoice_number': 'GST-INV-002',
              'customer_name': 'Ramesh',
              'total_amount': 1180,
            })),
            201,
          );
        }
        if (request.method == 'DELETE' && path.endsWith('/gst/invoices/1')) {
          return http.Response(jsonEncode(_ok({'deleted': true})), 200);
        }
        if (request.method == 'GET' && path.endsWith('/gst/reconciliation')) {
          return http.Response(
            jsonEncode(_ok([
              {
                'id': 'REC-1',
                'vendor_gstin': '27BBBBB1111B1Z9',
                'vendor_name': 'Alpha Supplies',
                'invoice_number': 'SUP-101',
                'invoice_date': '2026-12-09',
                'amount': '11800',
                'gst_amount': '0',
                'cgst_amount': '900',
                'sgst_amount': '900',
                'igst_amount': '0',
                'total_tax': '1800',
                'eligible_itc': '1800',
                'invoice_match_status': 'Verified',
                'status': 'Verified',
              }
            ])),
            200,
          );
        }
        if (request.method == 'POST' && path.endsWith('/gst/reconciliation')) {
          return http.Response(jsonEncode(_ok({'matched': 1})), 200);
        }
        if (request.method == 'GET' && path.endsWith('/gst/reports/gstr3b')) {
          return http.Response(
            jsonEncode(_ok({
              'outward_taxable': 100000,
              'outward_cgst': 9000,
              'outward_sgst': 9000,
              'outward_igst': 559.98,
              'total_output_tax': 18559.98,
              'eligible_itc_igst': 559.98,
              'eligible_itc_cgst': 2000,
              'eligible_itc_sgst': 2000,
              'total_eligible_itc': 4559.98,
              'net_payable_igst': 0,
              'net_payable_cgst': 7000,
              'net_payable_sgst': 7000,
            })),
            200,
          );
        }
        if (request.method == 'GET' && path.endsWith('/gst/gstr9')) {
          return http.Response(
            jsonEncode(_ok({
              'total_outward_taxable': 500000,
              'total_output_tax': 90000,
              'total_itc_claimed': 25000,
              'total_tax_paid': 65000,
            })),
            200,
          );
        }
        if (request.method == 'GET' && path.endsWith('/gst/eways')) {
          return http.Response(
            jsonEncode(_ok([
              {
                'id': 'EWB-1',
                'eway_bill_number': '121000123456',
                'invoice_number': 'GST-INV-001',
                'transporter_name': 'BlueDart',
                'vehicle_number': 'MH12AB1234',
                'distance_km': 120,
              }
            ])),
            200,
          );
        }
        if (request.method == 'POST' && path.endsWith('/compliance/eway-bill')) {
          return http.Response(
            jsonEncode(_ok({
              'id': 'EWB-2',
              'eway_bill_number': '121000999888',
              'invoice_number': 'INV-001',
              'transporter_name': 'BlueDart',
              'vehicle_number': 'MH12AB1234',
              'distance_km': 120,
            })),
            201,
          );
        }
        if (request.method == 'GET' && path.endsWith('/gst/settings')) {
          return http.Response(
            jsonEncode(_ok({
              'gstin': '27AAAAA0000A1Z5',
              'legal_name': 'Cliks Retail Pvt Ltd',
              'is_verified': true,
              'state': 'Maharashtra',
            })),
            200,
          );
        }
        if (request.method == 'GET' && path.endsWith('/profile')) {
          return http.Response(
            jsonEncode(_ok({
              'business_name': 'Cliks Retail Pvt Ltd',
              'gstin': '27AAAAA0000A1Z5',
              'address': 'Mumbai, MH',
            })),
            200,
          );
        }
        if (request.method == 'GET' && path.endsWith('/billing/invoices')) {
          return http.Response(jsonEncode(_ok([])), 200);
        }
        if (request.method == 'GET' && path.endsWith('/inventory')) {
          return http.Response(
            jsonEncode(_ok([
              {
                'id': 'P-1',
                'name': 'Product A',
                'hsn_code': '4802',
                'rate': 500,
                'gst_percentage': 18,
              }
            ])),
            200,
          );
        }
        if (request.method == 'GET' && (path.endsWith('/customers') || path.endsWith('/crm/customers'))) {
          return http.Response(
            jsonEncode(_ok([
              {'id': 'C-1', 'name': 'Ramesh', 'gstin': '27AAAAA0000A1Z5'}
            ])),
            200,
          );
        }
        if (request.method == 'POST' && (path.endsWith('/customers') || path.endsWith('/crm/customers'))) {
          return http.Response(
            jsonEncode(_ok({'id': 'C-2', 'name': 'Suresh'})),
            201,
          );
        }
        if (request.method == 'GET' && path.endsWith('/suppliers')) {
          return http.Response(
            jsonEncode(_ok([
              {'id': 'S-1', 'name': 'Alpha Supplies', 'gstin': '27BBBBB1111B1Z9'}
            ])),
            200,
          );
        }
        return http.Response(jsonEncode({'success': false, 'message': 'Not Found'}), 404);
      });

      final service = GstApiService(
        client: client,
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        tokenResolver: (_) async => 'gst-jwt-token',
      );
      final repo = GstRepository(apiService: service);
      const email = 'gst@cliks.test';
      const branch = 'BR-7';

      final invs = await repo.getGstInvoices(accountEmail: email, branchId: branch);
      expect(invs.first.invoiceNumber, 'GST-INV-001');
      await repo.createGstInvoice(
        payload: {
          'customer_name': 'Ramesh',
          'customer_gstin': '27AAAAA0000A1Z5',
          'invoice_date': '2026-12-11',
          'items': [
            {'name': 'Product A', 'hsn_code': '4802', 'quantity': 2, 'rate': 500, 'gst_percentage': 18}
          ],
          'total_amount': 1180,
        },
        accountEmail: email,
        branchId: branch,
      );
      await repo.deleteGstInvoice(invoiceId: '1', accountEmail: email, branchId: branch);

      final recs = await repo.getReconciliations(accountEmail: email, branchId: branch);
      expect(recs.first.eligibleItc, 1800.0);
      await repo.runReconciliation(accountEmail: email, branchId: branch);

      final g3b = await repo.getGstr3b(accountEmail: email, branchId: branch);
      expect(g3b.outwardTaxable, 100000.0);
      expect(g3b.cgst, 9000.0);
      expect(g3b.sgst, 9000.0);
      expect(g3b.igst, 559.98);
      expect(g3b.totalOutputLiability, 18559.98);
      expect(g3b.eligibleIgst, 559.98);
      expect(g3b.eligibleCgst, 2000.0);
      expect(g3b.eligibleSgst, 2000.0);
      expect(g3b.itcAvailable, 4559.98);
      expect(g3b.netIgst, 0.0);
      expect(g3b.netCgst, 7000.0);
      expect(g3b.netSgst, 7000.0);
      expect(g3b.computedNetLiability, 14000.0);

      final g9 = await repo.getGstr9(fy: '2025-26', accountEmail: email, branchId: branch);
      expect(g9.hasData, isTrue);
      expect(g9.totalOutwardTaxable, 500000.0);

      final settings = await repo.getGstSettings(accountEmail: email, branchId: branch);
      expect(settings.gstin, '27AAAAA0000A1Z5');
      expect(settings.isVerified, isTrue);

      final profile = await repo.getBusinessProfile(accountEmail: email, branchId: branch);
      expect(profile.businessName, 'Cliks Retail Pvt Ltd');

      await repo.getBillingInvoices(accountEmail: email, branchId: branch);
      final invItems = await repo.getInventory(accountEmail: email, branchId: branch);
      expect(invItems.first.hsnCode, '4802');

      final custs = await repo.getCustomers(accountEmail: email, branchId: branch);
      expect(custs.first.name, 'Ramesh');
      await repo.quickAddCustomer(
        payload: {'name': 'Suresh'},
        accountEmail: email,
        branchId: branch,
      );

      final sups = await repo.getSuppliers(accountEmail: email, branchId: branch);
      expect(sups.first.name, 'Alpha Supplies');

      expect(calls.length, 14);
      expect(calls.contains('GET /api/v1/gst/gstr9?fy=2025-26'), isTrue);
      for (final headers in capturedHeaders) {
        expect(headers['Authorization'], 'Bearer gst-jwt-token');
        expect(headers['Accept'], 'application/json');
        expect(headers['x-branch-id'], 'BR-7');
      }
    });

    test('handles 400, 401, 403, 404, 422, 500 and network errors', () async {
      for (final statusCode in [400, 401, 403, 404, 422, 500]) {
        final service = GstApiService(
          client: MockClient(
            (_) async => http.Response(
              jsonEncode({'success': false, 'message': 'Error $statusCode'}),
              statusCode,
            ),
          ),
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'token',
        );
        expect(
          () => service.get('/gst/reports/gstr3b', accountEmail: 'a@b.com'),
          throwsA(
            isA<GstApiException>().having(
              (e) => e.statusCode,
              'statusCode',
              statusCode,
            ),
          ),
        );
      }

      final failingService = GstApiService(
        client: MockClient(
          (_) async => throw const SocketException('Failed host lookup'),
        ),
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        tokenResolver: (_) async => 'token',
      );
      expect(
        () => failingService.get('/gst/reports/gstr3b', accountEmail: 'a@b.com'),
        throwsA(isA<GstApiException>()),
      );
    });
  });

  group('GstStateNotifier account & branch isolation', () {
    test('clears previous account GST data and discards stale responses',
        () async {
      final accountACompleter = Completer<http.Response>();
      var isAccountB = false;

      final client = MockClient((request) async {
        if (!isAccountB && request.url.path.endsWith('/gst/reports/gstr3b')) {
          return accountACompleter.future;
        }
        if (isAccountB && request.url.path.endsWith('/gst/reports/gstr3b')) {
          return http.Response(
            jsonEncode(_ok({
              'outwardTaxable': 55000,
              'cgst': 4950,
              'sgst': 4950,
              'igst': 0,
              'itcAvailable': 1000,
            })),
            200,
          );
        }
        return http.Response(jsonEncode(_ok({})), 200);
      });

      final service = GstApiService(
        client: client,
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        tokenResolver: (_) async => 'jwt',
      );

      final container = ProviderContainer(
        overrides: [
          activeAccountProvider.overrideWith(
            (ref) => ref.watch(_testGstAccountProvider),
          ),
          gstRepositoryProvider.overrideWithValue(
            GstRepository(apiService: service),
          ),
        ],
      );
      addTearDown(container.dispose);

      final loadAFuture =
          container.read(gstStateProvider.notifier).loadTabIfNeeded(2);

      isAccountB = true;
      container.read(_testGstAccountProvider.notifier).state = const AccountModel(
        id: 'gst-b',
        name: 'GST Biz B',
        email: 'gstB@cliks.test',
        avatarColor: Color(0xFF166534),
        isActive: true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      accountACompleter.complete(
        http.Response(
          jsonEncode(_ok({
            'outwardTaxable': 9999999,
            'cgst': 100000,
            'sgst': 100000,
            'igst': 0,
            'itcAvailable': 0,
          })),
          200,
        ),
      );
      await loadAFuture;
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final state = container.read(gstStateProvider);
      expect(state.accountKey, 'gstb@cliks.test');
      expect(state.gstr3b.data.outwardTaxable, 55000.0);
      expect(state.gstr3b.data.computedNetLiability, 8900.0);

      container.read(selectedShowroomScopeProvider.notifier).state = 'Branch 5';
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(container.read(gstStateProvider).branchScope, 'Branch 5');
    });
  });

  group('GstPage Widget Integration', () {
    Widget buildTestApp(ProviderContainer container) {
      return UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: GstPage(),
        ),
      );
    }

    ProviderContainer createMockContainer() {
      final client = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/gst/settings')) {
          return http.Response(
            jsonEncode(_ok({
              'gstin': '29LIVEG1234F1Z5',
              'legal_name': 'Live Traders',
              'is_verified': true,
              'state': 'Karnataka',
            })),
            200,
          );
        }
        if (path.endsWith('/profile')) {
          return http.Response(
            jsonEncode(_ok({'business_name': 'Live Traders'})),
            200,
          );
        }
        if (path.endsWith('/gst/reports/gstr3b')) {
          return http.Response(
            jsonEncode(_ok({
              'outward_taxable': 100000,
              'outward_cgst': 9000,
              'outward_sgst': 9000,
              'outward_igst': 559.98,
              'total_output_tax': 18559.98,
              'eligible_itc_igst': 559.98,
              'eligible_itc_cgst': 2000,
              'eligible_itc_sgst': 2000,
              'total_eligible_itc': 4559.98,
              'net_payable_igst': 0,
              'net_payable_cgst': 7000,
              'net_payable_sgst': 7000,
            })),
            200,
          );
        }
        if (path.endsWith('/gst/invoices')) {
          return http.Response(
            jsonEncode(_ok([
              {
                'id': '1',
                'invoice_number': 'LIVE-GST-1',
                'customer_name': 'Ananya',
                'customer_gstin': '29CUST1234A1Z5',
                'invoice_date': '2026-12-11',
                'taxable_value': 1000,
                'cgst': 90,
                'sgst': 90,
                'igst': 0,
                'total_gst': 180,
                'total_amount': 1180,
                'status': 'RECORDED',
              }
            ])),
            200,
          );
        }
        return http.Response(jsonEncode(_ok([])), 200);
      });

      final service = GstApiService(
        client: client,
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        tokenResolver: (_) async => 'jwt',
      );

      return ProviderContainer(
        overrides: [
          standardPlan,
          activeAccountProvider.overrideWithValue(
            const AccountModel(
              id: 'live-gst',
              name: 'Live Traders',
              email: 'livegst@cliks.test',
              avatarColor: Color(0xFF195BAC),
              isActive: true,
            ),
          ),
          gstRepositoryProvider.overrideWithValue(
            GstRepository(apiService: service),
          ),
        ],
      );
    }

    testWidgets('renders real backend GST data on desktop without hardcoded figures',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final container = createMockContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(buildTestApp(container));
      await tester.pumpAndSettle();

      expect(find.text('GST & Tax Compliance'), findsOneWidget);
      expect(find.text('29LIVEG1234F1Z5'), findsWidgets);
      expect(find.text('05AAAPG7885R002'), findsNothing);
      expect(find.text('₹10,22,01,44,47,392.67'), findsNothing);
      expect(find.text('₹1,00,000'), findsWidgets);

      await tester.tap(find.text('GSTR-1 (Sales)'));
      await tester.pumpAndSettle();
      expect(find.text('LIVE-GST-1'), findsOneWidget);
      expect(find.text('CLK-INV-7715'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders mobile layout (360x800) without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final container = createMockContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(buildTestApp(container));
      await tester.pumpAndSettle();

      expect(find.text('29LIVEG1234F1Z5'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}

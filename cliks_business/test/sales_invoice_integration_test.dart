import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:clicks_business_frontend/data/account_provider.dart';
import 'package:clicks_business_frontend/models/account_model.dart';
import 'package:clicks_business_frontend/features/billing/pages/billing_page.dart';
import 'package:clicks_business_frontend/features/billing/pages/new_invoice_page.dart';
import 'package:clicks_business_frontend/features/billing/sales_invoice/models/sales_invoice_models.dart';
import 'package:clicks_business_frontend/features/billing/sales_invoice/providers/sales_invoice_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/sales_invoice/repositories/sales_invoice_repository.dart';
import 'package:clicks_business_frontend/features/billing/sales_invoice/services/sales_invoice_api_service.dart';

import 'support/subscription_fixture.dart';

void main() {
  group('SalesInvoiceRepository & API Contracts', () {
    test('fetchAllInvoices paginates across pages, sends branch/auth headers, and computes deduplicated KPIs', () async {
      final seenRequests = <Uri>[];
      final seenBranchHeaders = <String?>[];
      final client = MockClient((req) async {
        seenRequests.add(req.url);
        seenBranchHeaders.add(req.headers['x-branch-id']);
        expect(req.headers['Authorization'], 'Bearer jwt-inv-1');

        final page = req.url.queryParameters['page'] ?? '1';
        if (page == '1') {
          return http.Response(
            json.encode({
              'success': true,
              'meta': {'total': 2},
              'data': [
                {
                  'id': 502,
                  'invoice_number': 'INV-00502',
                  'customer_id': 12,
                  'customer_name': 'Rama Traders',
                  'customer_gstin': '33AABCU9603R1ZM',
                  'invoice_date': '2026-12-13',
                  'due_date': '2026-12-20',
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
        return http.Response(
          json.encode({
            'success': true,
            'meta': {'total': 2},
            'data': [
              {
                'id': 503,
                'invoice_number': 'POS-00503',
                'customer_id': 12,
                'customer_name': 'Rama Traders',
                'source': 'pos',
                'invoice_date': '2026-12-13',
                'due_date': '2026-12-13',
                'subtotal': 500,
                'tax_total': 90,
                'grand_total': 590,
                'amount_paid': 590,
                'balance_due': 0,
                'status': 'paid',
              }
            ],
          }),
          200,
        );
      });

      final repo = SalesInvoiceRepository(
        api: SalesInvoiceApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'jwt-inv-1',
        ),
      );

      final res = await repo.fetchAllInvoices(
        accountEmail: 'biz@example.com',
        branchId: '1',
        limit: 1,
      );

      expect(res.invoices, hasLength(2));
      expect(seenRequests.first.queryParameters['branch_id'], '1');
      expect(seenBranchHeaders.every((b) => b == '1'), isTrue);
      expect(res.invoices[0].isPos, isFalse);
      expect(res.invoices[1].isPos, isTrue);

      final kpis = InvoiceDashboardKpis.fromInvoices(res.invoices);
      expect(kpis.totalInvoiced, 1770.0);
      expect(kpis.paidRevenue, 1090.0);
      expect(kpis.outstandingBalance, 680.0);
      // Same customer_id 12 across both invoices -> 1 distinct active client
      expect(kpis.activeClientsCount, 1);

      final csv = buildInvoicesCsv(res.invoices);
      expect(csv, contains('INV-00502'));
      expect(csv, contains('POS-00503'));
      expect(csv, contains('Rama Traders'));
    });

    test('executes next-number, create, update, delete, payments, returns, IRN, EWB & delivery challan', () async {
      final calls = <String>[];
      final client = MockClient((req) async {
        calls.add('${req.method} ${req.url.path}');
        if (req.method == 'GET' && req.url.path == '/api/v1/billing/next-number') {
          return http.Response(
            json.encode({
              'success': true,
              'data': {'next_number': 'INV-00504'},
            }),
            200,
          );
        }
        if (req.method == 'POST' && req.url.path == '/api/v1/billing/invoices') {
          return http.Response(
            json.encode({
              'success': true,
              'data': {
                'id': 504,
                'invoice_number': 'INV-00504',
                'grand_total': 1180,
                'status': 'paid',
              },
            }),
            201,
          );
        }
        if (req.method == 'PUT' && req.url.path == '/api/v1/billing/invoices/504') {
          return http.Response(
            json.encode({
              'success': true,
              'data': {
                'id': 504,
                'invoice_number': 'INV-00504',
                'grand_total': 1180,
                'status': 'partial',
              },
            }),
            200,
          );
        }
        if (req.method == 'GET' &&
            req.url.path == '/api/v1/billing/invoices/504/payments') {
          return http.Response(
            json.encode({
              'success': true,
              'data': [
                {
                  'id': 1,
                  'amount': 500,
                  'payment_mode': 'Cash',
                  'payment_date': '2026-12-13',
                }
              ],
            }),
            200,
          );
        }
        if (req.method == 'POST' &&
            req.url.path == '/api/v1/billing/invoices/504/payments') {
          return http.Response(
            json.encode({
              'success': true,
              'data': {
                'id': 2,
                'invoice_id': 504,
                'amount': 680,
                'balance_due': 0,
              },
            }),
            200,
          );
        }
        if (req.method == 'GET' && req.url.path == '/api/v1/returns') {
          return http.Response(
            json.encode({
              'success': true,
              'data': [
                {
                  'id': 10,
                  'return_number': 'CN-0010',
                  'customer_name': 'Rama Traders',
                  'total_amount': 118,
                  'type': 'sales',
                  'status': 'pending',
                },
                {
                  'id': 11,
                  'return_number': 'PR-0011',
                  'customer_name': 'Vendor X',
                  'total_amount': 200,
                  'type': 'purchase',
                  'status': 'completed',
                },
              ],
            }),
            200,
          );
        }
        if (req.method == 'POST' && req.url.path == '/api/v1/returns') {
          return http.Response(
            json.encode({
              'success': true,
              'data': {
                'id': 12,
                'return_number': 'CN-0012',
                'total_amount': 118,
              },
            }),
            201,
          );
        }
        if (req.method == 'POST' &&
            req.url.path == '/api/v1/compliance/einvoice/generate') {
          return http.Response(
            json.encode({
              'success': true,
              'data': {
                'irn': 'a1b2c3d4e5f6',
                'ack_no': '11223344',
                'ack_date': '2026-12-13',
                'qr_code': 'IRN:a1b2c3d4e5f6',
              },
            }),
            200,
          );
        }
        if (req.method == 'POST' &&
            req.url.path == '/api/v1/compliance/eway-bill/generate') {
          return http.Response(
            json.encode({
              'success': true,
              'data': {
                'eway_bill_no': '341000123456',
                'valid_upto': '2026-12-14 23:59:00',
              },
            }),
            200,
          );
        }
        if (req.method == 'POST' &&
            req.url.path == '/api/v1/compliance/delivery-challans') {
          return http.Response(
            json.encode({
              'success': true,
              'data': {
                'id': 1,
                'challan_no': 'DC-001',
                'status': 'draft',
              },
            }),
            201,
          );
        }
        if (req.method == 'DELETE' && req.url.path == '/api/v1/billing/invoices/504') {
          return http.Response(
            json.encode({'success': true, 'message': 'Invoice deleted'}),
            200,
          );
        }
        return http.Response(json.encode({'success': false}), 404);
      });

      final repo = SalesInvoiceRepository(
        api: SalesInvoiceApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          client: client,
          tokenResolver: (_) async => 'jwt',
        ),
      );

      final nextNo = await repo.fetchNextInvoiceNumber();
      expect(nextNo, 'INV-00504');

      final created = await repo.createInvoice(
        invoice: SalesInvoiceModel(
          id: '',
          invoiceNumber: nextNo,
          customerId: '12',
          customerName: 'Rama Traders',
          status: 'paid',
          subtotal: 1000,
          taxTotal: 180,
          grandTotal: 1180,
          amountPaid: 1180,
          balanceDue: 0,
          items: [
            SalesInvoiceItemModel.calculated(
              productId: '45',
              name: 'Water Can 20L',
              qty: 10,
              rate: 100,
              gstRate: 18,
            ),
          ],
        ),
      );
      expect(created.id, '504');

      final updated = await repo.updateInvoice(invoice: created);
      expect(updated.status, 'partial');

      final pays = await repo.fetchInvoicePayments(invoiceId: '504');
      expect(pays.single.amount, 500.0);

      final addRes = await repo.addInvoicePayment(
        invoiceId: '504',
        amount: 680,
        paymentMode: 'UPI',
        paymentDate: '2026-12-13',
      );
      expect(addRes['balance_due'], 0);

      final returns = await repo.fetchSalesReturns();
      expect(returns, hasLength(1));
      expect(returns.single.returnNumber, 'CN-0010');

      final createdRet = await repo.createSalesReturn(
        invoiceId: '504',
        customerId: '12',
        customerName: 'Rama Traders',
        returnDate: '2026-12-13',
        reason: 'Damaged',
        totalAmount: 118,
        items: const [
          SalesReturnItemModel(
            productId: '45',
            qty: 1,
            rate: 100,
            gstRate: 18,
            total: 118,
          ),
        ],
      );
      expect(createdRet.returnNumber, 'CN-0012');

      final einv = await repo.generateEInvoice(invoice: created);
      expect(einv.irn, 'a1b2c3d4e5f6');
      expect(einv.ackNo, '11223344');

      final ewb = await repo.generateEWayBill(
        invoice: created,
        transporterId: '33AA123',
        carrierName: 'Carrier',
        vehicleNo: 'TN01AB1234',
        distanceKm: 45,
        transportMode: 'Road',
        routeLabel: 'Chennai',
      );
      expect(ewb.ewayBillNo, '341000123456');

      final challan = await repo.createDeliveryChallan(
        challanNo: 'DC-001',
        customerId: '12',
        customerName: 'Rama Traders',
        challanDate: '2026-12-13',
        vehicleNo: 'TN01AB1234',
        items: const [
          {'product_id': 45, 'qty': 10},
        ],
      );
      expect(challan.challanNo, 'DC-001');

      await repo.deleteInvoice(invoiceId: '504');
      expect(calls, contains('DELETE /api/v1/billing/invoices/504'));
    });
  });

  group('GST Tax-Exclusive / Tax-Inclusive & Intra/Inter-State Math', () {
    test('computes exclusive CGST+SGST, inter-state IGST, and tax-inclusive splits accurately', () {
      final exIntra = computeInvoiceLineTax(
        qty: 10,
        rate: 100,
        gstRate: 18,
      );
      expect(exIntra.taxableValue, 1000.0);
      expect(exIntra.cgst, 90.0);
      expect(exIntra.sgst, 90.0);
      expect(exIntra.igst, 0.0);
      expect(exIntra.total, 1180.0);

      final exInter = computeInvoiceLineTax(
        qty: 10,
        rate: 100,
        gstRate: 18,
        isInterState: true,
      );
      expect(exInter.cgst, 0.0);
      expect(exInter.sgst, 0.0);
      expect(exInter.igst, 180.0);
      expect(exInter.total, 1180.0);

      final incl = computeInvoiceLineTax(
        qty: 1,
        rate: 1180,
        gstRate: 18,
        isTaxInclusive: true,
      );
      expect(incl.taxableValue, 1000.0);
      expect(incl.gstAmount, 180.0);
      expect(incl.total, 1180.0);

      final hugeFormatted = formatIndianCurrency(1e33);
      expect(hugeFormatted.contains('e'), isFalse);
      expect(hugeFormatted.startsWith('₹1,00,00,00,'), isTrue);
    });
  });

  group('Account Isolation & Duplicate Compliance Guards', () {
    test('account switch clears stale invoices and drops delayed Account A responses', () async {
      final firstCompleter = Completer<http.Response>();
      var callNo = 0;

      final repo = SalesInvoiceRepository(
        api: SalesInvoiceApiService(
          tokenResolver: (_) async => 'jwt',
          client: MockClient((req) async {
            callNo++;
            if (req.url.path == '/api/v1/billing/invoices') {
              if (callNo == 1) return firstCompleter.future;
              return http.Response(
                json.encode({
                  'success': true,
                  'meta': {'total': 1},
                  'data': [
                    {
                      'id': 99,
                      'invoice_number': 'INV-ACCT2',
                      'customer_name': 'Account 2 Client',
                      'subtotal': 200,
                      'tax_total': 36,
                      'grand_total': 236,
                      'amount_paid': 0,
                      'balance_due': 236,
                      'status': 'unpaid',
                    }
                  ],
                }),
                200,
              );
            }
            return http.Response(json.encode({'success': true, 'data': []}), 200);
          }),
        ),
      );

      final testAccount = StateProvider<AccountModel>(
        (ref) => const AccountModel(
          id: 'a1',
          name: 'Account 1',
          email: 'a1@example.com',
          avatarColor: Color(0xFF166534),
          isActive: true,
        ),
      );

      final container = ProviderContainer(
        overrides: [
          activeAccountProvider.overrideWith((ref) => ref.watch(testAccount)),
          salesInvoiceRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);

      container.read(salesInvoiceStateProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      container.read(testAccount.notifier).state = const AccountModel(
        id: 'a2',
        name: 'Account 2',
        email: 'a2@example.com',
        avatarColor: Color(0xFF2563EB),
        isActive: true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      firstCompleter.complete(
        http.Response(
          json.encode({
            'success': true,
            'meta': {'total': 1},
            'data': [
              {
                'id': 1,
                'invoice_number': 'INV-STALE-A1',
                'customer_name': 'Stale Account 1',
                'subtotal': 100,
                'tax_total': 18,
                'grand_total': 118,
                'amount_paid': 0,
                'balance_due': 118,
                'status': 'unpaid',
              }
            ],
          }),
          200,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final state = container.read(salesInvoiceStateProvider);
      expect(state.accountKey, 'a2@example.com');
      expect(state.invoices.any((i) => i.invoiceNumber == 'INV-STALE-A1'), isFalse);
      expect(state.invoices.any((i) => i.invoiceNumber == 'INV-ACCT2'), isTrue);
    });

    test('blocks duplicate IRN generation when IRN already exists', () async {
      final repo = SalesInvoiceRepository(
        api: SalesInvoiceApiService(
          tokenResolver: (_) async => 'jwt',
          client: MockClient(
            (_) async => http.Response(json.encode({'success': true, 'data': []}), 200),
          ),
        ),
      );
      final container = ProviderContainer(
        overrides: [salesInvoiceRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final notifier = container.read(salesInvoiceStateProvider.notifier);
      const alreadyIrn = SalesInvoiceModel(
        id: '503',
        invoiceNumber: 'INV-503',
        customerName: 'Rama',
        status: 'paid',
        subtotal: 1000,
        taxTotal: 180,
        grandTotal: 1180,
        irn: 'EXISTING-IRN-123',
      );
      await expectLater(
        notifier.generateEInvoice(alreadyIrn),
        throwsA(
          isA<SalesInvoiceApiException>()
              .having((e) => e.errorCode, 'code', 'DUPLICATE_IRN'),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
  });

  group('BillingPage & NewInvoicePage UI Rendering (Desktop & Mobile)', () {
    SalesInvoiceRepository buildUiMockRepo() {
      return SalesInvoiceRepository(
        api: SalesInvoiceApiService(
          baseUrl: 'https://api.cliksbusiness.com/api/v1',
          tokenResolver: (_) async => 'jwt-ui',
          client: MockClient((req) async {
            if (req.url.path == '/api/v1/billing/invoices') {
              return http.Response(
                json.encode({
                  'success': true,
                  'meta': {'total': 1},
                  'data': [
                    {
                      'id': 502,
                      'invoice_number': 'INV-00502',
                      'customer_id': 12,
                      'customer_name': 'Rama Traders',
                      'customer_gstin': '33AABCU9603R1ZM',
                      'invoice_date': '2026-12-13',
                      'due_date': '2026-12-20',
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
            if (req.url.path == '/api/v1/settings') {
              return http.Response(
                '{"success":true,"data":{"invoicePrefix":"STORE"}}',
                200,
              );
            }
            if (req.url.path == '/api/v1/billing/next-number') {
              expect(req.url.queryParameters['prefix'], 'STORE');
              return http.Response(
                json.encode({
                  'success': true,
                  'data': {'next_number': 'STORE-00999'},
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/billing/invoices/502/payments') {
              return http.Response(
                json.encode({
                  'success': true,
                  'data': [
                    {
                      'id': 1,
                      'amount': 500,
                      'payment_mode': 'UPI',
                      'payment_date': '2026-12-13',
                    }
                  ],
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/returns') {
              return http.Response(
                json.encode({
                  'success': true,
                  'data': [
                    {
                      'id': 10,
                      'return_number': 'CN-0010',
                      'customer_name': 'Rama Traders',
                      'invoice_number': 'INV-00502',
                      'return_date': '2026-12-13',
                      'total_amount': 118,
                      'status': 'pending',
                      'warehouse_name': 'Main Godown',
                      'reason': 'Transit damage',
                      'type': 'sales',
                    }
                  ],
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/profile') {
              return http.Response(
                json.encode({
                  'success': true,
                  'data': {
                    'business_name': 'Cliks Retail Co',
                    'gstin': '33AAACB1234C1Z5',
                    'city': 'Chennai',
                    'state': '33 - Tamil Nadu',
                    'pincode': '600001',
                  },
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/settings') {
              return http.Response(
                json.encode({
                  'success': true,
                  'data': {'invoice_template': 'premium_corporate'},
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/warehouses') {
              return http.Response(
                json.encode({
                  'success': true,
                  'data': [
                    {'id': 1, 'name': 'Main Godown', 'code': 'WH-MAIN-01', 'city': 'Chennai'},
                  ],
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/staffing/employees') {
              return http.Response(
                json.encode({
                  'success': true,
                  'data': [
                    {'id': 7, 'name': 'Arun Kumar', 'role': 'Driver'},
                  ],
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/customers' || req.url.path == '/api/v1/crm/customers') {
              return http.Response(
                json.encode({
                  'success': true,
                  'data': [
                    {
                      'id': 12,
                      'name': 'Rama Traders',
                      'email': 'rama@traders.in',
                      'gstin': '33AABCU9603R1ZM',
                    }
                  ],
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/products') {
              return http.Response(
                json.encode({
                  'success': true,
                  'data': [
                    {
                      'id': 45,
                      'name': 'Water Can 20L',
                      'hsn_code': '2201',
                      'selling_price': 100,
                      'gst_rate': 18,
                    }
                  ],
                }),
                200,
              );
            }
            return http.Response(json.encode({'success': true, 'data': {}}), 200);
          }),
        ),
      );
    }

    testWidgets('BillingPage renders live KPIs, invoices, returns, payments & compliance tabs on Desktop (1440x900)', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            salesInvoiceRepositoryProvider.overrideWithValue(buildUiMockRepo()),
            standardPlan,
          ],
          child: const MaterialApp(home: BillingPage()),
        ),
      );
      await tester.pumpAndSettle();

      // Zero hardcoded values
      expect(find.text('POS-239759'), findsNothing);
      expect(find.text('₹10,259.7 Cr'), findsNothing);
      // Real API values rendered
      expect(find.text('INV-00502'), findsOneWidget);
      expect(find.text('Rama Traders'), findsOneWidget);
      expect(find.text('₹1,180'), findsWidgets);

      // Open Invoice Templates modal via Templates button & verify 11 layouts + live signatory
      await tester.tap(find.text('Templates'));
      await tester.pumpAndSettle();
      expect(find.text('Choose Invoice Template'), findsOneWidget);
      expect(find.text('Premium Corporate'), findsOneWidget);
      expect(find.text('Bold Amethyst'), findsOneWidget);
      expect(find.text('Emerald Eco-Mint'), findsOneWidget);
      expect(find.text('Executive Standard'), findsOneWidget);
      expect(find.text('Modern Pro'), findsOneWidget);
      expect(find.text('Master Box Grid'), findsOneWidget);
      expect(find.text('AMOUNT IN WORDS'), findsOneWidget);
      expect(find.text('AUTHORIZED SIGNATORY'), findsOneWidget);
      expect(find.text('FOR CLIKS RETAIL CO'), findsOneWidget);
      expect(find.text('RAVIKUMARLAPTOP'), findsNothing);
      await tester.tap(find.text('Bold Amethyst'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Set as Active Template'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Active invoice template set to Bold Amethyst'), findsOneWidget);

      // Open Payments Dialog via History icon
      await tester.tap(find.byIcon(LucideIcons.history).first);
      await tester.pumpAndSettle();
      expect(find.textContaining('Payments — INV-00502'), findsOneWidget);
      expect(find.textContaining('UPI • 2026-12-13'), findsOneWidget);
      await tester.tap(find.byIcon(LucideIcons.x).last);
      await tester.pumpAndSettle();

      // Open Sales Returns tab (7-column table + Assigned warehouse + View Details)
      await tester.tap(find.text('Sales Returns (Customers)'));
      await tester.pumpAndSettle();
      expect(find.text('RETURN REF #'), findsOneWidget);
      expect(find.text('CUSTOMER / CLIENT'), findsOneWidget);
      expect(find.text('ORIGINAL INVOICE'), findsOneWidget);
      expect(find.text('RETURN DATE'), findsOneWidget);
      expect(find.text('ACTIONS'), findsOneWidget);
      expect(find.text('CN-0010'), findsOneWidget);
      expect(find.text('Assigned: Main Godown'), findsOneWidget);
      await tester.tap(find.text('View Details').first);
      await tester.pumpAndSettle();
      expect(find.text('Credit Note & Customer Return Details'), findsOneWidget);
      expect(find.text('Transit damage'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      // Open Delivery Challan tab & Dispatch Challan 4-section modal
      await tester.tap(find.text('DELIVERY CHALLAN'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dispatch Shipment'));
      await tester.pumpAndSettle();
      expect(find.text('Dispatch Shipment & Issue Challan'), findsOneWidget);
      expect(find.text('📌 1. LINK SALES INVOICE & BASIC DETAILS'), findsOneWidget);
      expect(find.text('📍 2. SHIPPING ADDRESS & RECEIVER'), findsOneWidget);
      expect(find.text('📦 3. PACKING & CHALLAN SPECS'), findsOneWidget);
      expect(find.text('🚚 4. FLEET & COURIER ASSIGNMENT'), findsOneWidget);
      expect(find.text('Generate Challan & Dispatch Shipment'), findsOneWidget);
      expect(find.text('Aman Deep'), findsNothing);
      await tester.tap(find.byIcon(LucideIcons.x).last);
      await tester.pumpAndSettle();

      // Open e-Way Bill tab & Create Government e-Way Bill modal
      await tester.tap(find.text('e-Way Bill'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dispatch New Bill'));
      await tester.pumpAndSettle();
      expect(find.text('Create Government e-Way Bill'), findsOneWidget);
      expect(find.text('CONSIGNOR / SENDER (FROM)'), findsOneWidget);
      expect(find.textContaining('Cliks Retail Co'), findsOneWidget);
      expect(find.text('GSTIN: 33AAACB1234C1Z5'), findsOneWidget);
      expect(find.text('AUTO-FILL FROM SALES INVOICE (OPTIONAL)'), findsOneWidget);
      expect(find.text('GOODS DETAILS (MANUAL ENTRY)'), findsOneWidget);
      expect(find.text('Generate Official e-Way Bill'), findsOneWidget);
      expect(find.text('Welton Consignor'), findsNothing);
      expect(find.text('05AAAPG7885R002'), findsNothing);
      await tester.tap(find.byIcon(LucideIcons.x).last);
      await tester.pumpAndSettle();
    });

    testWidgets('NewInvoicePage fetches next number and removes hardcoded Cash Customer defaults', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            salesInvoiceRepositoryProvider.overrideWithValue(buildUiMockRepo()),
            standardPlan,
          ],
          child: const MaterialApp(home: NewInvoicePage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Cash Customer'), findsNothing);
      expect(find.text('INV-918366'), findsNothing);
      expect(find.text('PO-12345'), findsNothing);
      expect(find.text('STORE-00999'), findsWidgets);
    });

    testWidgets('BillingPage renders on 360px Mobile without overflow across all 6 tabs and modals', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            salesInvoiceRepositoryProvider.overrideWithValue(buildUiMockRepo()),
            standardPlan,
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: const BillingPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('INV-00502'), findsOneWidget);

      for (final label in [
        'Sales Returns (Customers)',
        'Warranty & Replacement Claims',
        'DELIVERY CHALLAN',
        'e-Invoice',
        'e-Way Bill',
      ]) {
        final tab = find.text(label);
        await tester.ensureVisible(tab);
        await tester.tap(tab);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      // Verify e-Way Bill dialog on 360px mobile
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -350));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Dispatch New Bill'));
      await tester.tap(find.text('Dispatch New Bill'));
      await tester.pumpAndSettle();
      expect(find.text('Create Government e-Way Bill'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byIcon(LucideIcons.x).last);
      await tester.pumpAndSettle();

      // Verify Templates modal on 360px mobile
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, 600));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Templates'));
      await tester.pumpAndSettle();
      expect(find.text('Choose Invoice Template'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

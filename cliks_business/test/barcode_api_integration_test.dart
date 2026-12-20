import 'dart:async';
import 'dart:convert';

import 'package:clicks_business_frontend/features/billing/barcode/models/barcode_models.dart';
import 'package:clicks_business_frontend/features/billing/barcode/providers/barcode_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/barcode/services/barcode_api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('BarcodeApiService - Products, Backfill & Headers', () {
    test('GET /products?limit=500 and POST /products/backfill-barcodes send required headers and parse responses',
        () async {
      final recorded = <({String method, Uri uri, Map<String, String> headers, String body})>[];

      final client = MockClient((request) async {
        recorded.add((
          method: request.method,
          uri: request.url,
          headers: request.headers,
          body: request.body,
        ));

        if (request.method == 'GET' && request.url.path.endsWith('/products')) {
          expect(request.url.queryParameters['limit'], '500');
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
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
              ],
            }),
            200,
            headers: {
              'etag': 'W/"prod-etag-1"',
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }

        if (request.method == 'POST' &&
            request.url.path.endsWith('/products/backfill-barcodes')) {
          expect(jsonDecode(request.body), <String, dynamic>{});
          return http.Response(
            jsonEncode({'success': true, 'updated_count': 25}),
            200,
          );
        }

        return http.Response('Not found', 404);
      });

      final api = BarcodeApiService(
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        client: client,
        tokenResolver: (_) async => 'jwt-barcode-token',
      );

      final res = await api.getProducts(
        accountEmail: 'owner@biz.com',
        branchId: 'branch-7',
      );
      expect(res.products, hasLength(2));
      expect(res.products[0].id, '45');
      expect(res.products[0].name, 'Water Can 20L');
      expect(res.products[0].sku, 'WC-20L');
      expect(res.products[0].barcode, '8901234567890');
      expect(res.products[0].sellingPrice, 100.0);
      expect(res.products[0].mrp, 110.0);
      expect(res.products[0].hasAssignedBarcode, isTrue);
      expect(res.products[1].hasAssignedBarcode, isFalse);

      final backfill = await api.backfillMissingBarcodes(
        accountEmail: 'owner@biz.com',
        branchId: 'branch-7',
      );
      expect(backfill.updatedCount, 25);

      expect(recorded, hasLength(2));
      for (final req in recorded) {
        expect(req.headers['Authorization'], 'Bearer jwt-barcode-token');
        expect(req.headers['Content-Type'], 'application/json');
        expect(req.headers['Accept'], 'application/json');
        expect(req.headers['x-branch-id'], 'branch-7');
      }
    });

    test('omits x-branch-id when branchId is null or All Showrooms', () async {
      final seenHeaders = <Map<String, String>>[];
      final client = MockClient((request) async {
        seenHeaders.add(request.headers);
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final api = BarcodeApiService(
        client: client,
        tokenResolver: (_) async => 'tok',
      );

      await api.getProducts(accountEmail: 'a@b.com', branchId: null);
      await api.getProducts(accountEmail: 'a@b.com', branchId: 'All Showrooms');
      await api.getProducts(accountEmail: 'a@b.com', branchId: 'br-1');

      expect(seenHeaders[0].containsKey('x-branch-id'), isFalse);
      expect(seenHeaders[1].containsKey('x-branch-id'), isFalse);
      expect(seenHeaders[2]['x-branch-id'], 'br-1');
    });
  });

  group('HTTP 304 Not Modified handling & Account/Branch Isolation', () {
    test('reuses account+branch cached response on 304 and isolates across accounts/branches',
        () async {
      var callNum = 0;
      final client = MockClient((request) async {
        callNum++;
        // Call 1: Account A, Branch 1 -> 200 with ETag
        if (callNum == 1) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {'id': 1, 'name': 'AcctA Product', 'sku': 'A-1', 'barcode': '111'}
              ],
            }),
            200,
            headers: {'etag': 'W/"acct-a"'},
          );
        }
        // Call 2: Same Account A, Branch 1 -> 304 Not Modified (empty body)
        if (callNum == 2) {
          expect(request.headers['If-None-Match'], 'W/"acct-a"');
          return http.Response('', 304);
        }
        // Call 3: Account B, Branch 1 -> browser returns 304 unexpectedly (no cache for B!)
        if (callNum == 3) {
          expect(request.headers.containsKey('If-None-Match'), isFalse);
          return http.Response('', 304);
        }
        // Call 4: Unconditional refetch for Account B -> 200 with Account B data
        expect(request.headers['Cache-Control'], contains('no-cache'));
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {'id': 2, 'name': 'AcctB Product', 'sku': 'B-1', 'barcode': '222'}
            ],
          }),
          200,
        );
      });

      final api = BarcodeApiService(
        client: client,
        tokenResolver: (_) async => 'tok',
      );

      final resA1 = await api.getProducts(
        accountEmail: 'acctA@biz.com',
        branchId: 'br-1',
      );
      expect(resA1.fromCache304, isFalse);
      expect(resA1.products.single.name, 'AcctA Product');

      final resA2 = await api.getProducts(
        accountEmail: 'acctA@biz.com',
        branchId: 'br-1',
      );
      expect(resA2.fromCache304, isTrue);
      expect(resA2.products.single.name, 'AcctA Product');

      // Switching to Account B must NOT reuse Account A's cache on 304; it refetches once!
      final resB = await api.getProducts(
        accountEmail: 'acctB@biz.com',
        branchId: 'br-1',
      );
      expect(resB.fromCache304, isFalse);
      expect(resB.products.single.name, 'AcctB Product');
      expect(callNum, 4);
    });

    test('prevents infinite 304 retry loop when server repeatedly returns 304 without cache',
        () async {
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        return http.Response('', 304);
      });

      final api = BarcodeApiService(
        client: client,
        tokenResolver: (_) async => 'tok',
      );

      await expectLater(
        api.getProducts(accountEmail: 'acct@biz.com', branchId: 'br-1'),
        throwsA(
          isA<BarcodeApiException>().having((e) => e.statusCode, 'statusCode', 304),
        ),
      );
      expect(calls, 2); // initial + 1 unconditional retry
    });
  });

  group('BarcodeStateNotifier isolation & backfill guard', () {
    test('discards stale in-flight responses after resetForContext', () async {
      final acctACompleter = Completer<http.Response>();
      var callCount = 0;

      final client = MockClient((request) async {
        callCount++;
        if (callCount == 1) {
          return acctACompleter.future;
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {'id': 99, 'name': 'Branch B Item', 'sku': 'BB-99', 'barcode': '999'}
            ],
          }),
          200,
        );
      });

      final api = BarcodeApiService(
        client: client,
        tokenResolver: (_) async => 'tok',
      );
      final notifier = BarcodeStateNotifier(
        api: api,
        accountKey: 'acctA@biz.com',
        branchScope: 'branch-A',
      );

      final futureA = notifier.loadProducts();
      notifier.resetForContext(
        accountKey: 'acctB@biz.com',
        branchScope: 'branch-B',
      );
      expect(notifier.state.products, isEmpty);

      await notifier.loadProducts();
      expect(notifier.state.products.map((p) => p.name), ['Branch B Item']);

      acctACompleter.complete(
        http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {'id': 1, 'name': 'Stale Branch A Item', 'sku': 'AA-1'}
            ],
          }),
          200,
        ),
      );
      await futureA;

      expect(notifier.state.products.map((p) => p.name), ['Branch B Item']);
    });
  });

  group('Pagination limit detection', () {
    test('flags hasMore when 500 items or total > returned', () {
      final api = BarcodeApiService(
        client: MockClient((_) async => http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {'id': 1, 'name': 'Item 1', 'sku': 'SKU-1'}
                ],
                'pagination': {'total': 620},
              }),
              200,
            )),
        tokenResolver: (_) async => 'tok',
      );

      expect(
        api.getProducts(),
        completion(
          isA<BarcodeProductsPageResult>()
              .having((r) => r.hasMore, 'hasMore', isTrue)
              .having((r) => r.totalCount, 'totalCount', 620),
        ),
      );
    });
  });
}

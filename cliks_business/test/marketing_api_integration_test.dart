import 'dart:async';
import 'dart:convert';

import 'package:clicks_business_frontend/features/billing/marketing/models/marketing_models.dart';
import 'package:clicks_business_frontend/features/billing/marketing/providers/marketing_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/marketing/services/marketing_api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('MarketingApiService - 17 endpoints & headers', () {
    test('all 17 documented endpoints send required headers and parse responses',
        () async {
      final recorded = <({String method, String path, Map<String, String> headers, Map<String, dynamic>? body})>[];

      final client = MockClient((request) async {
        Map<String, dynamic>? body;
        if (request.body.isNotEmpty) {
          body = jsonDecode(request.body) as Map<String, dynamic>;
        }
        recorded.add((
          method: request.method,
          path: request.url.path,
          headers: request.headers,
          body: body,
        ));

        final path = request.url.path;
        if (request.method == 'GET' && path.endsWith('/marketing/campaigns')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 'camp-1',
                  'name': 'Diwali Promo',
                  'channel': 'EMAIL',
                  'subject': 'Big Diwali Sale',
                  'body': 'Save 20%',
                  'target_audience': 'ALL_CUSTOMERS',
                  'status': 'DRAFT',
                  'sent_count': 0,
                  'delivered_count': 0,
                }
              ],
            }),
            200,
          );
        }
        if (request.method == 'POST' && path.endsWith('/marketing/campaigns')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': 'camp-2',
                'name': body?['name'],
                'channel': 'EMAIL',
                'subject': body?['subject'],
                'body': body?['body'],
                'target_audience': body?['target_audience'],
                'status': 'DRAFT',
              },
            }),
            201,
          );
        }
        if (request.method == 'PUT' && path.endsWith('/marketing/campaigns/camp-2')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': 'camp-2',
                'name': body?['name'] ?? 'Updated',
                'channel': 'EMAIL',
                'subject': 'Updated Subject',
                'body': 'Updated Body',
                'target_audience': 'VIP_CUSTOMERS',
                'status': 'DRAFT',
              },
            }),
            200,
          );
        }
        if (request.method == 'POST' &&
            path.endsWith('/marketing/campaigns/camp-2/launch')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'sent_count': 24, 'status': 'SENT'},
            }),
            200,
          );
        }
        if (request.method == 'DELETE' &&
            path.endsWith('/marketing/campaigns/camp-2')) {
          return http.Response(jsonEncode({'success': true}), 200);
        }

        if (request.method == 'GET' && path.endsWith('/marketing/templates')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 'tpl-1',
                  'name': 'Welcome',
                  'channel': 'EMAIL',
                  'subject': 'Welcome!',
                  'body': 'Hello {name}',
                }
              ],
            }),
            200,
          );
        }
        if (request.method == 'POST' && path.endsWith('/marketing/templates')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': 'tpl-2',
                'name': body?['name'],
                'channel': 'EMAIL',
                'subject': body?['subject'],
                'body': body?['body'],
              },
            }),
            201,
          );
        }
        if (request.method == 'PUT' && path.endsWith('/marketing/templates/tpl-2')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': 'tpl-2',
                'name': body?['name'],
                'channel': 'EMAIL',
                'subject': body?['subject'],
                'body': body?['body'],
              },
            }),
            200,
          );
        }
        if (request.method == 'DELETE' &&
            path.endsWith('/marketing/templates/tpl-2')) {
          return http.Response(jsonEncode({'success': true}), 200);
        }

        if (request.method == 'GET' && path.endsWith('/marketing/automations')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 'aut-1',
                  'name': 'Birthday Wish',
                  'trigger_event': 'CUSTOMER_BIRTHDAY',
                  'channel': 'EMAIL',
                  'is_active': true,
                  'sent_count': 12,
                }
              ],
            }),
            200,
          );
        }
        if (request.method == 'POST' && path.endsWith('/marketing/automations')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': 'aut-2',
                'name': body?['name'],
                'trigger_event': body?['trigger_event'],
                'channel': 'EMAIL',
                'is_active': true,
              },
            }),
            201,
          );
        }
        if (request.method == 'PUT' &&
            path.endsWith('/marketing/automations/aut-2')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': 'aut-2',
                'name': body?['name'],
                'trigger_event': 'INVOICE_CREATED',
                'channel': 'EMAIL',
                'is_active': true,
              },
            }),
            200,
          );
        }
        if (request.method == 'PATCH' &&
            path.endsWith('/marketing/automations/aut-2/toggle')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'id': 'aut-2', 'is_active': false},
            }),
            200,
          );
        }
        if (request.method == 'POST' &&
            path.endsWith('/marketing/automations/aut-2/trigger')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'triggered': 5},
            }),
            200,
          );
        }
        if (request.method == 'DELETE' &&
            path.endsWith('/marketing/automations/aut-2')) {
          return http.Response(jsonEncode({'success': true}), 200);
        }

        if (request.method == 'GET' &&
            path.endsWith('/marketing/roi-analytics')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'total_spent': 500,
                'revenue_generated': 2000,
                'roi_percent': 300,
                'total_delivered': 40,
                'total_conversions': 5,
                'campaigns': [
                  {
                    'id': 'camp-1',
                    'name': 'Diwali Promo',
                    'sent': 40,
                    'delivered': 40,
                    'cost': 500,
                    'revenue': 2000,
                    'roi_percent': 300,
                    'conversions': 5,
                  }
                ],
              },
            }),
            200,
          );
        }

        if (request.method == 'POST' && path.endsWith('/mail/bulk-send')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'sent': 2, 'failed': 0},
            }),
            200,
          );
        }

        return http.Response('Not found', 404);
      });

      final api = MarketingApiService(
        baseUrl: 'https://api.cliksbusiness.com/api/v1',
        client: client,
        tokenResolver: (_) async => 'jwt-test-token',
      );

      final campaigns = await api.getCampaigns(
        accountEmail: 'owner@biz.com',
        branchId: 'branch-99',
      );
      expect(campaigns, hasLength(1));
      expect(campaigns.first.name, 'Diwali Promo');

      final createdCamp = await api.createCampaign(
        {
          'name': 'Launch Sale',
          'channel': 'EMAIL',
          'subject': 'Hello',
          'body': 'World',
          'target_audience': 'ALL_CUSTOMERS',
        },
        accountEmail: 'owner@biz.com',
        branchId: 'branch-99',
      );
      expect(createdCamp.id, 'camp-2');

      final updatedCamp = await api.updateCampaign(
        'camp-2',
        {'name': 'Launch Sale v2'},
        branchId: 'branch-99',
      );
      expect(updatedCamp.name, 'Launch Sale v2');

      final launchRes = await api.launchCampaign('camp-2', branchId: 'branch-99');
      expect(launchRes['sent_count'], 24);
      await api.deleteCampaign('camp-2', branchId: 'branch-99');

      final templates = await api.getTemplates(branchId: 'branch-99');
      expect(templates, hasLength(1));
      final createdTpl = await api.createTemplate(
        {'name': 'T2', 'channel': 'EMAIL', 'subject': 'S2', 'body': 'B2'},
        branchId: 'branch-99',
      );
      expect(createdTpl.id, 'tpl-2');
      await api.updateTemplate('tpl-2', {'name': 'T2b'}, branchId: 'branch-99');
      await api.deleteTemplate('tpl-2', branchId: 'branch-99');

      final automations = await api.getAutomations(branchId: 'branch-99');
      expect(automations, hasLength(1));
      final createdAut = await api.createAutomation(
        {'name': 'A2', 'trigger_event': 'INVOICE_CREATED', 'channel': 'EMAIL'},
        branchId: 'branch-99',
      );
      expect(createdAut.id, 'aut-2');
      await api.updateAutomation('aut-2', {'name': 'A2b'}, branchId: 'branch-99');
      final toggleRes = await api.toggleAutomation('aut-2', branchId: 'branch-99');
      expect(toggleRes['is_active'], false);
      final trigRes = await api.triggerAutomation('aut-2', branchId: 'branch-99');
      expect(trigRes['triggered'], 5);
      await api.deleteAutomation('aut-2', branchId: 'branch-99');

      final roi = await api.getROIAnalytics(branchId: 'branch-99');
      expect(roi.totalSpent, 500);
      expect(roi.revenueGenerated, 2000);
      expect(roi.effectiveRoiPercent, 300);
      expect(roi.effectiveConversionRate, 12.5);

      final bulk = await api.sendBulkEmail(
        {
          'recipients': ['a@example.com', 'b@example.com'],
          'subject': 'Hello',
          'body': 'Body',
        },
        branchId: 'branch-99',
      );
      expect(bulk.sent, 2);

      // Verify all 17 requests carried required headers
      expect(recorded, hasLength(17));
      for (final req in recorded) {
        expect(req.headers['Authorization'], 'Bearer jwt-test-token');
        expect(req.headers['Content-Type'], 'application/json');
        expect(req.headers['Accept'], 'application/json');
        expect(req.headers['x-branch-id'], 'branch-99');
      }
    });

    test('omits x-branch-id when branchId is null or All Showrooms', () async {
      final seenHeaders = <Map<String, String>>[];
      final client = MockClient((request) async {
        seenHeaders.add(request.headers);
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final api = MarketingApiService(
        client: client,
        tokenResolver: (_) async => 'tok',
      );

      await api.getCampaigns(branchId: null);
      await api.getCampaigns(branchId: 'All Showrooms');
      await api.getCampaigns(branchId: 'br-1');

      expect(seenHeaders[0].containsKey('x-branch-id'), isFalse);
      expect(seenHeaders[1].containsKey('x-branch-id'), isFalse);
      expect(seenHeaders[2]['x-branch-id'], 'br-1');
    });

    test('throws MarketingApiException on HTTP error and 401 when unauthenticated',
        () async {
      final apiNoToken = MarketingApiService(
        client: MockClient((request) async {
          if (!request.headers.containsKey('Authorization')) {
            return http.Response(
              jsonEncode({'success': false, 'message': 'Unauthorized'}),
              401,
            );
          }
          return http.Response('{}', 200);
        }),
        tokenResolver: (_) async => null,
      );
      await expectLater(
        apiNoToken.getCampaigns(),
        throwsA(
          isA<MarketingApiException>()
              .having((e) => e.statusCode, 'statusCode', 401),
        ),
      );

      final apiError = MarketingApiService(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({'success': false, 'message': 'Forbidden branch'}),
            403,
          ),
        ),
        tokenResolver: (_) async => 'tok',
      );
      await expectLater(
        apiError.getCampaigns(branchId: 'br-2'),
        throwsA(
          isA<MarketingApiException>()
              .having((e) => e.statusCode, 'statusCode', 403)
              .having((e) => e.message, 'message', 'Forbidden branch'),
        ),
      );
    });
  });

  group('MarketingRoiAnalyticsModel safety', () {
    test('handles zero spend without NaN or Infinity', () {
      final model = MarketingRoiAnalyticsModel.fromJson({
        'total_spent': 0,
        'revenue_generated': 1500,
      });
      expect(model.effectiveRoiPercent, 0.0);
      expect(model.effectiveRoiPercent!.isFinite, isTrue);
      expect(model.effectiveConversionRate, isNull);
    });
  });

  group('MarketingStateNotifier account & branch isolation', () {
    test('discards stale in-flight responses after resetForContext', () async {
      final acctACompleter = Completer<http.Response>();
      var callCount = 0;

      final client = MockClient((request) async {
        callCount++;
        if (callCount <= 4) {
          // Account A delayed response
          return acctACompleter.future;
        }
        // Account B fast response
        if (request.url.path.endsWith('/marketing/campaigns')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {'id': 'b-1', 'name': 'Account B Campaign', 'status': 'SENT'}
              ],
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/marketing/roi-analytics')) {
          return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final api = MarketingApiService(
        client: client,
        tokenResolver: (_) async => 'tok',
      );
      final notifier = MarketingStateNotifier(
        api: api,
        accountKey: 'acctA@biz.com',
        branchScope: 'branch-A',
      );

      // Start loading Account A
      final loadAFuture = notifier.loadAll();

      // Switch to Account B before Account A resolves
      notifier.resetForContext(
        accountKey: 'acctB@biz.com',
        branchScope: 'branch-B',
      );
      expect(notifier.state.accountKey, 'acctB@biz.com');
      expect(notifier.state.campaigns.data, isEmpty);

      await notifier.loadAll();
      expect(notifier.state.campaigns.data.map((c) => c.name),
          ['Account B Campaign']);

      // Now resolve Account A's stale responses; Account B state must stay intact
      acctACompleter.complete(
        http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {'id': 'a-1', 'name': 'Stale Account A Campaign', 'status': 'SENT'}
            ],
          }),
          200,
        ),
      );
      await loadAFuture;

      expect(notifier.state.accountKey, 'acctB@biz.com');
      expect(notifier.state.campaigns.data.map((c) => c.name),
          ['Account B Campaign']);
    });
  });
}

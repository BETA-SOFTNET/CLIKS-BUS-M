import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'support/subscription_fixture.dart';
import 'dart:convert';

import 'package:clicks_business_frontend/data/account_provider.dart';
import 'package:clicks_business_frontend/models/account_model.dart';
import 'package:clicks_business_frontend/features/billing/marketing/providers/marketing_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/marketing/services/marketing_api_service.dart';
import 'package:clicks_business_frontend/features/billing/pages/marketing_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _FakeMarketingBackend {
  final List<Map<String, dynamic>> campaigns = [
    {
      'id': 58,
      'campaign_name': 'Monsoon Offer',
      'campaign_type': 'Email',
      'campaign_status': 'Draft',
      'target_audience': 'All Customers',
      'total_recipients': 11,
      'message_title': 'Monsoon Discounts Inside',
      'message_content': 'Enjoy 20% off!',
      'sent_count': 0,
      'delivered_count': 0,
      'opened_count': 0,
      'clicked_count': 0,
      'conversion_count': 0,
      'roi_percentage': 0,
      'lead_conversion_rate': 0,
      'campaign_cost': 100.0,
      'attributed_revenue': 0.0,
    },
    {
      'id': 59,
      'campaign_name': 'Summer Clearance',
      'campaign_type': 'Email',
      'campaign_status': 'Sent',
      'target_audience': 'VIP Customers',
      'total_recipients': 25,
      'message_title': 'Summer Clearance Sale',
      'message_content': 'Up to 40% off!',
      'sent_count': 25,
      'delivered_count': 24,
      'opened_count': 18,
      'clicked_count': 6,
      'conversion_count': 3,
      'roi_percentage': 500,
      'lead_conversion_rate': 12.5,
      'campaign_cost': 200.0,
      'attributed_revenue': 1200.0,
    },
  ];

  final List<Map<String, dynamic>> templates = [];

  final List<Map<String, dynamic>> automations = [
    {
      'id': 'aut-1',
      'name': 'Birthday Wish',
      'trigger_event': 'CUSTOMER_BIRTHDAY',
      'channel': 'EMAIL',
      'template_id': 'tpl-1',
      'is_active': true,
      'sent_count': 10,
    },
  ];

  bool forceError = false;
  int _seq = 10;

  MarketingApiService createApi() {
    final client = MockClient((request) async {
      if (forceError) {
        return http.Response(
          jsonEncode({'success': false, 'message': 'Backend unavailable'}),
          500,
        );
      }

      final path = request.url.path;
      final method = request.method;
      final body = request.body.isNotEmpty
          ? jsonDecode(request.body) as Map<String, dynamic>
          : <String, dynamic>{};

      if (method == 'GET' && path.endsWith('/marketing')) {
        return http.Response(
          jsonEncode({'success': true, 'data': campaigns}),
          200,
        );
      }
      if (method == 'POST' && path.endsWith('/marketing/campaigns')) {
        final created = {
          'id': ++_seq,
          'campaign_name': body['name'] ?? 'Untitled',
          'campaign_type': body['channel'] ?? 'Email',
          'message_title': body['subject'] ?? '',
          'message_content': body['body'] ?? '',
          'target_audience': body['target_audience'] ?? 'All Customers',
          'campaign_status': 'Draft',
          'total_recipients': 0,
          'sent_count': 0,
          'delivered_count': 0,
          'conversion_count': 0,
          'roi_percentage': 0,
        };
        campaigns.insert(0, created);
        return http.Response(
          jsonEncode({'success': true, 'data': created}),
          201,
        );
      }
      if (method == 'POST' && path.endsWith('/launch')) {
        final id = path.split('/')[path.split('/').length - 2];
        for (final c in campaigns) {
          if (c['id'].toString() == id) {
            c['campaign_status'] = 'Sent';
            c['sent_count'] = 15;
            c['delivered_count'] = 15;
          }
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {'sent_count': 15, 'status': 'SENT'}
          }),
          200,
        );
      }
      if (method == 'DELETE' && path.contains('/marketing/campaigns/')) {
        final id = path.split('/').last;
        campaigns.removeWhere((c) => c['id'] == id);
        return http.Response(jsonEncode({'success': true}), 200);
      }

      if (method == 'GET' && path.endsWith('/marketing/templates')) {
        return http.Response(
          jsonEncode({'success': true, 'data': templates}),
          200,
        );
      }
      if (method == 'POST' && path.endsWith('/marketing/templates')) {
        final created = {
          'id': 'tpl-${++_seq}',
          'name': body['name'] ?? 'Template',
          'channel': body['channel'] ?? 'EMAIL',
          'subject': body['subject'] ?? '',
          'body': body['body'] ?? '',
        };
        templates.insert(0, created);
        return http.Response(
          jsonEncode({'success': true, 'data': created}),
          201,
        );
      }

      if (method == 'GET' && path.endsWith('/marketing/automations')) {
        return http.Response(
          jsonEncode({'success': true, 'data': automations}),
          200,
        );
      }
      if (method == 'POST' && path.endsWith('/marketing/automations')) {
        final created = {
          'id': 'aut-${++_seq}',
          'event_name': body['event_name'] ?? body['name'] ?? 'Trigger',
          'trigger_event': body['trigger_event'] ?? 'customer_birthday',
          'channel': body['channel'] ?? 'Email',
          'timing_delay': body['timing_delay'] ?? 'Instant (09:00 AM)',
          'scheduled_time': body['scheduled_time'] ?? '09:00 AM',
          'subject': body['subject'] ?? '',
          'message_body': body['message_body'] ?? '',
          'status': body['status'] ?? 'active',
          'is_active': (body['status'] ?? 'active') == 'active',
          'sent_count': 0,
          'conversion_count': 0,
        };
        automations.insert(0, created);
        return http.Response(
          jsonEncode({'success': true, 'data': created}),
          201,
        );
      }
      if (method == 'PATCH' && path.endsWith('/toggle')) {
        final id = path.split('/')[path.split('/').length - 2];
        for (final a in automations) {
          if (a['id'] == id) {
            a['is_active'] = !(a['is_active'] as bool);
          }
        }
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
      }
      if (method == 'POST' && path.endsWith('/trigger')) {
        final id = path.split('/')[path.split('/').length - 2];
        for (final a in automations) {
          if (a['id'] == id) {
            a['sent_count'] = (a['sent_count'] as int) + 3;
          }
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {'triggered': 3}
          }),
          200,
        );
      }

      if (method == 'GET' && path.endsWith('/marketing/roi-analytics')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'bulkMarketing': {
                'openRate': '104%',
                'revenue': 6.993006993007891e+31,
                'revenueFormatted': '₹6,99,30,06,99,30,07,89,10,00,00,00,00,00,00,000',
                'cost': 250,
                'costFormatted': '₹250',
                'roi': '2.7972027972031563e+31%',
                'sentCount': 33,
                'conversions': 10,
              },
              'transactional': {
                'openRate': '85%',
                'revenue': 1.0000000000001285e+33,
                'revenueFormatted': '₹1,00,00,00,00,00,00,12,85,00,00,00,00,00,00,00,000',
                'cost': 36,
                'costFormatted': '₹36',
                'roi': '2.7777777777781343e+33%',
                'sentCount': '143',
              },
              'autoFlows': {
                'openRate': '76%',
                'revenue': 2.195804195804478e+33,
                'revenueFormatted': '₹2,19,58,04,19,58,04,47,80,00,00,00,00,00,00,00,000',
                'cost': 139,
                'costFormatted': '₹139',
                'roi': '1.5797152487802e+33%',
                'sentCount': 397,
                'conversions': 314,
              },
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }

      if (method == 'POST' && path.endsWith('/mail/bulk-send')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {'sent': (body['recipients'] as List?)?.length ?? 0},
          }),
          200,
        );
      }

      return http.Response(jsonEncode({'success': true, 'data': []}), 200);
    });

    return MarketingApiService(
      client: client,
      tokenResolver: (_) async => 'test-jwt-token',
    );
  }
}

Widget _wrapPage(Size size, MarketingApiService api) {
  return ProviderScope(
    overrides: [
      standardPlan,
      activeAccountProvider.overrideWithValue(
        const AccountModel(
          id: 'mkt-test',
          name: 'Marketing Test',
          email: 'mkt@cliks.test',
          avatarColor: Color(0xFF195BAC),
          isActive: true,
        ),
      ),
      marketingApiServiceProvider.overrideWithValue(api),
    ],
    child: MediaQuery(
      data: MediaQueryData(size: size),
      child: const MaterialApp(
        home: MarketingPage(),
      ),
    ),
  );
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  testWidgets(
      'MarketingPage renders cleanly with zero overflow across desktop, tablet, and mobile viewports',
      (tester) async {
    final errors = <FlutterErrorDetails>[];
    final prevOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      errors.add(details);
      prevOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = prevOnError);

    final backend = _FakeMarketingBackend();
    final api = backend.createApi();

    for (final size in const [
      Size(1920, 1080),
      Size(1440, 900),
      Size(1366, 768),
      Size(1280, 720),
      Size(1024, 768),
      Size(768, 1024),
      Size(430, 932),
      Size(390, 844),
      Size(360, 800),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(_wrapPage(size, api));
      await tester.pumpAndSettle();

      if (size.width >= 800) {
        expect(find.text('Email Campaigns & Engagement'), findsOneWidget);
      }
      expect(find.text('Monsoon Offer'), findsOneWidget);
      expect(
        errors.where((e) => e.toString().contains('overflowed')),
        isEmpty,
        reason: 'Unexpected overflow at $size',
      );
    }
  });

  testWidgets('MarketingPage shows empty and error states cleanly with Retry',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final backend = _FakeMarketingBackend()..forceError = true;
    final api = backend.createApi();

    await tester.pumpWidget(_wrapPage(const Size(1366, 768), api));
    await tester.pumpAndSettle();

    expect(find.text('Backend unavailable'), findsWidgets);
    expect(find.text('Retry'), findsWidgets);

    // Recover and return empty data
    backend.forceError = false;
    backend.campaigns.clear();
    await tester.tap(find.text('Retry').first);
    await tester.pumpAndSettle();

    expect(find.text('No Campaigns Found'), findsOneWidget);
  });

  testWidgets(
      'MarketingPage end-to-end API flows: Campaigns, Templates, Automations, ROI, Bulk Email',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final backend = _FakeMarketingBackend();
    final api = backend.createApi();

    await tester.pumpWidget(_wrapPage(const Size(1366, 768), api));
    await tester.pumpAndSettle();

    // 1. Campaigns loaded from API
    expect(find.text('Monsoon Offer'), findsOneWidget);
    expect(find.text('Summer Clearance'), findsOneWidget);

    // Launch draft campaign
    await tester.tap(find.text('Launch').first);
    await tester.pumpAndSettle();
    expect(find.text('Launch Campaign?'), findsOneWidget);
    await tester.tap(find.text('Launch Campaign'));
    await tester.pumpAndSettle();
    expect(find.textContaining('launched'), findsOneWidget);

    // Open Details dialog
    await tester.tap(find.text('Details').first);
    await tester.pumpAndSettle();
    expect(find.text('Close Details Panel'), findsOneWidget);
    await tester.tap(find.text('Close Details Panel'));
    await tester.pumpAndSettle();

    // Create new Campaign via Compose dialog
    await tester.tap(find.text('Create Email Campaign'));
    await tester.pumpAndSettle();
    expect(find.text('Compose Email Campaign'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Diwali Mega Blast',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'Big Diwali Savings',
    );
    await tester.enterText(
      find.byType(TextFormField).at(2),
      'Flat 25% off this Diwali.',
    );
    await tester.tap(find.text('Save Campaign as Draft'));
    await tester.pumpAndSettle();
    expect(find.text('Diwali Mega Blast'), findsOneWidget);

    // 2. Message Templates tab + Verified templates + Create Custom Template
    await tester.tap(find.text('Message Templates'));
    await tester.pumpAndSettle();
    expect(find.text('Festival Discount Newsletter'), findsOneWidget);
    expect(find.text('Abandoned Cart Recovery'), findsOneWidget);
    expect(find.text('Product Launch Newsletter'), findsOneWidget);
    expect(find.text('Birthday Gift Email'), findsOneWidget);
    expect(find.text('Quick Feedback Survey'), findsOneWidget);
    expect(find.text('All (5)'), findsOneWidget);
    expect(find.text('⭐ Custom (0)'), findsOneWidget);
    expect(find.text('Verified (5)'), findsOneWidget);

    await tester.tap(find.text('Use This Template').first);
    await tester.pumpAndSettle();
    expect(find.text('Compose Email Campaign'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create Custom Template'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Flash Sale');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      '24-Hour Flash Sale!',
    );
    await tester.enterText(
      find.byType(TextFormField).at(2),
      'Hi {name}, grab 30% OFF today!',
    );
    await tester.tap(find.text('Save Template'));
    await tester.pumpAndSettle();
    expect(find.text('Flash Sale'), findsOneWidget);

    // 3. Trigger Automations tab + Run Trigger + Configure New Trigger
    await tester.tap(find.text('Trigger Automations'));
    await tester.pumpAndSettle();
    expect(find.text('Birthday Wish'), findsOneWidget);

    await tester.tap(find.text('Run Trigger').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Sent: 13'), findsOneWidget);

    await tester.tap(find.text('Configure New Trigger'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).first,
      'VIP Welcome Bonus',
    );
    await tester.enterText(
      find.byType(TextFormField).at(2),
      'Hi {name}, enjoy your VIP bonus!',
    );
    await tester.tap(find.text('Save & Activate Trigger'));
    await tester.pumpAndSettle();
    expect(find.text('VIP Welcome Bonus'), findsOneWidget);

    // 4. Advanced ROI Reports tab (triggers GET /marketing/roi-analytics)
    await tester.tap(find.text('Advanced ROI Reports'));
    await tester.pumpAndSettle();
    expect(find.text('Email Category Campaign ROI Analysis'), findsOneWidget);
    expect(find.text('Bulk Marketing Emails'), findsOneWidget);
    expect(find.text('Transactional Emails'), findsOneWidget);
    expect(find.text('Trigger & Auto-Flows'), findsOneWidget);
    expect(find.text('104% Open'), findsOneWidget);
    expect(find.text('85% Open'), findsOneWidget);
    expect(find.text('76% Open'), findsOneWidget);
    expect(find.text('Campaign Performance Comparison'), findsOneWidget);
    expect(find.text('Summer Clearance'), findsOneWidget);

    // 5. Bulk Email Dispatch
    await tester.tap(find.text('Bulk Email'));
    await tester.pumpAndSettle();
    expect(find.text('Send Bulk Email'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'a@example.com, b@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'Hello All');
    await tester.enterText(find.byType(TextFormField).at(2), 'Update notice');
    await tester.tap(find.text('Send Bulk Email').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('2'), findsWidgets);
  });
}

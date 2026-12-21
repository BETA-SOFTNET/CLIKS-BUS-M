import 'dart:convert';

import 'package:clicks_business_frontend/data/account_provider.dart';
import 'package:clicks_business_frontend/features/billing/pages/billing_page.dart';
import 'package:clicks_business_frontend/features/billing/sales_invoice/providers/sales_invoice_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/sales_invoice/services/sales_invoice_api_service.dart';
import 'package:clicks_business_frontend/features/navigation/widgets/macos_showroom_menu_card.dart';
import 'package:clicks_business_frontend/models/account_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/subscription_fixture.dart';

void main() {
  for (final width in [1200.0, 360.0]) {
    testWidgets(
      'Drivers tab loads, registers, and refreshes the selected branch at ${width}px',
      (tester) async {
        tester.view.physicalSize = Size(width, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const endpoint = '/api/v1/compliance/drivers';
        final driverRequests = <String>[];
        final roster = <Map<String, dynamic>>[];
        var rejectFirstRegistration = true;
        final service = SalesInvoiceApiService(
          tokenResolver: (account) async {
            expect(account, 'delivery@example.test');
            return 'driver-test-token';
          },
          client: MockClient((request) async {
            if (request.url.path != endpoint) {
              return http.Response('{"success":true,"data":[]}', 200);
            }
            driverRequests.add(request.method);
            expect(
              request.headers['authorization'],
              'Bearer driver-test-token',
            );
            expect(request.headers['x-branch-id'], 'BR-2');
            if (request.method == 'GET') {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': roster,
                  'drivers': roster,
                }),
                200,
              );
            }
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body, {
              'name': 'Test Driver',
              'vehicle_number': 'TEST-42',
              'vehicle': 'TEST-42',
              'vehicle_type': 'Delivery Van',
              'mobile': '9000000000',
              'status': 'Available',
            });
            if (rejectFirstRegistration) {
              rejectFirstRegistration = false;
              return http.Response(
                '{"success":false,"message":"Driver registration rejected"}',
                422,
              );
            }

            final saved = {...body, 'id': 42, 'name': 'Saved Test Driver'};
            roster.add(saved);
            return http.Response(
              jsonEncode({'success': true, 'data': saved}),
              201,
            );
          }),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              standardPlan,
              activeAccountProvider.overrideWithValue(
                const AccountModel(
                  id: 'delivery',
                  name: 'Delivery Test',
                  email: 'delivery@example.test',
                  avatarColor: Colors.green,
                  isActive: true,
                ),
              ),
              selectedShowroomScopeProvider.overrideWith((_) => 'BR-2'),
              salesInvoiceApiServiceProvider.overrideWithValue(service),
            ],
            child: const MaterialApp(home: BillingPage()),
          ),
        );
        await tester.pumpAndSettle();

        Future<void> tapText(String text) async {
          final target = find.text(text);
          await tester.ensureVisible(target);
          await tester.tap(target);
          await tester.pumpAndSettle();
        }

        await tapText('DELIVERY CHALLAN');
        expect(driverRequests, isEmpty);
        await tapText('Delivery Staff & Driver Performance');
        expect(driverRequests, ['GET']);
        expect(find.text('No Delivery Drivers Added Yet'), findsOneWidget);

        await tapText('Add Driver');
        final fields = find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(TextField),
        );
        await tester.enterText(fields.at(0), 'Test Driver');
        await tester.enterText(fields.at(1), 'TEST-42');
        await tester.enterText(fields.at(2), '9000000000');
        await tapText('Register Driver');
        expect(find.text('Driver registration rejected'), findsOneWidget);
        expect(find.text('Test Driver'), findsOneWidget);
        expect(driverRequests, ['GET', 'POST']);

        await tapText('Register Driver');
        expect(driverRequests, ['GET', 'POST', 'POST', 'GET']);
        expect(find.text('Saved Test Driver'), findsOneWidget);
        expect(find.textContaining('TEST-42'), findsOneWidget);
        expect(find.text('No Delivery Drivers Added Yet'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}

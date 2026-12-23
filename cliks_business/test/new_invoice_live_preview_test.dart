import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:clicks_business_frontend/features/billing/pages/new_invoice_page.dart';
import 'package:clicks_business_frontend/features/billing/sales_invoice/providers/sales_invoice_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/sales_invoice/repositories/sales_invoice_repository.dart';
import 'package:clicks_business_frontend/features/billing/sales_invoice/services/sales_invoice_api_service.dart';

import 'support/subscription_fixture.dart';

SalesInvoiceRepository _mockRepo() {
  return SalesInvoiceRepository(
    api: SalesInvoiceApiService(
      baseUrl: 'https://api.cliksbusiness.com/api/v1',
      tokenResolver: (_) async => 'jwt-ui',
      client: MockClient((req) async {
        if (req.url.path.endsWith('/next-number')) {
          return http.Response(
            json.encode({'success': true, 'data': {'next_number': 'INV-000002'}}),
            200,
          );
        }
        return http.Response(
          json.encode({'success': true, 'data': []}),
          200,
        );
      }),
    ),
  );
}

void main() {
  group('NewInvoicePage - Live Preview Mode', () {
    testWidgets(
      'Mobile (390x844): Live Preview Mode opens at bottom, scrolls into view, and hides cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              salesInvoiceRepositoryProvider.overrideWithValue(_mockRepo()),
              standardPlan,
            ],
            child: const MaterialApp(home: NewInvoicePage()),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Live Preview Mode'), findsOneWidget);
        expect(find.text('REAL-TIME GENERATION DISPLAY'), findsNothing);

        // Tap Live Preview Mode
        await tester.tap(find.text('Live Preview Mode'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Hide Real-time Preview'), findsOneWidget);
        expect(find.text('REAL-TIME GENERATION DISPLAY'), findsOneWidget);
        expect(find.text('Back to Form'), findsOneWidget);

        // Tap Back to Form scrolls back to top
        await tester.ensureVisible(find.text('Back to Form'));
        await tester.tap(find.text('Back to Form'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Tap Hide Real-time Preview hides the preview
        await tester.ensureVisible(find.text('Hide Real-time Preview'));
        await tester.tap(find.text('Hide Real-time Preview'));
        await tester.pumpAndSettle();
        expect(find.text('REAL-TIME GENERATION DISPLAY'), findsNothing);
        expect(find.text('Live Preview Mode'), findsOneWidget);
      },
    );

    testWidgets(
      'Desktop (1280x800): Live Preview Mode renders side-by-side with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              salesInvoiceRepositoryProvider.overrideWithValue(_mockRepo()),
              standardPlan,
            ],
            child: const MaterialApp(home: NewInvoicePage()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Live Preview Mode'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Hide Real-time Preview'), findsOneWidget);
        expect(find.text('REAL-TIME GENERATION DISPLAY'), findsOneWidget);
        expect(find.text('BILL RECIPIENT'), findsOneWidget);
        expect(find.text('PAYMENT MODE'), findsNWidgets(2));
      },
    );
  });
}

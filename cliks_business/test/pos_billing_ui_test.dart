import 'support/subscription_fixture.dart';
import 'dart:convert';
import 'package:clicks_business_frontend/features/billing/pages/macos_pos_page.dart';
import 'package:clicks_business_frontend/features/billing/pos/providers/pos_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/pos/repositories/pos_repository.dart';
import 'package:clicks_business_frontend/features/billing/pos/services/pos_api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

PosRepository _buildMockPosRepository() {
  final mockClient = MockClient((req) async {
    final path = req.url.path;
    if (path.endsWith('/products/categories')) {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': [
            {'id': 'cat1', 'category_name': 'General'},
            {'id': 'cat2', 'category_name': 'Food'},
          ],
        }),
        200,
      );
    }
    if (path.endsWith('/products')) {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'products': [
              {
                'id': '1',
                'name': 'carrot',
                'sku': 'SKU-746095',
                'barcode': 'SKU-746095',
                'category': 'General',
                'selling_price': 526.0,
                'gst_rate': 18.0,
                'stock_quantity': 20,
                'unit': 'PCS',
              },
              {
                'id': '2',
                'name': 'apple',
                'sku': '000010',
                'barcode': '000010',
                'category': 'Food',
                'selling_price': 500.0,
                'gst_rate': 5.0,
                'stock_quantity': 15,
                'unit': 'PCS',
              },
            ],
            'total': 2,
          },
        }),
        200,
      );
    }
    if (path.endsWith('/warehouses')) {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': [
            {'id': 'wh1', 'name': 'Main Hub', 'code': 'MH-01'},
          ],
        }),
        200,
      );
    }
    if (path.endsWith('/customers') || path.endsWith('/crm/customers')) {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': [
            {
              'id': 'c1',
              'customer_code': 'CUST-6299',
              'name': 'sdkhjcb',
              'phone': '9283923847',
              'email': 'kdhjfsb123@bnxmail.com',
              'points_balance': 0,
            },
            {
              'id': 'c2',
              'customer_code': 'CUST-1136',
              'name': 'ramani',
              'phone': '9952542226',
              'email': 'ramaniteam123@bnxmail.com',
              'points_balance': 40,
            },
            {
              'id': 'c3',
              'customer_code': 'CUST-9807',
              'name': 'NIIT400',
              'phone': '9456161498',
              'email': 'aruntest@bnxmail.com',
              'points_balance': 10,
            },
          ],
        }),
        200,
      );
    }
    if (path.endsWith('/loyalty/program-settings')) {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {'enabled': true, 'point_value': 1.0, 'earn_rate_per_hundred': 2.0},
        }),
        200,
      );
    }
    if (path.endsWith('/loyalty/customers')) {
      return http.Response(jsonEncode({'success': true, 'data': []}), 200);
    }
    if (path.endsWith('/pos/orders')) {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': [
            {
              'id': 'ord1',
              'order_number': 'MS--000002',
              'customer_name': 'ramani',
              'payment_mode': 'CASH',
              'subtotal': 4208.0,
              'tax_total': 757.43,
              'discount_amount': 0.0,
              'grand_total': 4965.0,
              'status': 'completed',
              'created_at': DateTime.now().toIso8601String(),
              'items': [
                {'product_id': '1', 'name': 'carrot', 'qty': 8, 'rate': 526.0, 'gst_rate': 18.0},
              ],
            },
          ],
        }),
        200,
      );
    }
    if (path.endsWith('/pos/today-summary')) {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {'total_sales': 4965.0, 'order_count': 1, 'cash_sales': 4965.0, 'upi_sales': 0.0},
        }),
        200,
      );
    }
    if (path.endsWith('/pos/session')) {
      return http.Response(
        jsonEncode({'success': true, 'data': {'cart': [], 'held_carts': []}}),
        200,
      );
    }
    if (path.endsWith('/pos/settings')) {
      return http.Response(jsonEncode({'message': 'Not found'}), 404);
    }
    return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
  });

  final api = PosApiService(
    client: mockClient,
    tokenResolver: (_) async => 'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJwb3MifQ.sig',
  );
  return PosRepository(apiService: api);
}

void main() {
  testWidgets('MacOsPosPage renders upgraded POS UI, modals, and barcode scan without overflow', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1360, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          elitePlan,
          posRepositoryProvider.overrideWithValue(_buildMockPosRepository()),
        ],
        child: const MaterialApp(home: MacOsPosPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('POS System'), findsOneWidget);
    expect(find.text('Kiosk'), findsNothing);

    // Open POS System Settings via gear icon, verify 4 tabs, enable Kiosk Mode
    await tester.tap(find.byTooltip('POS System Settings'));
    await tester.pumpAndSettle();
    expect(find.text('POS System Settings'), findsOneWidget);
    expect(find.text('Picture & Display'), findsOneWidget);
    expect(find.text('Receipt & Print'), findsOneWidget);
    expect(find.text('Credit & Khata'), findsOneWidget);
    expect(find.text('Customer View (Kiosk)'), findsOneWidget);

    await tester.tap(find.text('Show Product Pictures in Internal POS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Receipt & Print'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Credit & Khata'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Customer View (Kiosk)'));
    await tester.tap(find.text('Customer View (Kiosk)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Customer Self-Order Kiosk Mode'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Kiosk'), findsOneWidget);

    expect(find.text('Cart is Empty'), findsOneWidget);
    expect(find.text('Cash'), findsOneWidget);
    expect(find.text('UPI'), findsOneWidget);
    expect(find.text('Card'), findsOneWidget);
    expect(find.text('Credit'), findsOneWidget);

    // Open customer dropdown & select a customer
    await tester.tap(find.text('List (3)'));
    await tester.pumpAndSettle();
    expect(find.text('Registered Customers (3)'), findsOneWidget);
    await tester.tap(find.text('ramani'));
    await tester.pumpAndSettle();
    expect(find.text('CREDIT HELD'), findsOneWidget);

    // Open Add New Customer modal
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Add New Customer'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Open POS Barcode History modal & Show Bill
    await tester.tap(find.byTooltip('POS Barcode History'));
    await tester.pumpAndSettle();
    expect(find.text('POS Barcode History'), findsOneWidget);
    await tester.tap(find.text('Show Bill'));
    await tester.pumpAndSettle();
    expect(find.text('Payment Successful!'), findsOneWidget);
    await tester.tap(find.text('New Order'));
    await tester.pumpAndSettle();

    // Open Barcode Scanner modal & enter SKU manually
    await tester.tap(find.byTooltip('Open Camera / Barcode Scanner'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Supermarket Barcode / QR Scanner'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Or scan with USB/BT Gun or type code...'),
      'SKU-746095',
    );
    await tester.tap(find.text('Add to Cart'));
    await tester.pumpAndSettle();

    expect(find.text('1 In Cart'), findsOneWidget);
    expect(find.text('CART (1)'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:clicks_business_frontend/features/auth/pages/forgot_password_screen.dart';
import 'package:clicks_business_frontend/features/auth/pages/login_screen.dart';
import 'package:clicks_business_frontend/features/auth/pages/register_account_type_screen.dart';

void main() {
  group('RegisterAccountTypeScreen & BNX Auth Export Flows', () {
    Widget buildTestWidget() {
      return const ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: RegisterAccountTypeScreen(initialStep: 'personal'),
          ),
        ),
      );
    }

    testWidgets('First Name and Last Name are required before proceeding', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      final forMyselfCard = find.text('For myself');
      if (forMyselfCard.evaluate().isNotEmpty) {
        await tester.tap(forMyselfCard);
        await tester.pumpAndSettle();
      }

      expect(find.text('Personal Details'), findsOneWidget);

      final nextStepBtn = find.text('Next Step');
      final textFields = find.byType(TextField);
      expect(textFields, findsWidgets);

      // 1. Empty submission
      await tester.tap(nextStepBtn);
      await tester.pumpAndSettle();

      expect(find.text('First Name is required'), findsOneWidget);
      expect(find.text('Last Name is required'), findsOneWidget);

      // 2. Enter valid names & DOB
      await tester.enterText(textFields.at(0), 'Alexander');
      await tester.enterText(textFields.at(1), 'Hamilton');
      await tester.enterText(textFields.at(2), '11/01/1990');
      await tester.pumpAndSettle();

      await tester.tap(nextStepBtn);
      await tester.pumpAndSettle();

      expect(find.text('Choose your email address'), findsOneWidget);
    });

    testWidgets('Mail creation custom handle enforces 7 letters and 3 numbers rule', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      final forMyselfCard = find.text('For myself');
      if (forMyselfCard.evaluate().isNotEmpty) {
        await tester.tap(forMyselfCard);
        await tester.pumpAndSettle();
      }

      final textFields = find.byType(TextField);
      await tester.enterText(textFields.at(0), 'Alexander');
      await tester.enterText(textFields.at(1), 'Hamilton');
      await tester.enterText(textFields.at(2), '11/01/1990');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Next Step'));
      await tester.pumpAndSettle();

      expect(find.text('Choose your email address'), findsOneWidget);

      final usernameField = find.byType(TextField).first;

      // 1. Test empty handle
      await tester.enterText(usernameField, '');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next Step'));
      await tester.pumpAndSettle();
      expect(find.text('Username is required'), findsOneWidget);

      // 2. Test handle without 7 letters and 3 numbers
      await tester.enterText(usernameField, 'alex');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next Step'));
      await tester.pumpAndSettle();
      expect(
        find.text('Must contain at least 7 letters and 3 numbers (e.g. rahulkm123)'),
        findsOneWidget,
      );

      // 3. Test handle starting with digit
      await tester.enterText(usernameField, '1rahulkm123');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next Step'));
      await tester.pumpAndSettle();
      expect(find.text('Username must start with a lowercase letter'), findsOneWidget);

      // 4. Test valid handle with 7+ letters and 3+ numbers
      await tester.enterText(usernameField, 'rahulkm123');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next Step'));
      await tester.pumpAndSettle();

      expect(find.text('Mobile Verification'), findsOneWidget);
    });

    testWidgets('LoginScreen Forgot password? navigates to ForgotPasswordScreen without overflow', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: LoginScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();

      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

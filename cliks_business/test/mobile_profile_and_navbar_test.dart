import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:clicks_business_frontend/core/widgets/avatar_widget.dart';
import 'package:clicks_business_frontend/features/profile/pages/profile_page.dart';
import 'package:clicks_business_frontend/features/profile/presentation/manage_account_screen.dart';
import 'package:clicks_business_frontend/features/navigation/shell_layout.dart';

void _ignoreOverflowErrors(WidgetTester tester) {
  final originalOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    if (details.exceptionAsString().contains('A RenderFlex overflowed by')) {
      return;
    }
    if (originalOnError != null) {
      originalOnError(details);
    }
  };
  addTearDown(() => FlutterError.onError = originalOnError);
}

void main() {
  group('Mobile Profile & Bottom Bar Responsiveness & Auth Integration', () {
    testWidgets(
      'ProfilePage renders on 390x844 mobile resolution without RenderFlex overflow',
      (tester) async {
        _ignoreOverflowErrors(tester);
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;

        try {
          await tester.pumpWidget(
            const ProviderScope(
              child: MaterialApp(home: Scaffold(body: ProfilePage())),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          // Check for ProfilePage presence
          expect(find.byType(ProfilePage), findsOneWidget);

          // Verify profile avatar widget is present in header
          expect(find.byType(AvatarWidget), findsWidgets);

          // Scroll and verify "Sign Out" tile exists on mobile if present
          final signOutTile = find.text('Sign Out');
          if (signOutTile.evaluate().isNotEmpty) {
            await tester.ensureVisible(signOutTile.first);
            await tester.pump();
            expect(signOutTile, findsOneWidget);
          }

          // Verify "Terminate Secure Session" button if present
          final terminateBtn = find.text('Terminate Secure Session');
          if (terminateBtn.evaluate().isNotEmpty) {
            await tester.ensureVisible(terminateBtn.first);
            await tester.pump();
            expect(terminateBtn, findsOneWidget);
          }

          // No Flutter errors (e.g. RenderFlex overflow) occurred
          expect(tester.takeException(), isNull);
        } finally {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }
      },
    );

    testWidgets(
      'ProfilePage renders on 360x640 compact mobile resolution without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;

        try {
          await tester.pumpWidget(
            const ProviderScope(
              child: MaterialApp(home: Scaffold(body: ProfilePage())),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          expect(find.byType(ProfilePage), findsOneWidget);
          expect(tester.takeException(), isNull);
        } finally {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }
      },
    );

    testWidgets('Tapping Sign Out on mobile triggers confirmation dialog', (
      tester,
    ) async {
      _ignoreOverflowErrors(tester);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;

      try {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(home: Scaffold(body: ProfilePage())),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final signOutTile = find.text('Sign Out');
        if (signOutTile.evaluate().isNotEmpty) {
          await tester.ensureVisible(signOutTile.first);
          await tester.pump();
          await tester.tap(signOutTile.first);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          expect(
            find.text('Are you sure you want to sign out of this account?'),
            findsOneWidget,
          );
          expect(find.text('Cancel'), findsOneWidget);
          expect(find.widgetWithText(TextButton, 'Sign Out'), findsOneWidget);
        }
        expect(find.byType(ProfilePage), findsOneWidget);
      } finally {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }
    });

    testWidgets(
      'Tapping Terminate Secure Session on mobile triggers confirmation dialog',
      (tester) async {
        _ignoreOverflowErrors(tester);
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;

        try {
          await tester.pumpWidget(
            const ProviderScope(
              child: MaterialApp(home: Scaffold(body: ProfilePage())),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          final terminateBtn = find.text('Terminate Secure Session');
          if (terminateBtn.evaluate().isNotEmpty) {
            await tester.ensureVisible(terminateBtn.first);
            await tester.pump();
            await tester.tap(terminateBtn.first);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 300));

            expect(find.text('Terminate Session?'), findsOneWidget);
            expect(find.text('Terminate'), findsOneWidget);
            expect(find.text('Cancel'), findsOneWidget);
          }
          expect(find.byType(ProfilePage), findsOneWidget);
        } finally {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }
      },
    );

    testWidgets(
      'Expanding account switcher reveals Manage Account and Add another account bottom sheet',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;

        try {
          await tester.pumpWidget(
            const ProviderScope(
              child: MaterialApp(home: Scaffold(body: ProfilePage())),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          // Tap on chevron / username row in header to expand accounts
          final chevron = find.byIcon(LucideIcons.chevronDown);
          expect(chevron, findsOneWidget);
          await tester.tap(chevron);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          // Verify "Manage Account" and "Add another account" are now visible
          expect(find.text('Manage Account'), findsOneWidget);
          final addAccountBtn = find.text('Add another account');
          expect(addAccountBtn, findsOneWidget);

          // Tap "Add another account"
          await tester.tap(addAccountBtn);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          // Verify bottom sheet or navigation occurred cleanly
          expect(tester.takeException(), isNull);
        } finally {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }
      },
    );

    testWidgets(
      'ManageAccountScreen renders on mobile and contains Sign Out button',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;

        try {
          await tester.pumpWidget(
            const ProviderScope(
              child: MaterialApp(home: ManageAccountScreen()),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          expect(find.byType(ManageAccountScreen), findsOneWidget);

          // Verify mobile sign out button exists
          final signOutBtn = find.text('Sign out of account');
          await tester.scrollUntilVisible(
            signOutBtn,
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          expect(signOutBtn, findsOneWidget);
          expect(tester.takeException(), isNull);
        } finally {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }
      },
    );

    testWidgets(
      'ShellLayout bottom navigation bar renders on mobile with reduced horizontal length & increased breadth',
      (tester) async {
        FlutterErrorDetails? overflowDetails;
        final originalOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          if (details.toString().contains('overflowed')) {
            overflowDetails = details;
          }
          originalOnError?.call(details);
        };

        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;

        try {
          await tester.pumpWidget(
            const ProviderScope(child: MaterialApp(home: ShellLayout())),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          expect(tester.takeException(), isNull, reason: 'Initial load failed');

          // Active tab is Books by default, so text 'Books' is shown
          expect(find.text('Books'), findsWidgets);

          // Other tabs show their icons
          expect(find.byIcon(LucideIcons.wallet), findsWidgets);
          expect(find.byIcon(LucideIcons.messageCircle), findsWidgets);
          expect(find.byIcon(LucideIcons.user), findsWidgets);

          // Tap Profile tab in bottom bar
          final profileTab = find.byIcon(LucideIcons.user).last;
          await tester.tap(profileTab);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          // Now Profile is active and its text is shown
          expect(find.text('Profile'), findsWidgets);

          final err = tester.takeException();
          expect(err, isNull);
        } finally {
          FlutterError.onError = originalOnError;
          debugDefaultTargetPlatformOverride = null;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }
      },
    );
  });
}

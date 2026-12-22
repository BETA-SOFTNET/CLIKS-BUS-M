import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:clicks_business_frontend/core/navigation/navigation_provider.dart';
import 'package:clicks_business_frontend/features/billing/pages/sub_ids_page.dart';
import 'package:clicks_business_frontend/features/profile/pages/profile_page.dart';
import 'package:clicks_business_frontend/features/subscription/models/route_access.dart';
import 'package:clicks_business_frontend/features/subscription/models/subscription_limits.dart';
import 'package:clicks_business_frontend/features/subscription/models/subscription_models.dart';
import 'package:clicks_business_frontend/features/subscription/providers/subscription_provider.dart';

Future<List<Map<String, dynamic>>> _mockSubIdsLoader() async => [
      {
        'id': 38,
        'username': 'ravi.ravinew2004',
        'email': 'ravi.ravinew2004@bnxmail.com',
        'firstName': 'yes',
        'lastName': 'no',
        'accountType': 'BUSINESS',
        'permissions': [210, 211],
        'branchId': null,
        'branchName': null,
      },
      {
        'id': 92,
        'username': 'connectwithravi2004@gmail.com.ravinew2004',
        'email': null,
        'firstName': 'fcfsd',
        'lastName': 'fdvcsdfv',
        'accountType': 'BUSINESS',
        'permissions': <int>[],
        'branchId': null,
        'branchName': null,
      },
      {
        'id': 94,
        'username': 'ravikumar.ravinew2004',
        'email': 'ravikumar.ravinew2004@bnxmail.com',
        'firstName': 'Ravi',
        'lastName': 'Kumar',
        'accountType': 'BUSINESS',
        'permissions': [210],
        'branchId': null,
        'branchName': null,
      },
    ];

void main() {
  group('Sub-IDs Management Page - API Integration & Multi-OS Layout Tests', () {
    test('Permission code <-> tree node roundtrip', () {
      final nodes = permissionNodeIdsFromIntCodes([210, 211]);
      expect(nodes.contains('sales_invoice'), isTrue);
      expect(nodes.contains('sales_cust_aging_reports'), isTrue);
      expect(intCodesFromPermissionNodes(nodes), equals([210, 211]));
    });

    testWidgets(
      'Renders Sub-IDs from API, empty selection prompt, and permissions panel on selection (macOS 1280x800)',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;

        try {
          await tester.pumpWidget(
            const ProviderScope(
              child: MaterialApp(
                home: SubIdsPage(loadSubIdsOverride: _mockSubIdsLoader),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Left panel
          expect(find.text('Sub-IDs'), findsOneWidget);
          expect(find.text('yes no'), findsOneWidget);
          expect(find.text('ravi.ravinew2004@bnxmail.com'), findsOneWidget);
          expect(find.text('ID: ravi.ravinew2004'), findsOneWidget);
          expect(find.text('fcfsd fdvcsdfv'), findsOneWidget);
          expect(find.text('Ravi Kumar'), findsOneWidget);

          // Initially no Sub-ID selected
          expect(
            find.text('Select a Sub-ID from the sidebar to manage permissions'),
            findsOneWidget,
          );

          // Select 'yes no'
          await tester.tap(find.text('yes no'));
          await tester.pumpAndSettle();

          // Right panel shows Manage Permissions, Strict Mode, and Hierarchy
          expect(find.text('Manage Permissions'), findsOneWidget);
          expect(
            find.text('Configuring access for yes no (ravi.ravinew2004)'),
            findsOneWidget,
          );
          expect(find.text('Assigned Showroom:'), findsOneWidget);
          expect(find.text('All Showrooms / Global'), findsWidgets);
          expect(find.text('Save Changes'), findsOneWidget);
          expect(
            find.text('Only Generate Invoice Control (Strict Mode)'),
            findsOneWidget,
          );
          expect(find.text('INACTIVE'), findsOneWidget);
          expect(find.text('ACCESS CONTROL HIERARCHY'), findsOneWidget);
          expect(find.text('Finance'), findsOneWidget);
        } finally {
          debugDefaultTargetPlatformOverride = null;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }
      },
    );

    testWidgets('Selecting strict-only Sub-ID shows ACTIVE strict mode', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;

      try {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: SubIdsPage(loadSubIdsOverride: _mockSubIdsLoader),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Ravi Kumar'));
        await tester.pumpAndSettle();

        expect(find.text('ACTIVE'), findsOneWidget);
        expect(find.text('Disable Strict Mode'), findsOneWidget);
      } finally {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }
    });

    testWidgets('Renders cleanly on Windows Desktop (1024x577)', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      tester.view.physicalSize = const Size(1024, 577);
      tester.view.devicePixelRatio = 1.0;

      try {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: SubIdsPage(loadSubIdsOverride: _mockSubIdsLoader),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('yes no'));
        await tester.pumpAndSettle();

        expect(find.text('Sub-IDs'), findsOneWidget);
        expect(find.text('Manage Permissions'), findsOneWidget);
        expect(find.text('Save Changes'), findsOneWidget);
      } finally {
        debugDefaultTargetPlatformOverride = null;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }
    });

    testWidgets('Renders cleanly on Android Mobile (360x780) without overflow', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;

      try {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: SubIdsPage(loadSubIdsOverride: _mockSubIdsLoader),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('yes no'));
        await tester.pumpAndSettle();

        expect(find.text('Sub-IDs'), findsOneWidget);
        expect(find.text('Manage Permissions'), findsOneWidget);
      } finally {
        debugDefaultTargetPlatformOverride = null;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }
    });

    testWidgets('Renders cleanly on iOS Mobile (390x844) without overflow', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;

      try {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: SubIdsPage(loadSubIdsOverride: _mockSubIdsLoader),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('yes no'));
        await tester.pumpAndSettle();

        expect(find.text('Sub-IDs'), findsOneWidget);
        expect(find.text('Manage Permissions'), findsOneWidget);
      } finally {
        debugDefaultTargetPlatformOverride = null;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }
    });

    testWidgets('Add Sub-ID dialog opens with First Name, Last Name, Prefix, and Password fields', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;

      try {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: SubIdsPage(loadSubIdsOverride: _mockSubIdsLoader),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final addBtn = find.byIcon(LucideIcons.userPlus);
        expect(addBtn, findsOneWidget);
        await tester.tap(addBtn);
        await tester.pumpAndSettle();

        expect(find.text('Add New Sub-ID Account'), findsOneWidget);
        expect(find.text('First Name *'), findsOneWidget);
        expect(find.text('Last Name *'), findsOneWidget);
        expect(find.text('Sub-ID Prefix (Username) *'), findsOneWidget);
        expect(find.text('Password *'), findsOneWidget);
        expect(find.text('Create Sub-ID'), findsOneWidget);
      } finally {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }
    });

    test('Sub-IDs route access is restricted to Standard+ plans', () {
      expect(
        canAccessRoute(const SubscriptionLimits(null), AppRoute.subIds),
        isFalse,
      );
      expect(
        canAccessRoute(
          const SubscriptionLimits(ActiveSubscription(tier: 'Micro Plan')),
          AppRoute.subIds,
        ),
        isFalse,
      );
      expect(
        canAccessRoute(
          const SubscriptionLimits(ActiveSubscription(tier: 'Standard Plan')),
          AppRoute.subIds,
        ),
        isTrue,
      );
      expect(
        canAccessRoute(
          const SubscriptionLimits(ActiveSubscription(tier: 'Elite Suite')),
          AppRoute.subIds,
        ),
        isTrue,
      );
    });

    testWidgets('Mobile ProfilePage shows Manage Sub-IDs for allowed plans and navigates to AppRoute.subIds', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;

      try {
        late ProviderContainer container;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentSubscriptionLimitsProvider.overrideWithValue(
                const AsyncData(
                  SubscriptionLimits(ActiveSubscription(tier: 'Standard Plan')),
                ),
              ),
            ],
            child: Consumer(
              builder: (context, ref, _) {
                container = ProviderScope.containerOf(context);
                return const MaterialApp(home: ProfilePage());
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        final subIdsCard = find.text('Manage Sub-IDs');
        expect(subIdsCard, findsOneWidget);
        await tester.ensureVisible(subIdsCard);
        await tester.tap(subIdsCard);
        await tester.pumpAndSettle();

        expect(container.read(navigationProvider).currentRoute, AppRoute.subIds);
      } finally {
        debugDefaultTargetPlatformOverride = null;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }
    });

    testWidgets('Mobile ProfilePage hides Manage Sub-IDs for restricted Micro plan', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;

      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentSubscriptionLimitsProvider.overrideWithValue(
                const AsyncData(
                  SubscriptionLimits(ActiveSubscription(tier: 'Micro Plan')),
                ),
              ),
            ],
            child: const MaterialApp(home: ProfilePage()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Manage Sub-IDs'), findsNothing);
      } finally {
        debugDefaultTargetPlatformOverride = null;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }
    });
  });
}

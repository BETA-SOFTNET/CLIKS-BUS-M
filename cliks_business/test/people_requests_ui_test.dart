import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:clicks_business_frontend/data/models/people_models.dart';
import 'package:clicks_business_frontend/features/people/pages/people_page.dart';
import 'package:clicks_business_frontend/features/people/providers/people_providers.dart';

class _MockPeopleNotifier extends PeopleNotifier {
  _MockPeopleNotifier(PeopleState initial) {
    state = initial;
  }

  @override
  Future<void> loadAll({bool isRefresh = false}) async {}
}

void main() {
  group('ConnectionRequest & Pending Invitations UI', () {
    test('ConnectionRequest.fromJson handles nested sender and empty fallbacks', () {
      final nested = ConnectionRequest.fromJson({
        'id': 42,
        'from_user': {
          'id': 99,
          'name': 'Dinesh Kumar',
          'email': 'dinesh@example.com',
        },
      });
      expect(nested.fromUserId, 99);
      expect(nested.fromName, 'Dinesh Kumar');
      expect(nested.fromEmail, 'dinesh@example.com');
      expect(nested.displayTitle, 'Dinesh Kumar');
      expect(nested.displaySubtitle, 'dinesh@example.com');
      expect(nested.avatarInitial, 'D');

      final empty = ConnectionRequest.fromJson({'id': 7, 'from_user_id': 15});
      expect(empty.displayTitle, 'Contact Request #15');
      expect(empty.displaySubtitle, 'Wants to connect on Cliks');
      expect(empty.avatarInitial, 'C');
    });

    testWidgets(
      'Mobile (390x844): Pending Invitations card renders sender info cleanly with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(412, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final state = PeopleState(
          isLoading: false,
          incomingRequests: [
            const ConnectionRequest(
              id: 1,
              fromUserId: 10,
              fromName: '',
              fromEmail: '',
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              peopleProvider.overrideWith((ref) => _MockPeopleNotifier(state)),
            ],
            child: const MaterialApp(home: PeoplePage()),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Pending Invitations (1)'), findsOneWidget);
        expect(find.text('Review All (1)'), findsOneWidget);
        expect(find.text('Contact Request #10'), findsOneWidget);
        expect(find.text('Wants to connect on Cliks'), findsOneWidget);
        expect(find.text('Pending'), findsAtLeastNWidgets(1));
        expect(find.text('Accept'), findsOneWidget);
        expect(find.text('Decline'), findsOneWidget);
      },
    );
  });
}

// Owner Profile tab: subscription status, sections, the setup / error
// notices, and logout asking first.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/profile/presentation/cubit/gym_profile_state.dart';
import 'package:zymmanagement/owner/features/profile/presentation/pages/profile_page.dart';

import 'screens/profile_screen_test.dart';
import 'screens/screenshot_helper.dart' show loadRealFonts;

Future<FakeGymProfileCubit> pumpProfile(WidgetTester t, GymProfileState state) async {
  t.view.physicalSize = const Size(390, 1800) * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  final cubit = FakeGymProfileCubit(state);
  await t.pumpWidget(profileApp(cubit));
  await t.pump();
  return cubit;
}

void main() {
  setUpAll(loadRealFonts);

  group('subscription status', () {
    final now = DateTime(2026, 12, 20, 10);
    SubscriptionStatus at(int days) => SubscriptionStatus.of(DateTime(2026, 12, 20 + days, 12), now);

    test('labels and details', () {
      expect(at(120).label, 'Active');
      expect(at(120).detail, '120 days left \u00B7 till 19 Apr 2027');
      expect(at(7).label, 'Ending soon');
      expect(at(1).detail, '1 day left \u00B7 till 21 Dec 2026');
      expect(at(0).label, 'Ends today');
      expect(at(-3).label, 'Expired');
      expect(at(-3).detail, 'Ended on 17 Dec 2026');
      expect(at(-3).expired, isTrue);
      expect(at(8).endingSoon, isFalse);
    });
  });

  testWidgets('owner, gym, contact, sections and the right items', (t) async {
    await pumpProfile(t, GymProfileDataSuccess(profileWith()));
    expect(find.text('RV'), findsOneWidget);
    expect(find.text('Rahul Verma'), findsOneWidget);
    expect(find.text('Iron Fit Gym, Pune'), findsOneWidget);
    expect(find.text('rahul@ironfit.in'), findsOneWidget);
    expect(find.text('9876543210'), findsOneWidget);
    for (final s in ['Gym', 'Account', 'Help']) {
      expect(find.text(s), findsOneWidget);
    }
    for (final s in ['Gym details', 'Check-in QR', 'Payments', 'Change password', 'Help & support']) {
      expect(find.text(s), findsOneWidget);
    }
    expect(find.text('Transaction Settings'), findsNothing);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Ask about my subscription'), findsOneWidget);
    expect(find.text('Set up your gym'), findsNothing);
  });

  testWidgets('subscription ending soon or expired asks to renew', (t) async {
    await pumpProfile(t, GymProfileDataSuccess(profileWith(subscriptionDays: 4)));
    expect(find.text('Ending soon'), findsOneWidget);
    expect(find.text('Renew early on WhatsApp'), findsOneWidget);
  });

  testWidgets('expired subscription', (t) async {
    await pumpProfile(t, GymProfileDataSuccess(profileWith(subscriptionDays: -2)));
    expect(find.text('Expired'), findsOneWidget);
    expect(find.text('Renew on WhatsApp'), findsOneWidget);
  });

  testWidgets('no gym yet: setup notice', (t) async {
    await pumpProfile(t, GymProfileDataSuccess(profileWith(gymName: null)));
    expect(find.text('Gym not set up yet'), findsOneWidget);
    expect(find.text('Set up your gym'), findsOneWidget);
  });

  testWidgets('load error: notice with Try again that reloads', (t) async {
    final cubit = await pumpProfile(t, GymProfileError('No internet connection'));
    expect(find.text('Could not load your profile'), findsOneWidget);
    final before = cubit.loads;
    await t.tap(find.text('Try again'));
    await t.pump();
    expect(cubit.loads, before + 1);
  });

  testWidgets('log out asks first; Cancel keeps the owner logged in', (t) async {
    await pumpProfile(t, GymProfileDataSuccess(profileWith()));
    await t.tap(find.text('Log out'));
    await t.pumpAndSettle();
    expect(find.text('Log out?'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(find.text('Log out?'), findsNothing);
    expect(find.text('Login screen'), findsNothing);
    expect(find.text('Rahul Verma'), findsOneWidget);
  });
}

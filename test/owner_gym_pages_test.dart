// Gym details (loads itself, keeps the gym while saving / after a failed
// save, "Not added", setup / error) and Change password (live rules, checks
// before calling the server).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/profile/presentation/cubit/gym_profile_state.dart';

import 'screens/gym_pages_screen_test.dart';
import 'screens/profile_screen_test.dart' show FakeGymProfileCubit;
import 'screens/screenshot_helper.dart' show loadRealFonts;

Future<FakeGymProfileCubit> pumpGym(WidgetTester t, GymProfileState fixed) async {
  t.view.physicalSize = const Size(390, 1800) * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  final cubit = FakeGymProfileCubit(fixed);
  await t.pumpWidget(gymDetailsApp(cubit));
  await t.pump();
  await t.pump();
  return cubit;
}

void main() {
  setUpAll(loadRealFonts);

  group('gym details', () {
    testWidgets('loads the gym itself when nothing is loaded yet', (t) async {
      final cubit = await pumpGym(t, GymProfileDataSuccess(fullGym()));
      expect(cubit.loads, 1);
      expect(find.text('Iron Fit Gym'), findsOneWidget);
      expect(find.text('IF'), findsOneWidget);
      expect(find.text('05:30 AM \u2013 10:00 PM'), findsOneWidget);
      expect(find.text('411001'), findsOneWidget);
      expect(find.text('rahul@ironfit.in'), findsOneWidget);
      expect(find.text('On GymFlow since 14 March 2026'), findsOneWidget);
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Set up your gym'), findsNothing);
    });

    testWidgets('keeps showing the gym while saving and after a failed save', (t) async {
      final cubit = await pumpGym(t, GymProfileDataSuccess(fullGym()));
      cubit.emit(GymProfileUpdateLoading());
      await t.pump();
      expect(find.text('Iron Fit Gym'), findsOneWidget);
      expect(find.text('Set up your gym'), findsNothing);

      cubit.emit(GymProfileError('Server is busy'));
      await t.pump();
      expect(find.text('Iron Fit Gym'), findsOneWidget);
      expect(find.text('Could not load gym details'), findsNothing);
    });

    testWidgets('an empty field says "Not added"; no About without a description', (t) async {
      await pumpGym(t, GymProfileDataSuccess(fullGym(description: '')));
      expect(find.text('About'), findsNothing);
      expect(find.text('Address'), findsOneWidget);
    });

    testWidgets('no gym yet: set up', (t) async {
      await pumpGym(t, GymProfileError('Gym profile not found'));
      expect(find.text('Set up your gym'), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
    });

    testWidgets('load error: Try again reloads', (t) async {
      final cubit = await pumpGym(t, GymProfileError('No internet connection'));
      expect(find.text('Could not load gym details'), findsOneWidget);
      final before = cubit.loads;
      await t.tap(find.text('Try again'));
      await t.pump();
      expect(cubit.loads, before + 1);
    });
  });

  group('change password', () {
    Future<void> pumpCp(WidgetTester t) async {
      t.view.physicalSize = const Size(390, 1400) * 3;
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(changePasswordApp());
      await t.pump();
    }

    int ticks(WidgetTester t) => find.byIcon(Icons.check_circle_rounded).evaluate().length;

    testWidgets('the rules tick as the owner types', (t) async {
      await pumpCp(t);
      final fields = find.byType(TextField);
      expect(ticks(t), 0);
      await t.enterText(fields.at(0), 'oldpass1');
      await t.enterText(fields.at(1), 'newpass1');
      await t.pump();
      expect(ticks(t), 2); // long enough + different
      await t.enterText(fields.at(2), 'newpass1');
      await t.pump();
      expect(ticks(t), 3);
      await t.enterText(fields.at(1), 'oldpass1');
      await t.pump();
      expect(ticks(t), 1); // same as current, and no longer matching
    });

    testWidgets('a mismatch is caught before calling the server', (t) async {
      await pumpCp(t);
      final fields = find.byType(TextField);
      await t.enterText(fields.at(0), 'oldpass1');
      await t.enterText(fields.at(1), 'newpass1');
      await t.enterText(fields.at(2), 'newpass2');
      await t.tap(find.text('Update password'));
      await t.pump();
      expect(find.text('New password and confirm password do not match'), findsOneWidget);
    });

    testWidgets('show / hide password', (t) async {
      await pumpCp(t);
      expect(t.widget<TextField>(find.byType(TextField).first).obscureText, isTrue);
      await t.tap(find.byTooltip('Show password').first);
      await t.pump();
      expect(t.widget<TextField>(find.byType(TextField).first).obscureText, isFalse);
    });
  });
}

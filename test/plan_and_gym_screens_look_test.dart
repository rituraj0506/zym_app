// Plans, the plan form, Gym details and the gym form in the new design (step
// 4.3, group 3): they fit a narrow phone with large text and with the keyboard
// open; Create gym checks like Edit gym and an owner can't make a second gym.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/plan/presentation/pages/add_plan__page.dart';
import 'package:zymmanagement/owner/features/profile/presentation/cubit/gym_profile_cubit.dart';
import 'package:zymmanagement/owner/features/profile/presentation/cubit/gym_profile_state.dart';
import 'package:zymmanagement/owner/features/profile/presentation/pages/create_gym_profile_page.dart';
import 'package:zymmanagement/owner/models/gym_profile_response.dart';

import 'owner_screens_look_test.dart' show long;
import 'screens/gym_form_helper.dart';
import 'screens/gym_pages_screen_test.dart';
import 'screens/plans_screen_test.dart';
import 'screens/profile_screen_test.dart' show FakeGymProfileCubit;
import 'screens/screenshot_helper.dart';

final longGym = GymProfileResponse.fromJson({
  'success': true,
  'data': {
    '_id': 'g', 'gymName': long, 'address': long, 'city': long, 'state': long, 'pincode': '411001',
    'description': '$long $long', 'openingTime': '05:30 AM', 'closingTime': '10:00 PM',
    'owner': {'_id': 'o', 'name': long, 'email': '${'a' * 50}@test.local', 'mobNo': ''},
  },
});

/// Counts the saves; the answer is given by hand.
class CreatingGym extends GymProfileCubit {
  final saved = <String>[];
  @override
  Future<void> createGymProfile({
    required String gymName,
    required String address,
    required String city,
    required String stateName,
    required String pincode,
    required String description,
    required String openingTime,
    required String closingTime,
    required dynamic image,
  }) async {
    saved.add('$gymName $pincode');
    emit(GymProfileCreateLoading());
  }
}

void main() {
  setUpAll(loadRealFonts);

  group('fits', () {
    final longPlans = [
      {...planSample[0], 'planName': long, 'price': 9999999, 'memberCount': 123456, 'description': long},
      {...stoppedSample, 'planName': long, 'price': 9999999},
    ];
    final cases = <String, (Widget Function(), String?)>{
      'plans': (() => plansApp(FakePlans(longPlans)), null),
      'plans, empty': (() => plansApp(FakePlans(const [])), null),
      'plans, error': (() => plansApp(FakePlans(const [], loadError: long)), null),
      'new plan, mistake': (() => plansApp(FakePlans(const []), home: const AddPlanPage()), 'Create plan'),
      'new plan, all added': (() => plansApp(FakePlans(planSample), home: const AddPlanPage()), null),
      'edit plan': (
        () => plansApp(FakePlans(longPlans), home: AddPlanPage(plan: plansOf(longPlans).data!.first)),
        null
      ),
      'gym details': (() => gymDetailsApp(FakeGymProfileCubit(GymProfileDataSuccess(longGym))), null),
      'gym details, none': (
        () => gymDetailsApp(FakeGymProfileCubit(GymProfileError('Gym profile not found'))),
        null
      ),
      'create gym, mistakes': (createGymApp, 'Create gym'),
      'edit gym': (() => editGymApp(FakeGymProfileCubit(GymProfileDataSuccess(longGym))), null),
    };
    for (final MapEntry(key: name, value: (make, press)) in cases.entries) {
      for (final (width, text, keyboard) in [
        (320.0, 1.3, 0.0),
        (320.0, 1.3, 300.0),
        (390.0, 1.0, 0.0),
      ]) {
        testWidgets('$name, $width wide, text x$text, keyboard $keyboard', (t) async {
          usePhoneSize(t, size: Size(width, 640));
          t.platformDispatcher.textScaleFactorTestValue = text;
          addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
          await t.pumpWidget(make());
          await t.pumpAndSettle();
          if (press != null) {
            await t.tap(find.text(press));
            await t.pumpAndSettle();
          }
          t.view.viewInsets = FakeViewPadding(bottom: keyboard * 3);
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
          for (var i = 0; i < 6; i++) {
            await t.drag(find.byType(Scrollable).first, const Offset(0, -300), warnIfMissed: false);
            await t.pump();
          }
          expect(t.takeException(), isNull);
        });
      }
    }
  });

  testWidgets('stopping the only plan: the question fits a small phone', (t) async {
    usePhoneSize(t, size: const Size(320, 480));
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(plansApp(FakePlans([planSample[1]])));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('More'));
    await t.pumpAndSettle();
    await t.tap(find.text('Stop offering'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.textContaining('This is your only plan').hitTestable(), findsOneWidget);
  });

  group('create gym', () {
    Future<void> fill(WidgetTester t, {String pincode = '411001'}) async {
      await enterGym(t, gymNameField, 'Iron Fit');
      await enterGym(t, streetField, 'MG Road');
      await enterGym(t, 'City', 'Pune');
      await enterGym(t, 'State', 'Maharashtra');
      await enterGym(t, 'Pincode', pincode);
      await t.pump();
    }

    Future<CreatingGym> open(WidgetTester t) async {
      usePhoneSize(t, size: const Size(390, 1400));
      final cubit = CreatingGym();
      await t.pumpWidget(createGymApp(cubit));
      await t.pumpAndSettle();
      return cubit;
    }

    testWidgets('no photo is asked for, as photos are off', (t) async {
      await open(t);
      expect(find.textContaining(RegExp('photo|upload|picture', caseSensitive: false)), findsNothing);
    });

    testWidgets('a short pincode and missing times are said at their fields', (t) async {
      final cubit = await open(t);
      await fill(t, pincode: '4110');
      await t.tap(find.text('Create gym'));
      await t.pumpAndSettle();
      expect(find.text('Enter the 6-digit pincode'), findsOneWidget);
      expect(find.text('Set the time'), findsNWidgets(2));
      expect(cubit.saved, isEmpty);

      await enterGym(t, 'Pincode', '411001');
      await chooseTime(t, opensField, '5', '30', 'AM');
      expect(find.text('Set the time'), findsOneWidget); // gone as soon as it is set
      await chooseTime(t, closesField, '10', '00', 'PM');
      await t.tap(find.text('Create gym'));
      await t.pump();
      expect(cubit.saved, ['Iron Fit 411001']);

      // Waiting: no second gym by a second tap. A failure keeps what was typed.
      await t.tap(find.text('Create gym'), warnIfMissed: false);
      expect(cubit.saved.length, 1);
      cubit.emit(GymProfileError('Server is busy'));
      await t.pumpAndSettle();
      expect(find.text('Server is busy'), findsOneWidget);
      expect(find.text('Iron Fit'), findsOneWidget);
      expect(find.text('Create gym').hitTestable(), findsOneWidget);
    });

    testWidgets('the owner has a gym already: said, and nothing is created', (t) async {
      final cubit = await open(t);
      await fill(t);
      await chooseTime(t, opensField, '5', '30', 'AM');
      await chooseTime(t, closesField, '10', '00', 'PM');
      cubit.emit(GymProfileDataSuccess(fullGym())); // loaded only now
      await t.tap(find.text('Create gym'));
      await t.pumpAndSettle();
      expect(find.text('Your gym is already set up'), findsOneWidget);
      expect(cubit.saved, isEmpty);
    });

    testWidgets('opened with a gym: says so and goes back', (t) async {
      final cubit = CreatingGym()..emit(GymProfileDataSuccess(fullGym()));
      usePhoneSize(t);
      await t.pumpWidget(createGymApp(cubit, Builder(
        builder: (c) => TextButton(
          onPressed: () => Navigator.push(
              c, MaterialPageRoute(builder: (_) => const CreateGymProfilePage())),
          child: const Text('home'),
        ),
      )));
      await t.tap(find.text('home'));
      await t.pumpAndSettle();
      expect(find.textContaining('Iron Fit Gym'), findsOneWidget);
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
    });
  });
}

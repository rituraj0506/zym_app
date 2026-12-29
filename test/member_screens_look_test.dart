// The owner's screens about one member in the new design (step 4.3, group 2):
// they fit a narrow phone with large text and with the keyboard open, say what
// is wrong where it can be seen, and don't show a whole Aadhaar number.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/expiredplan/presentation/cubit/delete_member_cubit.dart';
import 'package:zymmanagement/owner/features/expiredplan/presentation/cubit/delete_member_state.dart';
import 'package:zymmanagement/owner/features/expiredplan/presentation/cubit/expired_plan_cubit.dart';
import 'package:zymmanagement/owner/features/expiredplan/presentation/pages/delete_member_page.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/member_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/member_state.dart';
import 'package:zymmanagement/owner/features/member/presentation/pages/add_member_page.dart';
import 'package:zymmanagement/owner/features/member/presentation/pages/member_profile_sheet.dart';
import 'package:zymmanagement/owner/features/plan/presentation/cubit/plan_cubit.dart';
import 'package:zymmanagement/owner/models/member_response.dart';
import 'package:zymmanagement/theme/app_theme.dart';
import 'package:zymmanagement/widgets/ui.dart';

import 'owner_screens_look_test.dart' show long;
import 'screens/member_form_helper.dart';
import 'screens/member_screens_test.dart';
import 'screens/members_screen_test.dart';
import 'screens/plans_screen_test.dart' show FakePlans, planSample;
import 'screens/renewals_screen_test.dart' as renewals;
import 'screens/screenshot_helper.dart';

MemberData longMember() => MemberData.fromJson({
      '_id': 'm1', 'name': long, 'mobNo': '9876543210', 'age': 27, 'aadhaarNo': '1234 5678 9012',
      'user': {'_id': 'u1', 'name': long, 'email': '${'a' * 50}@test.local', 'mobNo': '9876543210'},
      'plan': {'_id': 'old', 'planName': long, 'durationInMonths': 3, 'price': 123456789},
      'memberStatus': 'active', 'isExistingMember': true, 'expiryDate': '2027-03-15T12:00:00.000Z',
    });

class FailingDelete extends DeleteMemberCubit {
  int calls = 0;
  @override
  Future<void> deleteMember({required String memberId}) async {
    calls++;
    emit(const DeleteMemberLoading());
    await Future<void>.delayed(const Duration(seconds: 1));
    emit(const DeleteMemberError('No internet connection.'));
  }
}

void main() {
  setUpAll(loadRealFonts);

  group('fits', () {
    final longPlans = [
      {...planSample[1], 'planName': long},
    ];
    final cases = <String, (Widget Function(), Future<void> Function(WidgetTester)?)>{
      'add': (() => formApp(plans: longPlans), openMoreDetails),
      'add, mistakes': (formApp, save),
      'add, existing': (() => formApp(plans: longPlans), (t) async {
        await chooseExisting(t, true);
        await save(t);
      }),
      'add, no plans': (() => formApp(plans: const []), null),
      'edit': (() => formApp(member: longMember()), null),
      'edit, locked plan': (() => formApp(member: formMember(existing: false)), null),
      'profile': (() => profileApp(longMember()), openSheet),
      'login': (() => loginApp(long), openSheet),
      'remove': (
        () => renewals.renewalsApp(
            renewals.FakeExpiredCubit(ended: [renewals.m('5', long, -1)]), tab: 1),
        openRemove
      ),
      'renew': (
        () => renewals.renewalsApp(
            renewals.FakeExpiredCubit(ended: [renewals.m('5', long, -1)]), tab: 1),
        (t) async {
          await t.ensureVisible(find.text('Renew').first);
          await t.tap(find.text('Renew').first);
          await t.pumpAndSettle();
        }
      ),
    };
    for (final MapEntry(key: name, value: (make, then)) in cases.entries) {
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
          await then?.call(t);
          t.view.viewInsets = FakeViewPadding(bottom: keyboard * 3);
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
          for (var i = 0; i < 5; i++) {
            await t.drag(find.byType(Scrollable).last, const Offset(0, -300), warnIfMissed: false);
            await t.pump();
          }
          expect(t.takeException(), isNull);
        });
      }
    }
  });

  group('member form', () {
    testWidgets('Save stays above the keyboard', (t) async {
      usePhoneSize(t);
      await t.pumpWidget(formApp());
      await t.pumpAndSettle();
      t.view.viewInsets = const FakeViewPadding(bottom: 900); // 300 high
      await t.pumpAndSettle();
      expect(t.getBottomLeft(find.text('Save member')).dy, lessThan(844 - 300));
    });

    testWidgets('a message from the server does not cover Save', (t) async {
      usePhoneSize(t);
      final cubit = _Members();
      await t.pumpWidget(MultiBlocProvider(
        providers: [
          BlocProvider<MemberCubit>.value(value: cubit),
          BlocProvider<PlanCubit>(create: (_) => FakePlans(planSample)),
        ],
        child: MaterialApp(theme: AppTheme.lightTheme, home: const AddMemberPage()),
      ));
      await t.pumpAndSettle();
      cubit.say(const MemberError('This number is used already'));
      await t.pumpAndSettle();
      expect(find.text('This number is used already'), findsOneWidget);
      expect(find.text('Save member').hitTestable(), findsOneWidget);
    });

    testWidgets('a wrong email in the closed part opens it', (t) async {
      usePhoneSize(t);
      await t.pumpWidget(formApp());
      await t.pumpAndSettle();
      await enter(t, 'Enter full name', 'Rahul');
      await enter(t, 'Enter 10-digit mobile number', '9876543210');
      await choosePlan(t, 'Quarterly');
      await openMoreDetails(t);
      await enter(t, 'Enter email address', 'rahul');
      await t.ensureVisible(find.text('More details (optional)'));
      await t.tap(find.text('More details (optional)'));
      await t.pumpAndSettle();
      expect(find.text('Email address').hitTestable(), findsNothing);
      await save(t);
      expect(find.text('Enter valid email').hitTestable(), findsOneWidget);
    });

    testWidgets('a mistake far up is brought into view', (t) async {
      usePhoneSize(t, size: const Size(390, 640));
      await t.pumpWidget(formApp());
      await t.pumpAndSettle();
      await openMoreDetails(t);
      await t.ensureVisible(find.text('Aadhaar number'));
      await t.pumpAndSettle();
      expect(find.text('Full name').hitTestable(), findsNothing);
      await save(t);
      expect(find.text('Name is required').hitTestable(), findsOneWidget);
    });

    testWidgets('the end of a plan can not be before its start', (t) async {
      usePhoneSize(t, size: const Size(390, 1400));
      await t.pumpWidget(formApp());
      await t.pumpAndSettle();
      await chooseExisting(t, true);
      await t.tap(find.text('Today'));
      await t.pumpAndSettle();
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      await t.tap(find.text('Select end date'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Previous month')); // it opens 30 days ahead
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Previous month'));
      await t.pumpAndSettle();
      await t.tap(find.text('1'));
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      expect(find.text("The plan can't end before the start date"), findsOneWidget);
      await t.tap(find.byTooltip('Clear')); // the start date is given up again
      await t.pumpAndSettle();
      expect(find.text("The plan can't end before the start date"), findsNothing);
    });
  });

  group('profile', () {
    test('only the last 4 digits of the Aadhaar number', () {
      expect(maskedAadhaar('123456789012'), 'XXXX XXXX 9012');
      expect(maskedAadhaar(' 1234 5678 9012 '), 'XXXX XXXX 9012');
      expect(maskedAadhaar('9012'), 'XXXX');
      expect(maskedAadhaar('  '), 'Not provided');
    });

    testWidgets('the whole number is nowhere on it; Edit shows it', (t) async {
      usePhoneSize(t);
      await t.pumpWidget(membersApp(FakeMemberCubit(loadedAll([longMember()], 1))));
      await t.pumpAndSettle();
      await t.tap(find.text(long));
      await t.pumpAndSettle();
      expect(find.text('XXXX XXXX 9012'), findsOneWidget);
      expect(find.textContaining('5678'), findsNothing);
      for (final action in ['Call', 'WhatsApp']) {
        expect(find.text(action), findsOneWidget);
      }
    });

    for (final (days, says) in [
      (0, 'Plan ends today'), (5, 'Plan ends in 5 days'), (-1, 'Expired yesterday'), (400, 'Active till'),
    ]) {
      testWidgets('says "$says"', (t) async {
        await t.pumpWidget(profileApp(
            member('Asha', '9800000001', days < 0 ? 'expired' : 'active', days)));
        await openSheet(t);
        expect(find.textContaining(says), findsOneWidget);
      });
    }

    testWidgets('Edit closes the profile and opens the form', (t) async {
      var edits = 0;
      await t.pumpWidget(sheetApp((c) =>
          MemberProfileSheet.show(c, member: longMember(), onEdit: () => edits++)));
      await openSheet(t);
      await t.tap(find.text('Edit'));
      await t.pumpAndSettle();
      expect(edits, 1);
      expect(find.byType(MemberProfileSheet), findsNothing);
    });
  });

  group('remove', () {
    testWidgets('names the member, and what goes and stays', (t) async {
      usePhoneSize(t);
      await t.pumpWidget(removeApp());
      await t.pumpAndSettle();
      await openRemove(t);
      expect(find.text('Remove Vikram Singh?'), findsOneWidget);
      expect(find.textContaining('all their attendance'), findsOneWidget);
      expect(find.textContaining('unless they are in another gym'), findsOneWidget);
      expect(find.textContaining('payments stay'), findsOneWidget);
    });

    testWidgets('waits while working; a failure is said on the sheet', (t) async {
      usePhoneSize(t);
      final cubit = FailingDelete();
      await t.pumpWidget(MultiBlocProvider(
        providers: [
          BlocProvider<ExpiredPlanCubit>(create: (_) => renewals.FakeExpiredCubit()),
          BlocProvider<DeleteMemberCubit>.value(value: cubit),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(body: DeleteMemberPage(memberId: 'm', memberName: 'Asha')),
        ),
      ));
      await t.tap(find.text('Remove member'));
      await t.pump();
      await t.tap(find.text('Remove member'), warnIfMissed: false);
      await t.tap(find.text('Cancel'), warnIfMissed: false);
      expect(cubit.calls, 1);
      await t.pump(const Duration(seconds: 1));
      await t.pump();
      expect(find.descendant(
          of: find.byType(AppSheet), matching: find.text('No internet connection.')), findsOneWidget);
    });
  });

  testWidgets('renew without a plan: said on the sheet, where it can be read', (t) async {
    usePhoneSize(t);
    await t.pumpWidget(renewals.renewalsApp(
        renewals.FakeExpiredCubit(ended: renewals.expiredSample), tab: 1));
    await t.pumpAndSettle();
    await t.tap(find.text('Renew').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Confirm renewal'));
    await t.pumpAndSettle();
    expect(find.text('Please select a plan').hitTestable(), findsOneWidget);
    await t.tap(find.text('Quarterly').last);
    await t.pumpAndSettle();
    expect(find.text('Please select a plan'), findsNothing);
  });
}

class _Members extends MemberCubit {
  void say(MemberState state) => emit(state);
}

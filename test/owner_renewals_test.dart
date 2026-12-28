// Renewals: the renew / rejoin end date matches the server rule, labels and
// the WhatsApp reminder, names for members without a login, tabs, only active
// plans in the sheet, Rejoin only for expired members, what gets sent, and
// logout clearing the lists.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/expiredplan/presentation/cubit/expired_plan_cubit.dart';
import 'package:zymmanagement/owner/features/expiredplan/presentation/cubit/renew_member_cubit.dart';
import 'package:zymmanagement/owner/features/expiredplan/presentation/cubit/renew_member_state.dart';
import 'package:zymmanagement/owner/features/expiredplan/presentation/pages/expired_plan_details.dart';
import 'package:zymmanagement/owner/features/expiredplan/presentation/pages/renew_member_page.dart';
import 'package:zymmanagement/owner/features/plan/presentation/cubit/plan_cubit.dart';
import 'package:zymmanagement/owner/models/expiredplan_response.dart';
import 'package:zymmanagement/owner/models/expiringsoonplan_response.dart';

import 'screens/renewals_screen_test.dart';
import 'screens/screenshot_helper.dart' show loadRealFonts;

class RecordingRenewCubit extends RenewMemberCubit {
  final calls = <String>[];
  @override
  Future<void> renewMember({required String memberId, required String planId, required String paymentMode}) async {
    calls.add('renew $memberId $planId $paymentMode');
    emit(RenewMemberLoading());
    emit(RenewMemberSuccess('Membership renewed successfully'));
  }

  @override
  Future<void> rejoinMember({required String memberId, required String planId, required String paymentMode}) async {
    calls.add('rejoin $memberId $planId $paymentMode');
    emit(RenewMemberLoading());
    emit(RenewMemberError('Member is already active'));
  }
}

void main() {
  setUpAll(loadRealFonts);

  group('end date (same rule as the server)', () {
    final today = DateTime(2026, 12, 20, 15);
    RenewalPeriod renew(DateTime? end, int months, {bool rejoin = false}) =>
        renewalPeriod(currentEnd: end, months: months, rejoin: rejoin, today: today);

    test('short gap: added to the old end date', () {
      final p = renew(DateTime(2026, 12, 17, 23, 59), 1);
      expect(p.endsOn, DateTime(2027, 1, 17));
      expect(p.fromToday, isFalse);
    });

    test('still running: added to the end date', () {
      expect(renew(DateTime(2026, 12, 23, 23, 59), 3).endsOn, DateTime(2027, 3, 23));
    });

    test('long gap: would end in the past, so counted from today (B-B5)', () {
      final p = renew(DateTime(2026, 10, 29, 23, 59), 1);
      expect(p.endsOn, DateTime(2027, 1, 20));
      expect(p.fromToday, isTrue);
    });

    test('long gap but a long plan still ends ahead: from the old date', () {
      final p = renew(DateTime(2026, 10, 29, 23, 59), 3);
      expect(p.endsOn, DateTime(2027, 1, 29));
      expect(p.fromToday, isFalse);
    });

    test('rejoin and "no end date" count from today', () {
      expect(renew(DateTime(2026, 12, 17), 1, rejoin: true).endsOn, DateTime(2027, 1, 20));
      expect(renew(null, 1).endsOn, DateTime(2027, 1, 20));
    });

    test('31st + 1 month is the last day of the short month', () {
      expect(addMonthsClamped(DateTime(2027, 1, 31), 1), DateTime(2027, 2, 28));
      expect(addMonthsClamped(DateTime(2028, 1, 31), 1), DateTime(2028, 2, 29));
      expect(addMonthsClamped(DateTime(2026, 11, 30), 3), DateTime(2027, 2, 28));
    });
  });

  group('labels and reminder', () {
    final now = DateTime(2026, 12, 20, 10);
    test('status', () {
      expect(renewalStatus(DateTime(2026, 12, 20, 23), now), 'Ends today');
      expect(renewalStatus(DateTime(2026, 12, 21), now), 'Ends tomorrow');
      expect(renewalStatus(DateTime(2026, 12, 26), now), 'Ends in 6 days');
      expect(renewalStatus(DateTime(2026, 12, 19), now), 'Expired yesterday');
      expect(renewalStatus(DateTime(2026, 10, 29), now), 'Expired on 29 Oct');
      expect(renewalStatus(DateTime(2025, 10, 29), now), 'Expired on 29 Oct 2025');
    });

    test('WhatsApp reminder text', () {
      expect(
        renewalReminder(name: 'Priya Sharma', gymName: 'Iron Fit Gym', expiry: DateTime(2026, 12, 23), now: now),
        'Hi Priya, your membership at Iron Fit Gym ends on 23 Dec. Please renew to keep training without a break.',
      );
      expect(
        renewalReminder(name: 'Rohit Kumar', gymName: '', expiry: DateTime(2026, 10, 29), now: now),
        'Hi Rohit, your membership at the gym ended on 29 Oct. Renew now to continue your workouts.',
      );
    });
  });

  test('logout clears the lists (fetchAll falls back to them offline)', () {
    final c = ExpiredPlanCubit();
    c.expiredPlan = ExpiredPlan.fromJson({'data': expiredSample});
    c.expiringSoonPlan = ExpiringSoonPlan.fromJson({'data': soonSample});
    c.expiredPage = 4;
    c.clearMemberShip();
    expect(c.expiredPlan, isNull);
    expect(c.expiringSoonPlan, isNull);
    expect(c.expiredPage, 1);
  });

  group('renewals page', () {
    Future<FakeExpiredCubit> pumpPage(WidgetTester t, FakeExpiredCubit cubit, {int tab = 0}) async {
      t.view.physicalSize = const Size(390, 1600) * 3;
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(renewalsApp(cubit, tab: tab));
      await t.pump();
      await t.pump();
      return cubit;
    }

    testWidgets('counts, ending soon rows, names for members without their own name', (t) async {
      await pumpPage(t, FakeExpiredCubit(soon: soonSample, ended: expiredSample));
      expect(find.text('4'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('Ends today'), findsOneWidget);
      expect(find.text('Karan Joshi'), findsOneWidget); // name only on the login user
      expect(find.text('Remind'), findsNWidgets(4));
      expect(find.text('Renew'), findsNWidgets(4));
    });

    testWidgets('Expired tab', (t) async {
      await pumpPage(t, FakeExpiredCubit(soon: soonSample, ended: expiredSample), tab: 1);
      expect(find.text('Expired yesterday'), findsOneWidget);
      expect(find.textContaining('Expired on'), findsNWidgets(2));
      expect(find.text('Priya Sharma'), findsNothing);
    });

    testWidgets('ending soon: the sheet renews only (no Rejoin), with active plans only', (t) async {
      await pumpPage(t, FakeExpiredCubit(soon: soonSample, ended: expiredSample));
      await t.tap(find.text('Renew').first);
      await t.pumpAndSettle();
      expect(find.text('Renew membership'), findsOneWidget);
      expect(find.text('Rejoin'), findsNothing);
      expect(find.text('Quarterly'), findsWidgets);
      expect(find.text('Old Festival Offer'), findsNothing);
    });

    testWidgets('expired: Rejoin can be chosen', (t) async {
      await pumpPage(t, FakeExpiredCubit(soon: soonSample, ended: expiredSample), tab: 1);
      await t.tap(find.text('Renew').first); // Vikram, ended yesterday
      await t.pumpAndSettle();
      expect(find.text('Renew membership'), findsOneWidget); // short gap: Renew first
      expect(find.text('Rejoin'), findsOneWidget);
      await t.tap(find.text('Rejoin'));
      await t.pump();
      expect(find.text('Rejoin membership'), findsOneWidget);
    });

    testWidgets('Delete is in the menu', (t) async {
      await pumpPage(t, FakeExpiredCubit(soon: soonSample, ended: expiredSample));
      await t.tap(find.byTooltip('More').first);
      await t.pumpAndSettle();
      expect(find.text('Delete member'), findsOneWidget);
      expect(find.text('Call'), findsOneWidget);
    });

    testWidgets('empty tabs and a load error', (t) async {
      await pumpPage(t, FakeExpiredCubit());
      expect(find.text('No plans ending soon'), findsOneWidget);
    });

    testWidgets('load error: Retry', (t) async {
      final cubit = await pumpPage(t, FakeExpiredCubit(error: 'No internet connection'));
      expect(find.text('Could not load renewals'), findsOneWidget);
      final before = cubit.loads;
      await t.tap(find.text('Try again'));
      await t.pump();
      expect(cubit.loads, before + 1);
    });
  });

  group('renew sheet', () {
    Future<(RecordingRenewCubit, FakeExpiredCubit)> pumpSheet(WidgetTester t,
        {required DateTime expiry, bool allowRejoin = false}) async {
      t.view.physicalSize = const Size(390, 1400) * 3;
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final renew = RecordingRenewCubit();
      final lists = FakeExpiredCubit();
      await t.pumpWidget(MultiBlocProvider(
        providers: [
          BlocProvider<ExpiredPlanCubit>.value(value: lists),
          BlocProvider<PlanCubit>(create: (_) => FakePlanCubit()..getAllPlans()),
          BlocProvider<RenewMemberCubit>.value(value: renew),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => SizedBox(
                    height: 760,
                    child: RenewMemberPage(
                      memberId: 'm7',
                      expiryDate: expiry,
                      allowRejoin: allowRejoin,
                      memberName: 'Rohit Kumar',
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ));
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      return (renew, lists);
    }

    testWidgets('a long gap shows "counted from today" before saving', (t) async {
      final ended = DateTime.now().subtract(const Duration(days: 52));
      await pumpSheet(t, expiry: ended);
      expect(find.text('Pick a plan to see the new end date.'), findsOneWidget);
      await t.tap(find.text('1 Month').first);
      await t.pump();
      expect(find.textContaining('counted from today'), findsOneWidget);
    });

    testWidgets('renew sends plan and mode, refreshes the lists and closes', (t) async {
      final (renew, lists) = await pumpSheet(t, expiry: DateTime.now().add(const Duration(days: 3)));
      await t.tap(find.text('Quarterly'));
      await t.tap(find.text('UPI'));
      await t.pump();
      expect(find.textContaining('Added to the old end date'), findsOneWidget);
      await t.tap(find.text('Confirm renewal'));
      await t.pumpAndSettle();
      expect(renew.calls, ['renew m7 p3 upi']);
      expect(lists.loads, 1);
      expect(find.text('Membership renewed successfully'), findsOneWidget);
      expect(find.text('Confirm renewal'), findsNothing); // sheet closed
    });

    testWidgets('no plan picked: asks for one, sends nothing', (t) async {
      final (renew, _) = await pumpSheet(t, expiry: DateTime.now());
      await t.tap(find.text('Confirm renewal'));
      await t.pump();
      expect(find.text('Please select a plan'), findsOneWidget);
      expect(renew.calls, isEmpty);
    });

    testWidgets('a server error keeps the sheet open and says why', (t) async {
      final (renew, _) = await pumpSheet(t,
          expiry: DateTime.now().subtract(const Duration(days: 52)), allowRejoin: true);
      expect(find.text('Rejoin membership'), findsOneWidget); // long gap: Rejoin first
      await t.tap(find.text('1 Month').first);
      await t.tap(find.text('Confirm rejoin'));
      await t.pumpAndSettle();
      expect(renew.calls, ['rejoin m7 p1 cash']);
      expect(find.text('Member is already active'), findsOneWidget);
      expect(find.text('Confirm rejoin'), findsOneWidget);
    });
  });
}

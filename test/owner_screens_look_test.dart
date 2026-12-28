// The owner's daily screens in the new design (step 4.3, group 1): they fit a
// narrow phone with large text, long names and large amounts, nothing important
// is cut, and the bottom bar opens the right tab.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/dashboard_screen.dart';
import 'package:zymmanagement/owner/features/attendance/presentation/cubit/attendance_by_date_cubit.dart';
import 'package:zymmanagement/owner/features/attendance/presentation/cubit/attendance_cubit.dart';
import 'package:zymmanagement/owner/features/attendance/presentation/pages/attendance_by_date.dart';
import 'package:zymmanagement/owner/features/fee/cubit/member_fee_cubit.dart';
import 'package:zymmanagement/owner/features/home/presentation/cubit/owner_dashboard_cubit.dart';
import 'package:zymmanagement/owner/features/home/presentation/cubit/owner_dashboard_state.dart';
import 'package:zymmanagement/owner/features/home/presentation/pages/owner_dashboard_page.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/active_member_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/active_member_state.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/inactive_member_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/inactive_member_state.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/member_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/member_state.dart';
import 'package:zymmanagement/owner/features/profile/presentation/cubit/gym_profile_cubit.dart';
import 'package:zymmanagement/owner/features/profile/presentation/cubit/gym_profile_state.dart';
import 'package:zymmanagement/owner/models/owner_dashboard_response.dart';
import 'package:zymmanagement/theme/app_theme.dart';

import 'screens/attendance_screen_test.dart';
import 'screens/members_screen_test.dart';
import 'screens/owner_dashboard_screen_test.dart';
import 'screens/payments_screen_test.dart';
import 'screens/profile_screen_test.dart';
import 'screens/renewals_screen_test.dart' as renewals;
import 'screens/screenshot_helper.dart';

const long = 'Mohammed Abdul Rahman Siddiqui Venkatanarasimharajuvaripeta';

Widget home(OwnerDashboardState state) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: BlocProvider<OwnerDashboardCubit>(
        create: (_) => FakeDashboardCubit(state),
        child: const OwnerDashboardPage(),
      ),
    );

OwnerDashboardResponse bigDashboard() {
  final json = jsonDecode(jsonEncode(sample.toJson())) as Map<String, dynamic>;
  final data = json['data'] as Map;
  (data['gym'] as Map)['gymName'] = long;
  (data['stats'] as Map).addAll(<String, dynamic>{
    'totalMembers': 123456,
    'activeMembers': 123456,
    'presentInsideGym': 1234,
    'checkInsToday': 12345,
    'todayCollection': 123456789,
    'monthCollection': 1234567890,
  });
  for (final list in ['expiringMembers', 'recentCheckIns']) {
    for (final m in data[list] as List) {
      (m as Map)['name'] = long;
    }
  }
  return OwnerDashboardResponse.fromJson(json);
}

/// The whole owner app: the bottom bar with its four tabs.
Widget shell() => MultiBlocProvider(
      providers: [
        BlocProvider<OwnerDashboardCubit>(
            create: (_) => FakeDashboardCubit(
                OwnerDashboardLoaded(dashboardData: sample, isGymSetupComplete: true))),
        BlocProvider<MemberCubit>(create: (_) => FakeMemberCubit(loadedAll())),
        BlocProvider<ActiveMemberCubit>(
            create: (_) => FakeActiveCubit(
                ActiveMemberLoaded(members: sampleMembers, hasMore: false, total: 6))),
        BlocProvider<InActiveMemberCubit>(
            create: (_) => FakeInactiveCubit(const InActiveMemberLoaded(
                members: [], hasMore: false, inactiveAfterDays: 7, total: 0))),
        BlocProvider<MemberFeeCubit>(create: (_) => MemberFeeCubit()),
        BlocProvider<AttendanceCubit>(create: (_) => FakeAttendanceCubit(sampleVisits)),
        BlocProvider<GymProfileCubit>(
            create: (_) => FakeGymProfileCubit(GymProfileDataSuccess(profileWith()))),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const DashboardScreen(),
      ),
    );

void main() {
  setUpAll(loadRealFonts);

  group('fits', () {
    final pages = <String, Widget Function()>{
      'home': () =>
          home(OwnerDashboardLoaded(dashboardData: bigDashboard(), isGymSetupComplete: true)),
      'home, no gym': () =>
          home(OwnerDashboardLoaded(dashboardData: bigDashboard(), isGymSetupComplete: false)),
      'home, error': () => home(OwnerDashboardError('No internet connection. Please check it.')),
      'members': () => membersApp(FakeMemberCubit(loadedAll([
            member(long, '9800000001', 'active', 3, plan: long, months: 12),
            member(long, '', 'expired', -400, plan: '1 Year', months: 12),
          ], 123456))),
      'members, empty': () => membersApp(FakeMemberCubit(loadedAll(const [], 0))),
      'members, error': () => membersApp(FakeMemberCubit(const MemberError(long))),
      'attendance': () => attendanceApp(FakeAttendanceCubit([
            visit('1', long, (0, 1), flagged: true, source: 'manual'),
            visit('2', long, (0, 1), outAt: (0, 2), auto: true),
          ])),
      'attendance, empty': () => attendanceApp(FakeAttendanceCubit(const [])),
      'past day': () => MaterialApp(
            theme: AppTheme.lightTheme,
            home: BlocProvider<AttendanceByDateCubit>(
              create: (_) => FakeByDateCubit([
                visit('1', long, (10, 10), flagged: true, source: 'manual'),
                visit('2', long, (10, 10), outAt: (12, 45)),
              ]),
              child: AttendanceByDate(selectedDate: DateTime(2026, 12, 23)),
            ),
          ),
      'renewals': () => renewals.renewalsApp(renewals.FakeExpiredCubit(
          soon: [renewals.m('1', long, 4, plan: long)], ended: const [])),
      'renewals, expired': () => renewals.renewalsApp(
          renewals.FakeExpiredCubit(soon: const [], ended: [renewals.m('1', long, -500)]),
          tab: 1),
      'renewals, error': () => renewals.renewalsApp(renewals.FakeExpiredCubit(error: long)),
      'payments': () => paymentsApp(FakeTransactionCubit([
            pay('1', long, 123456789, 'new_membership', 'bank', long, at(0, 12, 45)),
          ], today: 1234567890, month: 1234567890)),
      'payments, empty': () => paymentsApp(FakeTransactionCubit(const [], today: 0, month: 0)),
      'bottom bar': shell,
    };
    for (final MapEntry(key: name, value: page) in pages.entries) {
      for (final (width, text) in [(320.0, 1.3), (390.0, 1.0)]) {
        testWidgets('$name, $width wide, text x$text', (t) async {
          usePhoneSize(t, size: Size(width, 700));
          t.platformDispatcher.textScaleFactorTestValue = text;
          addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
          await t.pumpWidget(page());
          await t.pump();
          await t.pump();
          expect(t.takeException(), isNull);
          // Down the page too: rows further down are built only then.
          final list = find.byType(Scrollable);
          for (var i = 0; i < 4; i++) {
            await t.drag(list.last, const Offset(0, -400), warnIfMissed: false);
            await t.pump();
          }
          expect(t.takeException(), isNull);
        });
      }
    }
  });

  group('nothing important is cut on a normal phone', () {
    void expectWhole(WidgetTester t, Finder f) {
      expect(f, findsWidgets);
      for (final e in f.evaluate()) {
        final p = e.renderObject! as RenderParagraph;
        expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
      }
    }

    testWidgets('the name of a flagged member', (t) async {
      usePhoneSize(t);
      await t.pumpWidget(attendanceApp(FakeAttendanceCubit(sampleVisits)));
      await t.pump();
      expectWhole(t, find.text('Priya Sharma'));
      expect(t.getSize(find.text('Priya Sharma')).height, lessThan(30)); // one line
      expect(t.getTopLeft(find.text('Flagged')).dy,
          greaterThan(t.getBottomLeft(find.text('Priya Sharma')).dy));
    });

    testWidgets('the time and plan of a payment', (t) async {
      usePhoneSize(t);
      await t.pumpWidget(paymentsApp(FakeTransactionCubit(samplePayments)));
      await t.pump();
      await t.pump();
      expectWhole(t, find.textContaining(RegExp(r'^\d+:\d\d [AP]M')));
    });

    testWidgets('the tabs of Members', (t) async {
      usePhoneSize(t);
      await t.pumpWidget(membersApp(FakeMemberCubit(loadedAll(sampleMembers, 1248))));
      await t.pump();
      expectWhole(t, find.text('Not visiting'));
    });
  });

  group('bottom bar', () {
    testWidgets('each tab opens its page, and Back on a tab goes home', (t) async {
      usePhoneSize(t);
      await t.pumpWidget(shell());
      await t.pump();
      expect(find.text('Inside the gym now'), findsOneWidget);
      for (final (tab, shows) in [
        ('Members', 'Everyone in your gym'),
        ('Attendance', 'Past days'),
        ('Profile', 'Rahul Verma'),
        ('Home', 'Inside the gym now'),
      ]) {
        await t.tap(find.text(tab).last);
        await t.pump();
        if (tab == 'Members') {
          await t.pump();
          expect(find.byTooltip('Import from Excel'), findsOneWidget);
        } else {
          expect(find.text(shows), findsWidgets, reason: tab);
        }
      }

      await t.tap(find.text('Attendance').last);
      await t.pump();
      await t.binding.handlePopRoute();
      await t.pump();
      expect(find.text('Inside the gym now'), findsOneWidget);
    });

    testWidgets('Back on Home asks before it closes the app', (t) async {
      usePhoneSize(t);
      await t.pumpWidget(shell());
      await t.pump();
      unawaited(t.binding.handlePopRoute()); // answered only by the dialog
      await t.pumpAndSettle();
      expect(find.text('Exit the app?'), findsOneWidget);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(find.text('Inside the gym now'), findsOneWidget);
    });
  });

  for (final (name, make, open) in <(String, Widget Function(), String?)>[
    ('shell_home', shell, null),
    ('shell_members', shell, 'Members'),
    ('shell_attendance', shell, 'Attendance'),
    ('members_error', () => membersApp(FakeMemberCubit(const MemberError('No internet connection. Please check and try again.'))), null),
    ('home_small_phone', () => home(OwnerDashboardLoaded(dashboardData: sample, isGymSetupComplete: true)), null),
    ('renewals_small_phone', () => renewals.renewalsApp(renewals.FakeExpiredCubit(soon: renewals.soonSample, ended: renewals.expiredSample)), null),
    ('payment_sheet', () => paymentsApp(FakeTransactionCubit(samplePayments)), 'Priya Sharma'),
  ]) {
    testWidgets('screenshot: $name', (t) async {
      final small = name.endsWith('small_phone');
      usePhoneSize(t, size: small ? const Size(320, 700) : const Size(390, 844));
      if (small) {
        t.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      }
      final key = GlobalKey();
      await t.pumpWidget(RepaintBoundary(key: key, child: make()));
      await t.pump();
      if (open != null) await t.tap(find.text(open).last);
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await savePng(t, key, name);
    }, skip: screenshotDir == null);
  }
}

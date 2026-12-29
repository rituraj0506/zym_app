// The member's Home, visits, weekly goal and scan result (step 4.4, part 2): they fit
// a narrow phone with large text, say the right thing in every state, and work with
// the answer of an older server.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:zymmanagement/user/api_service/fcm_service.dart';
import 'package:zymmanagement/user/dashboard_container.dart';
import 'package:zymmanagement/user/features/gyms/member_screens.dart';
import 'package:zymmanagement/user/features/home/presentation/cubit/user_dashboard_cubit.dart';
import 'package:zymmanagement/user/features/home/presentation/cubit/user_dashboard_state.dart';
import 'package:zymmanagement/user/features/home/presentation/pages/user_home_page.dart';
import 'package:zymmanagement/user/features/home/presentation/pages/visits_page.dart';
import 'package:zymmanagement/user/features/home/presentation/widgets/milestone_badge.dart';
import 'package:zymmanagement/user/features/profile/presentation/pages/user_profile_page.dart';
import 'package:zymmanagement/user/features/selfscan/presentation/pages/self_scan_page.dart';
import 'package:zymmanagement/user/model/user_dashboard_response.dart';
import 'package:zymmanagement/widgets/ui.dart';

import 'owner_screens_look_test.dart' show long;
import 'screens/member_home_screen_test.dart';
import 'screens/scan_helper.dart';
import 'screens/screenshot_helper.dart';
import 'two_gyms_test.dart' show Server;

const inAt = '2026-12-29T01:12:00.000Z';
const outAt = '2026-12-29T02:20:00.000Z';
const homePage = UserHomePage(now: sampleNow);

void main() {
  setUpAll(loadRealFonts);
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  Future<Server> open(WidgetTester t, Map<String, dynamic> data,
      {Widget page = homePage, Server? server, Size size = const Size(390, 1500)}) async {
    usePhoneSize(t, size: size);
    final s = server ?? memberServer(data);
    await t.pumpWidget(memberApp(page));
    await t.pumpAndSettle();
    return s;
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.tap(f);
    await t.pumpAndSettle();
  }

  UserDashboardCubit cubit(WidgetTester t) =>
      BlocProvider.of<UserDashboardCubit>(t.element(find.byType(Scaffold).first));

  /// Not awaited: in a test the answer only comes while pumping.
  Future<void> reload(WidgetTester t) async {
    cubit(t).fetchUserDashboard(forceRefresh: true).ignore();
    await t.pumpAndSettle();
  }

  group('fits', () {
    final names = homeData(name: long, gym: long, plan: long, daysLeft: 5, status: 'inactive');
    final cases = <String, (Map<String, dynamic>, Widget, Future<void> Function(WidgetTester)?)>{
      'home, long names': (names, homePage, null),
      'home, in': (homeData(checkIn: inAt), homePage, null),
      'home, done': (homeData(checkIn: inAt, checkOut: outAt), homePage, null),
      'home, ended': (homeData(daysLeft: -3, status: 'expired'), homePage, null),
      'home, no visits': (homeData(visits: noVisits), homePage, null),
      'home, goal of 7': (
        homeData(visits: {...someVisits, 'weeklyGoal': 7, 'weeksInARow': 104, 'total': 1204, 'nextMilestone': null}),
        homePage,
        null
      ),
      'home, old server': (homeData(visits: null), homePage, null),
      'weekly goal': (homeData(), homePage, (t) => tap(t, find.text('Change goal'))),
      'both tabs': (homeData(), const DashboardContainer(home: homePage), null),
      'visits': (homeData(), VisitsPage(today: DateTime(2026, 12, 29)), null),
    };
    for (final width in [320.0, 390.0]) {
      for (final e in cases.entries) {
        testWidgets('${e.key}, $width wide', (t) async {
          final (data, page, action) = e.value;
          if (width == 320) t.platformDispatcher.textScaleFactorTestValue = 1.3;
          addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
          await open(t, data, page: page, size: Size(width, 640));
          await action?.call(t);
          expect(t.takeException(), isNull);
          final list = find.byType(Scrollable);
          if (list.evaluate().isNotEmpty) {
            await t.drag(list.first, const Offset(0, -3000));
            await t.pumpAndSettle();
          }
          expect(t.takeException(), isNull);
        });
      }

      for (final badge in [true, false]) {
        testWidgets('scan result, badge: $badge, $width wide', (t) async {
          usePhoneSize(t, size: Size(width, 568));
          if (width == 320) t.platformDispatcher.textScaleFactorTestValue = 1.3;
          addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
          await scanGymQr(t, memberApp(const SelfScanPage()), memberServer(homeData(),
              scan: badge
                  ? (200, scanned(visits: 100, milestone: true))
                  : (403, {'success': false, 'type': 'x', 'message': '$long $long'})));
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
          expect(find.text('Done').hitTestable(), findsOneWidget);
        });
      }
    }
  });

  group("today's card", () {
    testWidgets('not in, in, done', (t) async {
      await open(t, homeData());
      expect(find.text('Not checked in yet'), findsOneWidget);
      expect(find.text('Scan to check in'), findsOneWidget);

      memberServer(homeData(checkIn: inAt));
      await reload(t);
      expect(find.textContaining('In since'), findsOneWidget);
      expect(find.text('Scan to check out'), findsOneWidget);

      memberServer(homeData(checkIn: inAt, checkOut: outAt));
      await reload(t);
      expect(find.text('Done for today'), findsOneWidget);
      expect(find.textContaining('Scan to'), findsNothing);
    });

    testWidgets("yesterday's visit, saved on the phone, is not shown as today's", (t) async {
      await open(t, homeData(checkIn: inAt, today: '2026-12-28'));
      expect(find.text('Not checked in yet'), findsOneWidget);
    });

    testWidgets('left open since yesterday: loaded again when the app is back', (t) async {
      final s = await open(t, homeData(today: '2026-12-28'));
      Future<void> comeBack() async {
        for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused, AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
          t.binding.handleAppLifecycleStateChanged(state);
        }
        await t.pumpAndSettle();
      }

      s.calls.clear();
      await comeBack();
      expect(s.calls, contains('GET /member-dashboard/summary'));

      memberServer(homeData());
      await reload(t);
      final today = memberServer(homeData());
      await comeBack();
      expect(today.calls, isEmpty);
    });
  });

  testWidgets('this week: goal, what is left, weeks in a row', (t) async {
    await open(t, homeData());
    expect(find.text('2 of 3 visits'), findsOneWidget);
    expect(find.text('Come once more this week to reach your goal.'), findsOneWidget);
    expect(find.text('4 weeks in a row'), findsOneWidget);

    memberServer(homeData(visits: {...someVisits, 'thisWeek': 4, 'weeksInARow': 1}));
    await reload(t);
    expect(find.text('4 visits, goal 3'), findsOneWidget);
    expect(find.text('Goal reached. Well done!'), findsOneWidget);
    expect(find.textContaining('in a row'), findsNothing);
  });

  testWidgets('a new member has no weeks and no badges', (t) async {
    await open(t, homeData(visits: noVisits));
    expect(find.textContaining('in a row'), findsNothing);
    expect(find.text('0 visits so far, 10 more for the next badge.'), findsOneWidget);
    expect(t.widgetList<MilestoneBadge>(find.byType(MilestoneBadge)).where((b) => b.earned), isEmpty);
  });

  group('the plan', () {
    for (final (days, text, message) in [
      (46, '46 days left', false),
      (8, '8 days left', false),
      (7, 'Plan ends in 7 days', true),
      (1, 'Plan ends tomorrow', true),
      (0, 'Your plan ends today', true),
      (-1, 'Your plan has ended', true),
      (null, 'No end date', false),
    ]) {
      testWidgets('$days days left', (t) async {
        await open(t, homeData(daysLeft: days));
        expect(find.text(text), findsOneWidget);
        expect(find.text('Message gym'), message ? findsOneWidget : findsNothing);
      });
    }

    testWidgets("without the gym's number there is no button", (t) async {
      await open(t, homeData(daysLeft: 3, phone: null));
      expect(find.text('Plan ends in 3 days'), findsOneWidget);
      expect(find.text('Message gym'), findsNothing);
    });

    test('the text for the gym', () {
      String text(int days) => renewMessage(MemberDetailsData.fromJson(homeData(daysLeft: days)));
      expect(text(5), startsWith('Hi Iron Fit Gym, this is Priya Sharma (9800000001). My plan ends on '));
      expect(text(-3), contains('My plan ended on '));
    });
  });

  testWidgets('an older server: Home works, without the new parts', (t) async {
    await open(t, homeData(visits: null, checkIn: inAt));
    expect(find.textContaining('In since'), findsOneWidget);
    expect(find.text('46 days left'), findsOneWidget);
    for (final gone in ['This week', 'Badges', 'All visits']) {
      expect(find.text(gone), findsNothing);
    }
  });

  testWidgets('Home opens from what is saved on the phone, with the visits', (t) async {
    final data = MemberDashBoardDetailsResponse.fromJson({'success': true, 'data': homeData()});
    SharedPreferences.setMockInitialValues({'dashboard_cache': jsonEncode(data.toJson())});
    await open(t, {}, server: () {
      final s = memberServer(homeData());
      s.answers['/member-dashboard/summary'] = () => (400, {'success': false, 'message': 'no'});
      return s;
    }());
    expect(find.text('2 of 3 visits'), findsOneWidget);
    expect(find.text('14 visits'), findsOneWidget);
  });

  testWidgets('a refresh keeps the page on the screen; a failed first load can be repeated', (t) async {
    final s = await open(t, homeData());
    final c = cubit(t);
    final states = <UserDashboardState>[];
    final sub = c.stream.listen(states.add);
    await reload(t);
    sub.cancel().ignore();
    expect(states.whereType<UserDashboardLoading>(), isEmpty);

    s.answers['/member-dashboard/summary'] = () => (400, {'success': false, 'message': 'no'});
    c.reset();
    await reload(t);
    expect(find.text("Couldn't load your home page"), findsOneWidget);
    memberServer(homeData());
    await tap(t, find.text('Try again'));
    expect(find.text('2 of 3 visits'), findsOneWidget);
  });

  group('weekly goal', () {
    testWidgets('is sent, and Home is loaded again', (t) async {
      final s = await open(t, homeData());
      await tap(t, find.text('Change goal'));
      await tap(t, find.text('5 days'));
      s.calls.clear();
      s.sent.clear();
      await tap(t, find.text('Save goal'));
      expect(s.calls, ['PUT /member-dashboard/weekly-goal', 'GET /member-dashboard/summary']);
      expect(s.sent.first, '{"goal":5}');
      expect(find.text('Weekly goal saved'), findsOneWidget);
      expect(find.text('Save goal'), findsNothing);
    });

    testWidgets('a refusal shows on the sheet, which stays', (t) async {
      final s = await open(t, homeData(),
          server: memberServer(homeData(), goal: (400, {'success': false, 'message': 'Not now'})));
      await tap(t, find.text('Change goal'));
      s.calls.clear();
      await tap(t, find.text('Save goal'));
      expect(find.text('Not now'), findsOneWidget);
      expect(find.text('Save goal'), findsOneWidget);
      expect(s.calls, ['PUT /member-dashboard/weekly-goal']);
    });
  });

  group('all visits', () {
    IconButton arrow(WidgetTester t, String tip) => t.widget(
        find.ancestor(of: find.byTooltip(tip), matching: find.byType(IconButton)).first);

    testWidgets('from Home; back to the first month, not past this one', (t) async {
      final s = await open(t, homeData());
      await tap(t, find.text('All visits'));
      expect(find.text('December 2026'), findsOneWidget);
      expect(find.text('7 visits'), findsOneWidget);
      expect(arrow(t, 'Month after').onPressed, isNull);

      s.answers['/member-dashboard/attendance'] =
          () => (200, {'success': true, 'data': visitsOf('2026-11', [2])});
      await tap(t, find.byTooltip('Month before'));
      expect(find.text('November 2026'), findsOneWidget);
      expect(find.text('1 visit'), findsOneWidget);

      s.answers['/member-dashboard/attendance'] =
          () => (200, {'success': true, 'data': visitsOf('2026-10', [])});
      await tap(t, find.byTooltip('Month before'));
      expect(find.text('No visits in this month'), findsOneWidget);
      expect(arrow(t, 'Month before').onPressed, isNull);

      // A month that was loaded is not asked for again.
      final asked = s.calls.length;
      await tap(t, find.byTooltip('Month after'));
      expect(find.text('1 visit'), findsOneWidget);
      expect(s.calls.length, asked);
    });

    testWidgets('a visit closed by the server at night has no time out', (t) async {
      memberServer(homeData());
      await open(t, homeData(), page: VisitsPage(today: DateTime(2026, 12, 29)));
      expect(find.textContaining(' to '), findsNWidgets(4));
      expect(find.textContaining('In at '), findsNWidgets(3));
    });

    testWidgets('a failed load can be repeated', (t) async {
      final s = memberServer(homeData());
      final good = s.answers['/member-dashboard/attendance']!;
      s.answers['/member-dashboard/attendance'] = () => (400, {'success': false, 'message': 'no'});
      await open(t, homeData(), page: VisitsPage(today: DateTime(2026, 12, 29)), server: s);
      expect(find.text("Couldn't load your visits"), findsOneWidget);
      s.answers['/member-dashboard/attendance'] = good;
      await tap(t, find.text('Try again'));
      expect(find.text('7 visits'), findsOneWidget);
    });
  });

  group('after a scan', () {
    Future<void> scan(WidgetTester t, Map<String, dynamic> answer) async {
      await scanGymQr(t, memberApp(const SelfScanPage()), memberServer(homeData(), scan: (200, answer)));
      await t.pumpAndSettle();
    }

    testWidgets('the number of the visit', (t) async {
      await scan(t, scanned(visits: 28));
      expect(find.text('Visit 28'), findsOneWidget);
      expect(find.byType(MilestoneBadge), findsNothing);
    });

    testWidgets('a badge', (t) async {
      await scan(t, scanned(visits: 25, milestone: true));
      expect(find.text('Visit 25: you earned a new badge!'), findsOneWidget);
      expect(find.byType(MilestoneBadge), findsOneWidget);
    });

    testWidgets('a check-out, and an older server, say nothing about visits', (t) async {
      await scan(t, scanned(out: true));
      expect(find.text('Checked out'), findsOneWidget);
      expect(find.textContaining('Visit'), findsNothing);
    });
  });

  group('the two tabs', () {
    final navProfile = find.byIcon(Icons.person_outline_rounded);

    testWidgets('Home stays where it was, and Profile is loaded only when opened', (t) async {
      final s = await open(t, homeData(),
          page: const DashboardContainer(home: homePage), size: const Size(390, 640));
      expect(s.calls, isNot(contains('GET /members/my-profile')));
      await t.drag(find.byType(ListView), const Offset(0, -300));
      await t.pumpAndSettle();
      double at() => t.state<ScrollableState>(find
          .descendant(of: find.byType(UserHomePage, skipOffstage: false), matching: find.byType(Scrollable, skipOffstage: false), skipOffstage: false)
          .first).position.pixels;
      final before = at();
      expect(before, greaterThan(0));

      await t.tap(navProfile.last);
      await t.pumpAndSettle();
      expect(find.byType(UserProfilePage), findsOneWidget);
      expect(s.calls, contains('GET /members/my-profile'));
      expect(FCMService.onNotificationReceived, isNotNull); // the bell goes on

      s.calls.clear();
      await t.tap(find.byIcon(Icons.home_outlined));
      await t.pumpAndSettle();
      expect(at(), before);
      expect(s.calls, contains('GET /member-dashboard/summary'));
    });

    testWidgets("a new Home keeps the bell when the last gym's Home closes", (t) async {
      await open(t, homeData());
      final context = t.element(find.byType(UserHomePage));
      forgetGym(context).ignore();
      await t.pump(const Duration(milliseconds: 100));
      Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute<void>(builder: (_) => homePage), (_) => false).ignore();
      await t.pumpAndSettle();
      expect(FCMService.onNotificationReceived, isNotNull);

      final s = memberServer(homeData());
      FCMService.onNotificationReceived!();
      await t.pumpAndSettle();
      expect(s.calls, unorderedEquals(['GET /member-dashboard/summary', 'GET /notification/my-notifications']));
    });
  });

  testWidgets('nothing of the last gym stays after choosing another', (t) async {
    await open(t, homeData());
    final context = t.element(find.byType(UserHomePage));
    forgetGym(context).ignore();
      await t.pump(const Duration(milliseconds: 100));
    await t.pump();
    for (final text in ['Iron Fit Gym', '2 of 3 visits', '46 days left']) {
      expect(find.text(text), findsNothing);
    }
    expect((await SharedPreferences.getInstance()).getString('dashboard_cache'), isNull);
  });

  test('the badges are the same as on the server', () => expect(milestones, [10, 25, 50, 100]));

  testWidgets('the bell shows how many are new', (t) async {
    await open(t, homeData());
    expect(find.byTooltip('Notifications, 1 new'), findsOneWidget);
    expect(find.widgetWithText(Badge, '1'), findsOneWidget);
    expect(find.byType(AppCard), findsWidgets);
  });
}

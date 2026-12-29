// Screenshots of the member's Home, visits and scan result with sample data (see
// screenshot_helper.dart), and the sample data for member_home_look_test.dart.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:zymmanagement/network/dio_client.dart';
import 'package:zymmanagement/theme/app_theme.dart';
import 'package:zymmanagement/user/dashboard_container.dart';
import 'package:zymmanagement/user/features/home/presentation/pages/user_home_page.dart';
import 'package:zymmanagement/user/features/home/presentation/pages/visits_page.dart';
import 'package:zymmanagement/user/features/selfscan/presentation/pages/self_scan_page.dart';
import 'package:zymmanagement/user/features/home/presentation/cubit/user_dashboard_cubit.dart';
import 'package:zymmanagement/user/features/notification/presentation/cubit/user_notification_cubit.dart';
import 'package:zymmanagement/user/features/profile/presentation/cubit/user_profile_cubit.dart';

import '../two_gyms_test.dart' show Server, profile;
import 'scan_helper.dart';
import 'screenshot_helper.dart';

/// The answer of /member-dashboard/summary on Tuesday, 29 Dec 2026. [visits] null: an
/// old server, without the new fields.
Map<String, dynamic> homeData({
  String name = 'Priya Sharma',
  String gym = 'Iron Fit Gym',
  String plan = '3 Months',
  int? daysLeft = 46,
  String status = 'active',
  String? checkIn,
  String? checkOut,
  String? phone = '9876543210',
  String today = '2026-12-29',
  Map<String, dynamic>? visits = someVisits,
}) =>
    {
      'member': {'_id': 'm', 'name': name, 'email': 'p@example.com', 'mobNo': '9800000001', 'memberStatus': status},
      'plan': {
        'planName': plan, 'price': 2500, 'daysLeft': daysLeft,
        'expiryDate': daysLeft == null
            ? null
            : DateTime.utc(2026, 12, 29 + daysLeft, 18, 29, 59).toIso8601String(),
      },
      'gym': {
        'gymName': gym, 'address': 'MG Road, Pune', 'openingTime': '05:30 AM', 'closingTime': '10:00 PM',
        if (visits != null) 'phone': phone,
      },
      'todayAttendance': {'checkedIn': checkIn != null, 'checkInTime': checkIn, 'checkOutTime': checkOut},
      'attendanceSummary': {'presentDays': 9, 'absentDays': 16, 'totalDaysCurrentMonth': 25},
      if (visits != null) ...{'today': today, 'visits': visits},
    };

const someVisits = {
  'total': 27, 'thisWeek': 2, 'weeklyGoal': 3, 'weeksInARow': 4, 'lastMilestone': 25, 'nextMilestone': 50,
  'daysThisMonth': [
    '2026-12-01', '2026-12-03', '2026-12-05', '2026-12-08', '2026-12-10', '2026-12-11',
    '2026-12-15', '2026-12-17', '2026-12-19', '2026-12-22', '2026-12-24', '2026-12-26',
    '2026-12-28', '2026-12-29',
  ],
};

const noVisits = {
  'total': 0, 'thisWeek': 0, 'weeklyGoal': 3, 'weeksInARow': 0, 'lastMilestone': null, 'nextMilestone': 10,
  'daysThisMonth': <String>[],
};

Map<String, dynamic> message({bool read = false}) =>
    {'_id': 'n', 'title': 'Gym closed', 'message': 'On Monday', 'isRead': read, 'createdAt': '2026-12-27T06:30:00.000Z'};

/// The answer of /member-dashboard/attendance.
Map<String, dynamic> visitsOf(String month, List<int> days, {String? firstMonth = '2026-10'}) => {
      'month': month, 'today': '2026-12-29', 'firstMonth': firstMonth,
      'days': [
        for (final (i, d) in days.indexed)
          {
            'day': '$month-${'$d'.padLeft(2, '0')}',
            'checkInTime': '$month-${'$d'.padLeft(2, '0')}T01:12:00.000Z',
            'checkOutTime': '$month-${'$d'.padLeft(2, '0')}T02:20:00.000Z',
            'autoCheckout': i.isOdd,
          },
      ],
    };

/// The answer to a scan. [visits]: how many it makes.
Map<String, dynamic> scanned({bool out = false, int? visits, bool milestone = false}) => {
      'success': true, 'type': out ? 'check-out' : 'check-in',
      'data': {
        'member': {'name': 'Priya Sharma'},
        'attendance': {'checkInTime': '2026-12-29T01:12:00.000Z', if (out) 'checkOutTime': '2026-12-29T02:20:00.000Z'},
        if (visits != null) 'visits': {'total': visits, 'isMilestone': milestone},
      },
    };

/// Noon on the day of the sample data.
DateTime sampleNow() => DateTime.utc(2026, 12, 29, 6, 30);

/// The server these pages talk to.
Server memberServer(Map<String, dynamic> home, {(int, Object)? goal, Map<String, dynamic>? month, (int, Object)? scan}) {
  final s = Server({
    '/member-dashboard/summary': () => (200, {'success': true, 'data': home}),
    '/member-dashboard/weekly-goal': () => goal ?? (200, {'success': true, 'data': {'weeklyGoal': 4}}),
    '/member-dashboard/attendance': () => (200, {
          'success': true, 'data': month ?? visitsOf('2026-12', [1, 3, 5, 8, 10, 28, 29]),
        }),
    '/attendance/self-scan': () => scan ?? (200, scanned(visits: 28)),
    '/notification/my-notifications': () => (200, {'success': true, 'data': [message(), message(read: true)]}),
    '/members/my-profile': () => profile('Iron Fit Gym', 1),
  });
  DioClient.dio.httpClientAdapter = s;
  return s;
}

Widget memberApp(Widget home) => MultiBlocProvider(
      providers: [
        BlocProvider<UserDashboardCubit>(create: (_) => UserDashboardCubit()),
        BlocProvider<UserNotificationCubit>(create: (_) => UserNotificationCubit()),
        BlocProvider<UserProfileCubit>(create: (_) => UserProfileCubit()),
      ],
      child: MaterialApp(
          debugShowCheckedModeBanner: false, theme: AppTheme.lightTheme, home: home),
    );

void main() {
  setUpAll(loadRealFonts);
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  final shots = <String, Map<String, dynamic>>{
    'home': homeData(),
    'home_in': homeData(checkIn: '2026-12-29T01:12:00.000Z', daysLeft: 5),
    'home_done': homeData(checkIn: '2026-12-29T01:12:00.000Z', checkOut: '2026-12-29T02:20:00.000Z'),
    'home_new_member': homeData(visits: noVisits),
    'home_ended': homeData(daysLeft: -3, status: 'expired'),
  };
  for (final e in shots.entries) {
    testWidgets(e.key, (t) async {
      usePhoneSize(t, size: const Size(390, 1500));
      memberServer(e.value);
      final key = GlobalKey();
      await t.pumpWidget(RepaintBoundary(
          key: key, child: memberApp(const DashboardContainer(home: UserHomePage(now: sampleNow)))));
      await t.pumpAndSettle();
      await savePng(t, key, e.key);
    }, skip: screenshotDir == null);
  }

  testWidgets('weekly goal, narrow phone with large text', (t) async {
    usePhoneSize(t, size: const Size(320, 844));
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    memberServer(homeData(name: 'Venkatanarasimharaju Siddiqui', daysLeft: 5));
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(
        key: key, child: memberApp(const DashboardContainer(home: UserHomePage(now: sampleNow)))));
    await t.pumpAndSettle();
    await savePng(t, key, 'home_narrow');
    await t.ensureVisible(find.text('Change goal'));
    await t.pumpAndSettle();
    await savePng(t, key, 'home_narrow_2');
    await t.tap(find.text('Change goal'));
    await t.pumpAndSettle();
    await savePng(t, key, 'weekly_goal');
  }, skip: screenshotDir == null);

  testWidgets('visits', (t) async {
    usePhoneSize(t);
    memberServer(homeData());
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: key, child: memberApp(VisitsPage(today: DateTime(2026, 12, 29)))));
    await t.pumpAndSettle();
    await savePng(t, key, 'visits');
  }, skip: screenshotDir == null);

  final scans = <String, (int, Object)>{
    'scan_in': (200, scanned(visits: 28)),
    'scan_badge': (200, scanned(visits: 25, milestone: true)),
    'scan_out': (200, scanned(out: true)),
    'scan_too_far': (403, {'success': false, 'type': 'too-far', 'message': 'You are 334 m from the gym. Please scan inside the gym.'}),
  };
  for (final e in scans.entries) {
    testWidgets(e.key, (t) async {
      usePhoneSize(t);
      final key = GlobalKey();
      await scanGymQr(t, RepaintBoundary(key: key, child: memberApp(const SelfScanPage())),
          memberServer(homeData(), scan: e.value));
      await t.pumpAndSettle();
      await savePng(t, key, e.key);
    }, skip: screenshotDir == null);
  }
}

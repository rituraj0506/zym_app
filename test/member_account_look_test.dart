// The member's Profile, Payments, notifications, Choose gym, bottom bar and exit
// question (step 4.4, part 3): they fit a narrow phone with large text, and do what
// they say.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:zymmanagement/network/secure_storge.dart';
import 'package:zymmanagement/owner/features/attendance/presentation/cubit/attendance_by_date_cubit.dart';
import 'package:zymmanagement/owner/features/attendance/presentation/cubit/attendance_cubit.dart';
import 'package:zymmanagement/owner/features/expiredplan/presentation/cubit/expired_plan_cubit.dart';
import 'package:zymmanagement/owner/features/fee/cubit/member_fee_cubit.dart';
import 'package:zymmanagement/owner/features/fee/cubit/transaction_details_cubit.dart';
import 'package:zymmanagement/owner/features/home/presentation/cubit/owner_dashboard_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/active_member_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/inactive_member_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/member_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/search_member_cubit.dart';
import 'package:zymmanagement/owner/features/plan/presentation/cubit/plan_cubit.dart';
import 'package:zymmanagement/owner/features/profile/presentation/cubit/gym_profile_cubit.dart';
import 'package:zymmanagement/owner/features/sendnotification/presentation/cubit/send_notification_cubit.dart';
import 'package:zymmanagement/theme/app_theme.dart';
import 'package:zymmanagement/user/dashboard_container.dart';
import 'package:zymmanagement/user/features/gyms/choose_gym_page.dart';
import 'package:zymmanagement/user/features/home/presentation/cubit/user_dashboard_cubit.dart';
import 'package:zymmanagement/user/features/home/presentation/pages/user_home_page.dart';
import 'package:zymmanagement/user/features/notification/presentation/cubit/user_notification_cubit.dart';
import 'package:zymmanagement/user/features/notification/presentation/pages/user_notifications_page.dart';
import 'package:zymmanagement/user/features/payments/my_payments_page.dart';
import 'package:zymmanagement/user/features/profile/presentation/cubit/user_profile_cubit.dart';
import 'package:zymmanagement/user/features/profile/presentation/pages/user_profile_page.dart';
import 'package:zymmanagement/widgets/ui.dart';

import 'owner_screens_look_test.dart' show long;
import 'screens/member_account_screen_test.dart';
import 'screens/member_home_screen_test.dart' show homeData, memberApp, sampleNow;
import 'screens/screenshot_helper.dart';
import 'two_gyms_test.dart' show Server, gym, gyms;

const app = DashboardContainer(home: UserHomePage(now: sampleNow));
final profileTab = find.byIcon(Icons.person_outline_rounded);

void main() {
  final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const permissions = MethodChannel('flutter.baseflow.com/permissions/methods');

  setUpAll(loadRealFonts);
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({'auth_token': 'tok', 'user_role': 'member'});
    SharedPreferences.setMockInitialValues({});
    messenger.setMockMethodCallHandler(permissions, null);
  });

  Future<Server> open(WidgetTester t, Widget page,
      {Server? server, Size size = const Size(390, 1400)}) async {
    usePhoneSize(t, size: size);
    final s = server ?? accountServer();
    await t.pumpWidget(memberApp(page));
    await t.pumpAndSettle();
    return s;
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  (int, Object) refused() => (400, {'success': false, 'message': 'Not now'});

  group('fits', () {
    final names = profileData(name: long, gymName: long, plan: long, status: 'expired');
    final cases = <String, (Widget, Server Function(), Future<void> Function(WidgetTester)?)>{
      'profile': (const UserProfilePage(), () => accountServer(profile: names), null),
      'profile, not loaded': (
        const UserProfilePage(),
        () => accountServer()..answers['/members/my-profile'] = refused,
        null
      ),
      'profile, log out?': (
        const UserProfilePage(),
        accountServer,
        (t) => tap(t, find.text('Log out')),
      ),
      'payments': (
        const MyPaymentsPage(),
        () => accountServer(payments: [payment(long, amount: 1234567.5, plan: long)]),
        null
      ),
      'no payments': (const MyPaymentsPage(), () => accountServer(payments: []), null),
      'notifications, off': (const UserNotificationsPage(), () {
        messenger.setMockMethodCallHandler(permissions, (_) async => 0);
        return accountServer(messages: [notice('n1', long, '$long $long')]);
      }, null),
      'no notifications, off': (const UserNotificationsPage(), () {
        messenger.setMockMethodCallHandler(permissions, (_) async => 0);
        return accountServer(messages: []);
      }, null),
      'choose gym': (const ChooseGymPage(), () {
        final s = accountServer();
        s.answers['/members/my-gyms'] =
            () => gyms([gym('a', long, current: true), gym('b', long, running: false, status: 'paused')]);
        return s;
      }, null),
      'exit?': (app, accountServer, (t) async {
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(find.text('Exit the app?'), findsOneWidget);
      }),
    };
    for (final width in [320.0, 390.0]) {
      for (final e in cases.entries) {
        testWidgets('${e.key}, $width wide', (t) async {
          final (page, server, action) = e.value;
          if (width == 320) t.platformDispatcher.textScaleFactorTestValue = 1.3;
          addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
          await open(t, page, server: server(), size: Size(width, 640));
          expect(t.takeException(), isNull);
          await action?.call(t);
          final list = find.byType(Scrollable);
          if (action == null && list.evaluate().isNotEmpty) {
            await t.drag(list.first, const Offset(0, -3000));
            await t.pumpAndSettle();
          }
          expect(t.takeException(), isNull);
        });
      }
    }
  });

  group('profile', () {
    testWidgets('membership, gym with hours, settings', (t) async {
      await open(t, app);
      await tap(t, profileTab);
      for (final text in [
        'Priya Sharma', '9800000001', 'Active', '3 Months', 'Valid till', '10 Mar 2026',
        '12, MG Road, Pune, Maharashtra, 411001', '05:30 AM to 10:00 PM', 'Message gym',
        'You are a member of 2 gyms', 'Voice on scan', 'Change password',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });

    testWidgets('an ended plan; one gym; no phone number of the gym', (t) async {
      await open(t, app,
          server: accountServer(
              profile: profileData(status: 'expired', gyms: 1), home: homeData(phone: null)));
      await tap(t, profileTab);
      expect(find.text('Plan ended'), findsOneWidget);
      expect(find.text('Ended on'), findsOneWidget);
      expect(find.text('Change gym'), findsNothing);
      expect(find.text('Message gym'), findsNothing);
    });

    testWidgets('an older server: no hours, and the Aadhaar number is not kept', (t) async {
      await open(t, const UserProfilePage(), server: accountServer(profile: profileData(oldServer: true)));
      expect(find.text('12, MG Road'), findsOneWidget);
      expect(find.textContaining(' to '), findsNothing);
      final saved = (await SharedPreferences.getInstance()).getString('cached_user_profile')!;
      expect(saved, isNot(contains('1234')));
      expect(saved, contains('MG Road'));
    });

    testWidgets('not loaded: says so, can be repeated, and logout stays', (t) async {
      final s = accountServer();
      final good = s.answers['/members/my-profile']!;
      s.answers['/members/my-profile'] = refused;
      await open(t, const UserProfilePage(), server: s);
      expect(find.text("Couldn't load your profile"), findsOneWidget);
      expect(find.text('Log out'), findsOneWidget);
      s.answers['/members/my-profile'] = good;
      await tap(t, find.text('Try again'));
      expect(find.text('Priya Sharma'), findsOneWidget);
    });
  });

  testWidgets('logout asks first, then forgets the member', (t) async {
    usePhoneSize(t, size: const Size(390, 1400));
    final s = accountServer();
    s.answers['/notification/clear-fcm-token'] = () => (200, {'success': true});
    final home = UserDashboardCubit();
    await t.pumpWidget(MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => OwnerDashboardCubit()),
        BlocProvider.value(value: home),
        BlocProvider(create: (_) => UserNotificationCubit()),
        BlocProvider(create: (_) => GymProfileCubit()),
        BlocProvider(create: (_) => PlanCubit()),
        BlocProvider(create: (_) => MemberCubit()),
        BlocProvider(create: (_) => SearchMemberCubit()),
        BlocProvider(create: (_) => ActiveMemberCubit()),
        BlocProvider(create: (_) => InActiveMemberCubit()),
        BlocProvider(create: (_) => UserProfileCubit()),
        BlocProvider(create: (_) => AttendanceCubit()),
        BlocProvider(create: (_) => ExpiredPlanCubit()),
        BlocProvider(create: (_) => AttendanceByDateCubit()),
        BlocProvider(create: (_) => SendNotificationCubit()),
        BlocProvider(create: (_) => MemberFeeCubit()),
        BlocProvider(create: (_) => TransactionDetailsCubit()),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: app,
        routes: {'/login': (_) => const Scaffold(body: Text('Login screen'))},
      ),
    ));
    await t.pumpAndSettle();
    await tap(t, profileTab);

    await tap(t, find.text('Log out'));
    await tap(t, find.text('Cancel'));
    expect(await SecureStorageService.getToken(), 'tok');

    await tap(t, find.text('Log out'));
    await tap(t, find.widgetWithText(FilledButton, 'Log out'));
    // Stopping the push messages ends outside the test's clock.
    for (var i = 0; i < 20 && find.text('Login screen').evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await t.pumpAndSettle();
    }
    expect(s.calls, contains('PUT /notification/clear-fcm-token'));
    expect(find.text('Login screen'), findsOneWidget);
    expect(await SecureStorageService.getToken(), isNull);
    expect(home.userDashboardResponse, isNull);
    final prefs = await SharedPreferences.getInstance();
    expect([prefs.getString('dashboard_cache'), prefs.getString('cached_user_profile')], [null, null]);
  });

  group('payments', () {
    testWidgets('from Profile; amount, plan, days, receipt', (t) async {
      final s = await open(t, app);
      await tap(t, profileTab);
      await tap(t, find.text('Payments'));
      expect(s.calls.last, 'GET /payment/my');
      for (final text in ['₹2,500', '₹1,499.50', 'UPI', 'Cash', 'Receipt no. REC-1']) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text('Paid on 14 Nov 2026'), findsNWidgets(2));
      expect(find.textContaining('not listed'), findsOneWidget);
    });

    testWidgets('the receipt of that payment is asked for, once', (t) async {
      final s = accountServer();
      s.answers['/payment/my/receipt-pdf/2'] = () => (404, {'success': false, 'message': 'Receipt not found'});
      await open(t, const MyPaymentsPage(), server: s);
      s.calls.clear();
      final share = find.text('Share receipt').last;
      await t.tap(share);
      await t.tap(share);
      await t.pumpAndSettle();
      expect(s.calls, ['GET /payment/my/receipt-pdf/2']);
      expect(find.text('Could not get the receipt. Please try again.'), findsOneWidget);
    });

    testWidgets('none yet, and a failed load', (t) async {
      final s = accountServer(payments: []);
      final good = s.answers['/payment/my']!;
      s.answers['/payment/my'] = refused;
      await open(t, const MyPaymentsPage(), server: s);
      expect(find.text("Couldn't load your payments"), findsOneWidget);
      s.answers['/payment/my'] = good;
      await tap(t, find.text('Try again'));
      expect(find.text('No payments yet'), findsOneWidget);
    });
  });

  group('notifications', () {
    testWidgets('read one, read all', (t) async {
      final s = await open(t, const UserNotificationsPage());
      expect(find.text('New'), findsOneWidget);
      await tap(t, find.text('Gym closed on Monday'));
      expect(s.calls.last, 'PUT /notification/n1/read');
      expect(find.text('New'), findsNothing);
      expect(find.text('Mark all read'), findsNothing);

      await open(t, const SizedBox());
      final again = await open(t, const UserNotificationsPage());
      await tap(t, find.text('Mark all read'));
      expect(again.calls.last, 'PUT /notification/mark-all-read');
      expect(find.text('New'), findsNothing);
    });

    testWidgets('a failed refresh leaves the messages on the screen', (t) async {
      final s = await open(t, const UserNotificationsPage());
      s.answers['/notification/my-notifications'] = refused;
      await t.fling(find.text('Your plan ends soon'), const Offset(0, 500), 1000);
      await t.pumpAndSettle();
      expect(find.text('Gym closed on Monday'), findsOneWidget);
    });

    testWidgets('turned off on the phone: says so, until "Not now"', (t) async {
      messenger.setMockMethodCallHandler(permissions, (_) async => 0);
      await open(t, const UserNotificationsPage());
      expect(find.text('Notifications are off'), findsOneWidget);
      await tap(t, find.text('Not now'));
      expect(find.text('Notifications are off'), findsNothing);
    });

    test('the time', () {
      final now = DateTime(2026, 12, 29, 10);
      String at(DateTime d) => notificationTime(d, now);
      expect(at(DateTime(2026, 12, 29, 9, 59, 50)), 'Just now');
      expect(at(DateTime(2026, 12, 29, 9, 55)), '5 min ago');
      expect(at(DateTime(2026, 12, 29, 7)), '3 h ago');
      expect(at(DateTime(2026, 12, 28, 18, 30)), 'Yesterday, 6:30 PM');
      expect(at(DateTime(2026, 11, 27, 18, 30)), '27 Nov 2026');
      // A server's time is read as this phone's
      expect(at(DateTime(2026, 11, 27, 0, 30).toUtc()), '27 Nov 2026');
    });
  });

  testWidgets('Back: from Profile to Home, then asks, then closes the app', (t) async {
    final closed = <String>[];
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.pop') closed.add(call.method);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    Future<void> back() async {
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
    }

    await open(t, app);
    int tab() => t.widget<AppBottomBar>(find.byType(AppBottomBar)).selected;
    await tap(t, profileTab);
    expect(tab(), 1);
    await back();
    expect(tab(), 0);

    await back();
    await tap(t, find.text('Cancel'));
    expect(closed, isEmpty);
    await back();
    await tap(t, find.text('Exit'));
    expect(closed, ['SystemNavigator.pop']);
    expect(find.byType(DashboardContainer), findsOneWidget); // not an empty screen
  });
}

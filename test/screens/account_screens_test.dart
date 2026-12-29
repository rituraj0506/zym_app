// Screenshots of login, first password, paused, splash, Help, Send notice and
// Check-in QR with sample data (see screenshot_helper.dart).
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/account_paused_page.dart';
import 'package:zymmanagement/first_password_page.dart';
import 'package:zymmanagement/login_screen.dart';
import 'package:zymmanagement/network/account_pause.dart';
import 'package:zymmanagement/network/dio_client.dart';
import 'package:zymmanagement/owner/features/home/presentation/cubit/owner_dashboard_cubit.dart';
import 'package:zymmanagement/owner/features/profile/presentation/cubit/gym_profile_cubit.dart';
import 'package:zymmanagement/owner/features/profile/presentation/cubit/gym_profile_state.dart';
import 'package:zymmanagement/owner/features/profile/presentation/pages/help_and_support_page.dart';
import 'package:zymmanagement/owner/features/selfscan/presentation/pages/gym_attendance_settings_page.dart';
import 'package:zymmanagement/owner/features/sendnotification/presentation/cubit/send_notification_cubit.dart';
import 'package:zymmanagement/owner/features/sendnotification/presentation/pages/send_notification_page.dart';
import 'package:zymmanagement/splash_screen.dart';
import 'package:zymmanagement/theme/app_theme.dart';

import '../two_gyms_test.dart' show Server;
import 'gym_pages_screen_test.dart' show fullGym;
import 'screenshot_helper.dart';

Map<String, dynamic> qrSettings({String name = 'Iron Fit Gym', bool location = true, int version = 2}) => {
      'gymName': name, 'qr': 'GYMFLOW:g1:$version', 'qrVersion': version, 'radiusM': 150,
      'location': location ? {'lat': 18.52, 'lng': 73.85} : null,
    };

List<Map<String, dynamic>> notices({String title = 'Gym closed on Monday', String text = 'We are closed for Holi. See you on Tuesday at 5:30 AM.'}) => [
      {'_id': 'n1', 'title': title, 'message': text, 'targetType': 'all', 'sentCount': 42, 'createdAt': '2026-12-27T06:30:00.000Z'},
      {'_id': 'n2', 'title': title, 'message': text, 'targetType': 'expiringSoon', 'sentCount': 1, 'createdAt': '2026-12-20T12:00:00.000Z'},
    ];

/// The server these pages talk to. [refuse] is the answer to everything that saves.
Server accountServer({
  List<Map<String, dynamic>>? history,
  Map<String, dynamic>? qr,
  (int, Object)? login,
  (int, Object) save = const (400, {'success': false, 'message': 'stop here'}),
}) {
  final s = Server({
    '/users/login': () => login ?? save,
    '/users/change-password': () => save,
    '/notification/send': () => save,
    '/notification/history': () => (200, {'success': true, 'data': history ?? notices()}),
    '/gym-profile/attendance-settings': () => (200, {'success': true, 'data': qr ?? qrSettings()}),
    '/gym-profile/attendance-qr/rotate': () =>
        (200, {'success': true, 'message': 'New QR is ready', 'data': qrSettings(version: 3)}),
  });
  DioClient.dio.httpClientAdapter = s;
  return s;
}

Widget accountApp(Widget home, {GymProfileState? gym}) => MultiBlocProvider(
      providers: [
        BlocProvider<GymProfileCubit>(
            create: (_) => GymProfileCubit()..emit(gym ?? GymProfileDataSuccess(fullGym()))),
        BlocProvider<OwnerDashboardCubit>(create: (_) => OwnerDashboardCubit()),
        BlocProvider<SendNotificationCubit>(create: (_) => SendNotificationCubit()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: home,
        routes: {'/login': (_) => const Scaffold(body: Text('Login screen'))},
      ),
    );

const firstPassword =
    FirstPasswordPage(token: 't', role: 'member', temporaryPassword: '48271936');

const expiredLogin = (403, {
  'success': false,
  'isSubscriptionExpired': true,
  'supportNumber': '9999999999',
  'message': 'Your subscription has expired. Contact superadmin.',
});

Widget pausedApp({required bool owner}) {
  AccountPause.current.value = owner
      ? const AccountPause(
          message: 'Your subscription has expired. Contact superadmin.',
          canRenew: true,
          supportNumber: '9999999999')
      : const AccountPause(message: 'Gym subscription expired. Contact gym owner.');
  addTearDown(() => AccountPause.current.value = null);
  return accountApp(const AccountPausedGate(child: Scaffold()));
}

Future<void> openExpiredSheet(WidgetTester t) async {
  await t.enterText(find.byType(TextField).first, '9876543210');
  await t.enterText(find.byType(TextField).last, 'mine-123');
  await t.tap(find.text('Login'));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadRealFonts);
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  final cases = <String, (Widget Function(), Future<void> Function(WidgetTester)?)>{
    'login': (() => accountApp(const LoginScreen()), null),
    'login_empty': (
      () => accountApp(const LoginScreen()),
      (t) async => t.tap(find.text('Login')),
    ),
    'login_expired': (() => accountApp(const LoginScreen()), openExpiredSheet),
    'first_password': (() => accountApp(firstPassword), null),
    'paused_owner': (() => pausedApp(owner: true), null),
    'paused_member': (() => pausedApp(owner: false), null),
    'splash': (() => accountApp(const SplashScreen()), null),
    'help': (() => accountApp(const HelpAndSupportPage()), null),
    'help_open': (
      () => accountApp(const HelpAndSupportPage()),
      (t) async {
        await t.ensureVisible(find.text('How do I add a new member?'));
        await t.pump();
        await t.tap(find.text('How do I add a new member?'));
      }
    ),
    'send_notice': (() => accountApp(const SendNotificationPage()), null),
    'send_notice_history': (
      () => accountApp(const SendNotificationPage()),
      (t) async => t.tap(find.byType(Tab).last),
    ),
    'checkin_qr': (() => accountApp(const GymAttendanceSettingsPage()), null),
  };
  for (final MapEntry(key: name, value: (make, then)) in cases.entries) {
    testWidgets('screenshot: $name', (t) async {
      usePhoneSize(t);
      accountServer(login: expiredLogin);
      final key = GlobalKey();
      await t.pumpWidget(RepaintBoundary(key: key, child: make()));
      await t.runAsync(() => precacheImage(
          const AssetImage('asset/gymflow_logo.png'), key.currentContext!));
      await t.pump(const Duration(milliseconds: 300));
      await then?.call(t);
      await t.pump(const Duration(milliseconds: 300));
      await t.pump(const Duration(milliseconds: 300));
      await savePng(t, key, name);
      await t.pump(const Duration(seconds: 5)); // the splash's timer
    }, skip: screenshotDir == null);
  }
}

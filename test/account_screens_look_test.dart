// Profile, passwords, Help, Send notice, Check-in QR, login, paused and splash in
// the new design (step 4.3, group 4): they fit a narrow phone with large text and
// with the keyboard open; mistakes show at their field; a notice is asked about first.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/login_screen.dart';
import 'package:zymmanagement/network/dio_client.dart';
import 'package:zymmanagement/owner/features/profile/presentation/cubit/gym_profile_state.dart';
import 'package:zymmanagement/owner/features/profile/presentation/pages/change_password_page.dart';
import 'package:zymmanagement/owner/features/profile/presentation/pages/help_and_support_page.dart';
import 'package:zymmanagement/owner/features/selfscan/presentation/pages/gym_attendance_settings_page.dart';
import 'package:zymmanagement/owner/features/sendnotification/presentation/pages/send_notification_page.dart';
import 'package:zymmanagement/splash_screen.dart';
import 'package:zymmanagement/utils/app_version.dart';
import 'package:zymmanagement/widgets/ui.dart';

import 'owner_screens_look_test.dart' show long;
import 'plan_and_gym_screens_look_test.dart' show longGym;
import 'screens/account_screens_test.dart';
import 'screens/profile_screen_test.dart' show FakeGymProfileCubit, profileApp, profileWith;
import 'screens/screenshot_helper.dart';
import 'two_gyms_test.dart' show Server;

void main() {
  setUpAll(loadRealFonts);
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  final sendButton = find.widgetWithText(AppButton, 'Send notice');

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<Server> open(WidgetTester t, Widget page, {Server? server}) async {
    usePhoneSize(t, size: const Size(390, 1000));
    final s = server ?? accountServer();
    await t.pumpWidget(accountApp(page));
    await t.pumpAndSettle();
    s.calls.clear();
    return s;
  }

  Future<void> type(WidgetTester t, List<String> texts) async {
    for (final (i, text) in texts.indexed) {
      await t.enterText(find.byType(TextField).at(i), text);
    }
    await t.pump();
  }

  group('fits', () {
    final gym = GymProfileDataSuccess(longGym);
    final cases = <String, (Widget Function(), Future<void> Function(WidgetTester)?)>{
      'profile': (() => profileApp(FakeGymProfileCubit(gym)), null),
      'profile, ending': (
        () => profileApp(FakeGymProfileCubit(GymProfileDataSuccess(profileWith(subscriptionDays: 4)))),
        null
      ),
      'profile, error': (() => profileApp(FakeGymProfileCubit(GymProfileError('x'))), null),
      'change password, mistakes': (
        () => accountApp(const ChangePasswordPage()),
        (t) => tap(t, find.text('Update password')),
      ),
      'help, all open': (
        () => accountApp(const HelpAndSupportPage(), gym: gym),
        (t) async {
          await t.scrollUntilVisible(find.textContaining('add a new member'), 100);
          await t.pumpAndSettle();
          await tap(t, find.textContaining('add a new member'));
        }
      ),
      'notice, mistakes': (
        () => accountApp(const SendNotificationPage(), gym: gym),
        (t) => tap(t, sendButton),
      ),
      'notice, question': (
        () => accountApp(const SendNotificationPage(), gym: gym),
        (t) async {
          await type(t, [long, '$long $long $long']);
          await tap(t, sendButton);
          expect(find.text('Send this notice?'), findsOneWidget);
        }
      ),
      'notices sent': (
        () => accountApp(const SendNotificationPage()),
        (t) => tap(t, find.text('Sent')),
      ),
      'check-in QR': (() => accountApp(const GymAttendanceSettingsPage()), null),
      'login, mistakes': (() => accountApp(const LoginScreen()), (t) async {
        await t.ensureVisible(find.text('Login'));
        await tap(t, find.text('Login'));
      }),
      'login, subscription ended': (() => accountApp(const LoginScreen()), (t) async {
        await t.ensureVisible(find.text('Login'));
        await type(t, ['9876543210', 'mine-123']);
        await t.ensureVisible(find.text('Login'));
        await tap(t, find.text('Login'));
        expect(find.text('Your GymFlow subscription has ended'), findsOneWidget);
      }),
      'first password, mistakes': (
        () => accountApp(firstPassword),
        (t) => tap(t, find.text('Save and continue')),
      ),
      'paused, owner': (() => pausedApp(owner: true), null),
      'paused, member': (() => pausedApp(owner: false), null),
      'splash': (() => accountApp(const SplashScreen()), null),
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
          accountServer(
            login: expiredLogin,
            history: notices(title: long, text: '$long $long'),
            qr: qrSettings(name: long, location: false),
          );
          await t.pumpWidget(make());
          await t.pump(const Duration(milliseconds: 500)); // before the splash is over
          expect(t.takeException(), isNull);
          await t.pumpAndSettle();
          await then?.call(t);
          t.view.viewInsets = FakeViewPadding(bottom: keyboard * 3);
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
          for (var i = 0; i < 6; i++) {
            final scroll = find.byType(Scrollable);
            if (scroll.evaluate().isEmpty) break;
            await t.drag(scroll.first, const Offset(0, -300), warnIfMissed: false);
            await t.pump();
          }
          await t.pump(const Duration(seconds: 1)); // the splash's timer
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
        });
      }
    }
  });

  group('send notice', () {
    testWidgets('missing title and message show at their fields; nothing is asked', (t) async {
      final s = await open(t, const SendNotificationPage());
      await tap(t, sendButton);
      expect(find.text('Enter a title'), findsOneWidget);
      expect(find.text('Enter a message'), findsOneWidget);
      expect(find.text('Send this notice?'), findsNothing);
      expect(s.calls, isEmpty);
    });

    testWidgets('the question names gym, group and text; Go back sends nothing', (t) async {
      final s = await open(t, const SendNotificationPage());
      await tap(t, find.text('Expired members'));
      await type(t, ['Holi', 'Closed on Monday']);
      await tap(t, sendButton);
      final question = find.textContaining('To: Expired members of Iron Fit Gym');
      expect(question, findsOneWidget);
      expect(t.widget<Text>(question).data, contains('Holi\nClosed on Monday'));
      await tap(t, find.text('Go back'));
      expect(s.calls, isEmpty);
      expect(find.text('Closed on Monday'), findsOneWidget); // still there to change
    });

    testWidgets('a double tap asks once and sends once; then the form is empty', (t) async {
      final answer = Completer<(int, Object)>();
      final s = Server({
        '/notification/send': () => answer.future,
        '/notification/history': () => (200, {'success': true, 'data': notices()}),
      });
      DioClient.dio.httpClientAdapter = s;
      await open(t, const SendNotificationPage(), server: s);
      await type(t, ['Holi', 'Closed']);
      await t.tap(sendButton);
      await t.tap(sendButton, warnIfMissed: false);
      await t.pumpAndSettle();
      expect(find.text('Send this notice?'), findsOneWidget);
      await t.tap(find.text('Send'));
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(sendButton, warnIfMissed: false); // waiting for the answer
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('Send this notice?'), findsNothing);
      expect(s.calls, ['POST /notification/send']);
      answer.complete((200, {'success': true}));
      await t.pumpAndSettle();
      expect(find.text('Notice sent'), findsOneWidget);
      expect(find.text('Holi'), findsNothing);
      expect(find.text('Enter a title'), findsNothing);
      expect(s.calls.last, 'GET /notification/history');
    });

    testWidgets('what was sent: phones, group, and the time here (not UTC)', (t) async {
      await open(t, const SendNotificationPage());
      await type(t, ['Half written']);
      await tap(t, find.text('Sent'));
      final local = DateTime.utc(2026, 12, 27, 6, 30).toLocal();
      final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
      expect(find.textContaining('Sent to 42 phones \u00B7 ${local.day} Dec 2026, $hour:'), findsOneWidget);
      expect(find.textContaining('Sent to 1 phone \u00B7'), findsOneWidget);
      expect(find.text('Ending in 7 days'), findsOneWidget);
      expect(sendButton, findsNothing);
      await tap(t, find.text('New notice'));
      expect(find.text('Half written'), findsOneWidget);
    });
  });

  testWidgets('New QR warns about printed copies; Cancel keeps the QR', (t) async {
    final s = await open(t, const GymAttendanceSettingsPage());
    await tap(t, find.text('New QR'));
    expect(find.textContaining('including every printed copy'), findsOneWidget);
    await tap(t, find.text('Cancel'));
    expect(s.calls, isEmpty);
  });

  group('passwords', () {
    testWidgets('change password: each mistake at its field, nothing sent', (t) async {
      final s = await open(t, const ChangePasswordPage());
      await tap(t, find.text('Update password'));
      expect(find.text('Enter your current password'), findsOneWidget);
      expect(find.text('Use at least 6 characters'), findsOneWidget);
      await type(t, ['old-123', 'old-123', 'new-124']);
      await tap(t, find.text('Update password'));
      expect(find.text('Choose a password other than the current one'), findsOneWidget);
      expect(find.text('The two passwords are not the same'), findsOneWidget);
      expect(s.calls, isEmpty);
    });

    testWidgets('change password: a refusal shows and the page stays', (t) async {
      await open(t, const ChangePasswordPage(),
          server: accountServer(save: (400, {'success': false, 'message': 'Current password is incorrect'})));
      await type(t, ['old-123', 'new-123', 'new-123']);
      await tap(t, find.text('Update password'));
      expect(find.text('Current password is incorrect'), findsOneWidget);
      expect(find.byType(ChangePasswordPage), findsOneWidget);
    });

    testWidgets('hidden until the eye is pressed', (t) async {
      await open(t, const LoginScreen());
      bool hidden() => t.widget<TextField>(find.byType(TextField).last).obscureText;
      expect(hidden(), isTrue);
      await tap(t, find.byTooltip('Show password'));
      expect(hidden(), isFalse);
    });
  });

  group('login', () {
    testWidgets('missing fields say so and nothing is sent', (t) async {
      final s = await open(t, const LoginScreen());
      await tap(t, find.text('Login'));
      expect(find.text('Enter your mobile number or email'), findsOneWidget);
      expect(find.text('Enter your password'), findsOneWidget);
      expect(s.calls, isEmpty);
    });

    testWidgets('a refusal shows above the button and goes with the next try', (t) async {
      await open(t, const LoginScreen(),
          server: accountServer(login: (400, {'success': false, 'message': 'Invalid password'})));
      await type(t, ['9876543210', 'wrong-1']);
      await tap(t, find.text('Login'));
      expect(find.widgetWithText(AppNote, 'Invalid password'), findsOneWidget);
      expect(t.getBottomLeft(find.byType(AppNote)).dy, lessThan(t.getTopLeft(find.byType(AppButton)).dy));
      accountServer(login: expiredLogin);
      await tap(t, find.text('Login'));
      expect(find.text('Invalid password'), findsNothing);
      expect(find.text('Renew on WhatsApp'), findsOneWidget);
      expect(find.textContaining('9999999999'), findsOneWidget);
      expect(find.textContaining(RegExp('super ?admin', caseSensitive: false)), findsNothing);
    });

    testWidgets('the splash goes on after about a second', (t) async {
      usePhoneSize(t);
      await t.pumpWidget(accountApp(const SplashScreen()));
      await t.pump(const Duration(milliseconds: 800));
      expect(find.byType(SplashScreen), findsOneWidget);
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
      expect(find.text('Login screen'), findsOneWidget);
    });
  });

  testWidgets('help promises no 24/7 and names buttons that exist', (t) async {
    usePhoneSize(t, size: const Size(390, 2400));
    await t.pumpWidget(accountApp(const HelpAndSupportPage()));
    for (final tile in find.byType(ExpansionTile).evaluate().toList()) {
      await tap(t, find.byWidget(tile.widget));
    }
    final page = [for (final e in find.byType(Text).evaluate()) (e.widget as Text).data ?? ''].join('\n');
    expect(page, isNot(contains('24/7')));
    expect(page, contains('Mon - Sat'));
    expect(page, contains('version $appVersion'));

    final code = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File && f.path.endsWith('.dart') && !f.path.contains('help_and_support')) f.readAsStringSync()
    ].join('\n');
    final named = RegExp("'([A-Z][^'\n]+)'").allMatches(page).map((m) => m[1]!).toSet()
      ..remove('My Gym');
    expect(named, containsAll(['Add member', 'Save member', 'Share receipt', 'Plans', 'Add plan']));
    for (final name in named) {
      expect(code, matches(RegExp('[\'"]${RegExp.escape(name)}')), reason: name);
    }
  });

  test('the version shown is the one in pubspec.yaml', () {
    final version = RegExp(r'^version: ([\d.]+)', multiLine: true)
        .firstMatch(File('pubspec.yaml').readAsStringSync())![1];
    expect(appVersion, version);
  });

  testWidgets('log out: says how to log in again', (t) async {
    usePhoneSize(t, size: const Size(390, 1400));
    await t.pumpWidget(profileApp(FakeGymProfileCubit(GymProfileDataSuccess(profileWith()))));
    await t.pumpAndSettle();
    await tap(t, find.text('Log out'));
    expect(find.textContaining('mobile number or email'), findsOneWidget);
  });
}

// What login, passwords, Send notice and Check-in QR send to the server (written
// against the old pages, step 4.3 group 4): the new design may not change it. New since then: a notice is asked about first.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/login_screen.dart';
import 'package:zymmanagement/owner/features/profile/presentation/pages/change_password_page.dart';
import 'package:zymmanagement/owner/features/selfscan/presentation/pages/gym_attendance_settings_page.dart';
import 'package:zymmanagement/owner/features/sendnotification/presentation/pages/send_notification_page.dart';
import 'package:zymmanagement/widgets/ui.dart';

import 'screens/account_screens_test.dart';
import 'two_gyms_test.dart' show Server;

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  Future<Server> open(WidgetTester t, Widget page) async {
    t.view.physicalSize = const Size(1000, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = accountServer();
    await t.pumpWidget(accountApp(page));
    await t.pumpAndSettle();
    s.calls.clear();
    s.sent.clear();
    return s;
  }

  Future<void> type(WidgetTester t, List<String> texts) async {
    for (final (i, text) in texts.indexed) {
      await t.enterText(find.byType(TextField).at(i), text);
    }
    await t.pump();
  }

  Future<void> tap(WidgetTester t, String text) async {
    await t.tap(find.text(text).last);
    await t.pumpAndSettle();
  }

  testWidgets('login', (t) async {
    final s = await open(t, const LoginScreen());
    await type(t, [' Rahul@IronFit.in ', ' mine-123 ']);
    await tap(t, 'Login');
    expect(s.calls, ['POST /users/login']);
    expect(jsonDecode(s.sent.single), {'email': 'Rahul@IronFit.in', 'password': 'mine-123'});
  });

  testWidgets('first password', (t) async {
    final s = await open(t, firstPassword);
    await type(t, [' mine-123 ', 'mine-123']);
    await tap(t, 'Save and continue');
    expect(s.calls, ['PUT /users/change-password']);
    expect(jsonDecode(s.sent.single), {'currentPassword': '48271936', 'newPassword': 'mine-123'});
  });

  testWidgets('change password', (t) async {
    final s = await open(t, const ChangePasswordPage());
    await type(t, [' old-123 ', ' new-123 ', 'new-123']);
    await tap(t, 'Update password');
    expect(s.calls, ['PUT /users/change-password']);
    expect(jsonDecode(s.sent.single), {'currentPassword': 'old-123', 'newPassword': 'new-123'});
  });

  for (final (chip, target) in [
    ('All members', 'all'),
    ('Active members', 'active'),
    ('Ending in 7 days', 'expiringSoon'),
    ('Expired members', 'expired'),
  ]) {
    testWidgets('a notice to $target', (t) async {
      final s = await open(t, const SendNotificationPage());
      await t.tap(find.text(chip));
      await type(t, [' Holi ', ' Closed on Monday ']);
      await t.tap(find.widgetWithText(AppButton, 'Send notice'));
      await t.pumpAndSettle();
      expect(s.calls, isEmpty); // it asks first
      await tap(t, 'Send');
      expect(s.calls, ['POST /notification/send']);
      final body = jsonDecode(s.sent.single) as Map;
      expect(body.remove('requestId'), isNotEmpty);
      expect(body, {'title': 'Holi', 'message': 'Closed on Monday', 'targetType': target});
    });
  }

  testWidgets('distance, gym location and a new QR', (t) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('flutter.baseflow.com/geolocator'),
        (call) async => switch (call.method) {
              'isLocationServiceEnabled' => true,
              'checkPermission' => 2,
              _ => {'latitude': 18.5, 'longitude': 73.8, 'accuracy': 12.0, 'timestamp': 0},
            });
    final s = await open(t, const GymAttendanceSettingsPage());
    await tap(t, '150 m'); // chosen already: nothing to save
    expect(s.calls, isEmpty);
    await tap(t, '300 m');
    expect(s.calls.last, 'PUT /gym-profile/attendance-settings');
    expect(jsonDecode(s.sent.last), {'radiusM': 300});
    await tap(t, 'Update to my current location');
    expect(find.textContaining('about 12 m'), findsOneWidget);
    await tap(t, 'Save');
    expect(jsonDecode(s.sent.last), {'lat': 18.5, 'lng': 73.8});
    await tap(t, 'New QR');
    expect(s.calls.last, 'PUT /gym-profile/attendance-settings');
    await tap(t, 'Make new QR');
    expect(s.calls.last, 'POST /gym-profile/attendance-qr/rotate');
    expect(find.text('QR v3'), findsOneWidget);
  });
}

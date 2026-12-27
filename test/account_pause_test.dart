// Market release step 1.5: an ended subscription is shown over the saved data, without a logout.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:zymmanagement/login_screen.dart';
import 'package:zymmanagement/main.dart';
import 'package:zymmanagement/network/account_pause.dart';
import 'package:zymmanagement/network/dio_client.dart';
import 'package:zymmanagement/network/secure_storge.dart';
import 'package:zymmanagement/splash_screen.dart';

const ownerExpired = {
  "success": false,
  "accountPaused": true,
  "isSubscriptionExpired": true,
  "supportNumber": "9999999999",
  "message": "Your subscription has expired. Contact superadmin.",
};
const gymExpired = {
  "success": false,
  "accountPaused": true,
  "message": "Gym subscription expired. Contact gym owner.",
};

class FakeServer implements HttpClientAdapter {
  final Map<String, dynamic> body;
  final Future<void> Function()? before;
  FakeServer(this.body, {this.before});

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    await before?.call();
    return ResponseBody.fromString(jsonEncode(body), 403, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    AccountPause.current.value = null;
    FlutterSecureStorage.setMockInitialValues({'auth_token': 't', 'user_role': 'owner'});
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> answer(Map<String, dynamic> body, {Future<void> Function()? before}) async {
    DioClient.dio.httpClientAdapter = FakeServer(body, before: before);
    await DioClient.dio.get('/x');
  }

  test('a paused answer is noticed and the login is kept', () async {
    await answer(ownerExpired);
    expect(AccountPause.current.value!.message, contains('subscription has expired'));
    expect(AccountPause.current.value!.canRenew, isTrue);
    expect(await SecureStorageService.getToken(), 't');
  });

  test('another 403 (e.g. "Access denied") pauses nothing', () async {
    await answer({"success": false, "message": "Access denied"});
    expect(AccountPause.current.value, isNull);
  });

  test('a late answer after logout pauses nothing', () async {
    await answer(ownerExpired, before: SecureStorageService.clearAll);
    expect(AccountPause.current.value, isNull);
  });

  /// The app on its login page, then paused by [body].
  Future<void> openPaused(WidgetTester tester, Map<String, dynamic> body) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 1));
    AccountPause.read(body);
    await tester.pump();
  }

  testWidgets('the owner sees why, and can renew, try again or log out', (tester) async {
    await openPaused(tester, ownerExpired);
    expect(find.text('Your subscription has expired. Contact superadmin.'), findsOneWidget);
    expect(find.text('Renew via WhatsApp'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Renew via WhatsApp'), findsNothing);
    expect(find.byType(SplashScreen), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a member sees the gym message without a renew button; Log out clears the phone', (tester) async {
    await openPaused(tester, gymExpired);
    FlutterSecureStorage.setMockInitialValues({'auth_token': 't', 'user_role': 'member'});
    expect(find.text('Gym subscription expired. Contact gym owner.'), findsOneWidget);
    expect(find.text('Renew via WhatsApp'), findsNothing);

    await tester.tap(find.text('Log out'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Try again'), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Please log in again'), findsNothing);
    expect(await SecureStorageService.getToken(), isNull);
  });
}

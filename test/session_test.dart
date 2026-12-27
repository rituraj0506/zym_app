// Market release step 1.1: token renewal and the end of a login.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:zymmanagement/login_screen.dart';
import 'package:zymmanagement/main.dart';
import 'package:zymmanagement/network/dio_client.dart';
import 'package:zymmanagement/network/secure_storge.dart';
import 'package:zymmanagement/network/session.dart';
import 'package:zymmanagement/session_end.dart';

/// Answers every request; [before] runs while the request is "on the way".
class FakeServer implements HttpClientAdapter {
  int status;
  String? newToken;
  Future<void> Function()? before;
  final sentAuth = <Object?>[];
  FakeServer({this.status = 200, this.newToken, this.before});

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    sentAuth.add(o.headers["Authorization"]);
    await before?.call();
    return ResponseBody.fromString(
      jsonEncode({"success": status == 200, "message": status == 401 ? "Invalid token" : "ok"}),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        if (newToken != null) "x-new-token": [newToken!],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late int ended;

  FakeServer serve(FakeServer s) {
    DioClient.dio.httpClientAdapter = s;
    return s;
  }

  setUp(() {
    ended = 0;
    FlutterSecureStorage.setMockInitialValues({'auth_token': 'old', 'user_role': 'owner'});
    SharedPreferences.setMockInitialValues({'dashboard_cache': '{}'});
    Session.active();
    Session.onEnded = () async {
      ended++;
      await SecureStorageService.clearAll();
    };
  });

  test('a renewed token is saved and used for the next request', () async {
    final server = serve(FakeServer(newToken: 'new'));
    await DioClient.dio.get('/x');
    expect(await SecureStorageService.getToken(), 'new');
    await DioClient.dio.get('/x');
    expect(server.sentAuth, ['Bearer old', 'Bearer new']);
    expect(await SecureStorageService.getRole(), 'owner');
  });

  test('a late answer after logout does not sign the user back in', () async {
    serve(FakeServer(newToken: 'new', before: SecureStorageService.clearAll));
    await expectLater(DioClient.dio.get('/x'), throwsA(isA<DioException>())); // since step 1.6
    expect(await SecureStorageService.getToken(), isNull);
  });

  test('five requests failing together end the session once', () async {
    serve(FakeServer(status: 401));
    final all = await Future.wait(List.generate(5, (_) => DioClient.dio.get('/x')));
    expect(ended, 1);
    expect(all.map((r) => r.data["message"]).toSet(), {"Please log in again"});
  });

  test('a 401 for a token that was replaced meanwhile is ignored', () async {
    serve(FakeServer(status: 401, before: () => SecureStorageService.saveToken('newer')));
    await DioClient.dio.get('/x');
    expect(ended, 0);
    expect(await SecureStorageService.getToken(), 'newer');
  });

  test('a session that ends again after a new login is handled again', () async {
    serve(FakeServer(status: 401));
    await DioClient.dio.get('/x');
    await SecureStorageService.saveToken('second');
    await DioClient.dio.get('/x');
    expect(ended, 2);
  });

  test('403 (blocked) and 500 do not end the session', () async {
    serve(FakeServer(status: 403));
    await DioClient.dio.get('/x');
    serve(FakeServer(status: 500));
    await expectLater(DioClient.dio.get('/x'), throwsA(isA<DioException>()));
    expect(ended, 0);
    expect(await SecureStorageService.getToken(), 'old');
  });

  testWidgets('the end of a session opens the login page with a message and clears the phone', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 1));

    FlutterSecureStorage.setMockInitialValues({'auth_token': 'old', 'user_role': 'owner'});
    await showLoginAfterSessionEnd();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Please log in again'), findsOneWidget);
    expect(await SecureStorageService.getToken(), isNull);
    expect((await SharedPreferences.getInstance()).getString('dashboard_cache'), isNull);
    await tester.pump(const Duration(seconds: 5));
  });
}

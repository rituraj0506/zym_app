// Market release step 3.2: login by mobile or email, the first own password, sharing a login.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/login_screen.dart';
import 'package:zymmanagement/network/dio_client.dart';
import 'package:zymmanagement/network/secure_storge.dart';
import 'package:zymmanagement/owner/features/member/presentation/widgets/new_password_button.dart';
import 'package:zymmanagement/owner/models/member_login.dart';

class Server implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final Map<String, (int, Map<String, dynamic>, String?)> answers;
  Server(this.answers);

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    requests.add(o);
    final (status, body, token) = answers[o.path]!;
    return ResponseBody.fromString(jsonEncode(body), status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
      if (token != null) 'x-new-token': [token],
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  Server serve(Map<String, (int, Map<String, dynamic>, String?)> answers) {
    final s = Server(answers);
    DioClient.dio.httpClientAdapter = s;
    return s;
  }

  Future<void> logIn(WidgetTester t, String id, String password) async {
    t.view.physicalSize = const Size(900, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      home: const LoginScreen(),
      routes: {
        '/dashboardScreen': (_) => const Text('owner home'),
        '/dashboardContainer': (_) => const Text('member home'),
      },
    ));
    await t.enterText(find.byType(TextFormField).first, id);
    await t.enterText(find.byType(TextFormField).last, password);
    await t.tap(find.text('Login'));
    await t.pumpAndSettle();
  }

  Map<String, dynamic> loggedIn({required bool first}) => {
        'success': true,
        'token': 'login-token',
        'data': {'role': 'member', 'mustChangePassword': first},
      };

  testWidgets('a mobile number is sent as typed and opens the app', (t) async {
    final s = serve({'/users/login': (200, loggedIn(first: false), null)});
    await logIn(t, '98765 43210', 'mine-123');
    expect(s.requests.single.data, {'email': '98765 43210', 'password': 'mine-123'});
    expect(find.text('member home'), findsOneWidget);
    expect(await SecureStorageService.getToken(), 'login-token');
  });

  testWidgets('temporary password: own password first; the login is saved only after it', (t) async {
    final s = serve({
      '/users/login': (200, loggedIn(first: true), null),
      '/users/change-password': (200, {'success': true}, 'fresh-token'),
    });
    await logIn(t, '9876543210', '48271936');
    expect(find.text('Choose your password'), findsOneWidget);
    expect(await SecureStorageService.getToken(), isNull);

    Future<void> save(String a, String b) async {
      await t.enterText(find.byType(TextField).first, a);
      await t.enterText(find.byType(TextField).last, b);
      await t.tap(find.text('Save and continue'));
      await t.pumpAndSettle();
    }

    await save('48271936', '48271936');
    expect(find.text('Choose a password other than the temporary one'), findsOneWidget);
    await save('mine-123', 'mine-124');
    expect(find.text('The two passwords are not the same'), findsOneWidget);
    expect(s.requests.length, 1);

    await save('mine-123', 'mine-123');
    expect(s.requests.last.headers['Authorization'], 'Bearer login-token');
    expect(s.requests.last.data, {'currentPassword': '48271936', 'newPassword': 'mine-123'});
    expect(find.text('member home'), findsOneWidget);
    expect(await SecureStorageService.getToken(), 'fresh-token');
    expect(await SecureStorageService.getRole(), 'member');
  });

  testWidgets('a failed save shows why and nothing is saved', (t) async {
    serve({
      '/users/login': (200, loggedIn(first: true), null),
      '/users/change-password': (400, {'success': false, 'message': 'Not this time'}, null),
    });
    await logIn(t, '9876543210', '48271936');
    await t.enterText(find.byType(TextField).first, 'mine-123');
    await t.enterText(find.byType(TextField).last, 'mine-123');
    await t.tap(find.text('Save and continue'));
    await t.pumpAndSettle();
    expect(find.text('Not this time'), findsOneWidget);
    expect(await SecureStorageService.getToken(), isNull);
  });

  test('the message holds what the member needs; an older answer has no login', () {
    final l = MemberLogin.from({
      'data': {
        'login': {'name': 'Rahul', 'gymName': 'Fit Hub', 'mobNo': '9876543210', 'password': '04827193'},
      },
    })!;
    for (final part in ['Rahul', 'Fit Hub', '9876543210', '04827193']) {
      expect(l.message, contains(part));
    }
    expect(MemberLogin.from({'data': {}}), isNull);
    expect(MemberLogin.from({'success': false}), isNull);
  });

  group('new temporary password', () {
    Future<void> open(WidgetTester t) async {
      await t.pumpWidget(const MaterialApp(
        home: Scaffold(body: NewPasswordButton(memberId: 'm1', memberName: 'Rahul')),
      ));
      await t.tap(find.text('New temporary password'));
      await t.pumpAndSettle();
    }

    testWidgets('asks first; then shows the login to share, and copies it', (t) async {
      final s = serve({
        '/members/new-password/m1': (
          200,
          {
            'success': true,
            'data': {
              'login': {'name': 'Rahul', 'gymName': 'Fit Hub', 'mobNo': '9876543210', 'password': '04827193'},
            },
          },
          null
        ),
      });
      String? copied;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        if (c.method == 'Clipboard.setData') copied = c.arguments['text'] as String;
        return null;
      });
      await open(t);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(s.requests, isEmpty);

      await t.tap(find.text('New temporary password'));
      await t.pumpAndSettle();
      await t.tap(find.text('Make new password'));
      await t.pumpAndSettle();
      expect(find.text('04827193'), findsOneWidget);
      expect(find.text('Share login on WhatsApp'), findsOneWidget);
      await t.tap(find.text('Copy'));
      await t.pumpAndSettle();
      expect(find.text('Copied'), findsOneWidget);
      expect(copied, contains('04827193'));
      await t.tap(find.text('Done'));
      await t.pumpAndSettle();
      expect(find.text('04827193'), findsNothing);
    });

    testWidgets('a refusal shows the reason', (t) async {
      serve({'/members/new-password/m1': (404, {'success': false, 'message': 'Member not found'}, null)});
      await open(t);
      await t.tap(find.text('Make new password'));
      await t.pumpAndSettle();
      expect(find.text('Member not found'), findsOneWidget);
    });
  });
}

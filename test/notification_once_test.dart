// Market release step 1.4: one send = one notification.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:zymmanagement/network/dio_client.dart';
import 'package:zymmanagement/network/retry.dart';
import 'package:zymmanagement/owner/features/sendnotification/presentation/cubit/send_notification_cubit.dart';
import 'package:zymmanagement/user/api_service/fcm_service.dart';
import 'package:zymmanagement/user/member_logout.dart';

/// Records what the app sends; [answers] are used one after the other.
class FakeServer implements HttpClientAdapter {
  final List<int> answers;
  final sent = <Map<String, dynamic>>[];
  FakeServer(this.answers);

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    sent.add(Map<String, dynamic>.from(o.data as Map));
    final status = answers[(sent.length - 1).clamp(0, answers.length - 1)];
    if (status == 0) throw DioException(requestOptions: o, type: DioExceptionType.receiveTimeout);
    return ResponseBody.fromString(jsonEncode({"success": status == 200}), status,
        headers: {Headers.contentTypeHeader: [Headers.jsonContentType]});
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const plugin = MethodChannel('dexterous.com/flutter/local_notifications');
  late List<int> shown; // banner ids, in order
  late int refreshed;
  late StreamController<RemoteMessage> foreground;
  late StreamController<RemoteMessage> opened;

  void listen() => FCMService.listen(foreground: foreground.stream, opened: opened.stream);
  RemoteMessage message(String id) =>
      RemoteMessage(data: {"title": "Holi", "body": "Closed", "notificationId": id});
  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 10));

  setUp(() {
    shown = [];
    refreshed = 0;
    foreground = StreamController.broadcast();
    opened = StreamController.broadcast();
    FCMService.onNotificationReceived = () => refreshed++;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(plugin, (call) async {
      if (call.method == 'show') shown.add((call.arguments as Map)['id'] as int);
      return null;
    });
    FlutterSecureStorage.setMockInitialValues({'auth_token': 't'});
    SharedPreferences.setMockInitialValues({});
    RetryInterceptor.startingWaits = const [Duration.zero];
  });
  tearDown(FCMService.stop);

  group('while the app is open', () {
    test('set up three times, a message still shows once', () async {
      listen();
      listen();
      listen();
      foreground.add(message('n1'));
      await settle();
      expect(shown.length, 1);
      expect(refreshed, 1);
    });

    test('the same notification again gets the same banner id, another one a new id', () async {
      listen();
      for (final id in ['n1', 'n1', 'n2']) {
        foreground.add(message(id));
      }
      await settle();
      expect(shown[0], shown[1]);
      expect(shown[2], isNot(shown[0]));
    });

    test('after logout nothing shows; after the next login it shows once again', () async {
      listen();
      await MemberLogout.run(clearServerPushToken: () async {});
      foreground.add(message('n1'));
      await settle();
      expect(shown, isEmpty);
      listen();
      foreground.add(message('n2'));
      await settle();
      expect(shown.length, 1);
    });

    test('ids fit in 32 bits, also without a notification id', () {
      for (final m in [message('665f1c2ab8e4d1a2b3c4d5e6'), const RemoteMessage(messageId: '0:17%abc'), const RemoteMessage()]) {
        expect(FCMService.notificationId(m), inInclusiveRange(0, 0x7fffffff));
      }
    });
  });

  group('owner sends', () {
    Future<void> send(SendNotificationCubit c, [String text = 'Closed']) =>
        c.sendNotification(title: 'Holi', message: text, targetType: 'all');
    FakeServer serve(List<int> answers) {
      final s = FakeServer(answers);
      DioClient.dio.httpClientAdapter = s;
      return s;
    }

    test('a double tap sends one request', () async {
      final s = serve([200]);
      final c = SendNotificationCubit();
      await Future.wait([send(c), send(c)]);
      expect(s.sent.length, 1);
    });

    test('no answer in time, tapped again: the same request id', () async {
      final s = serve([0, 200]);
      final c = SendNotificationCubit();
      await send(c);
      await send(c);
      expect(s.sent.length, 2);
      expect(s.sent[0]["requestId"], isNotEmpty);
      expect(s.sent[1]["requestId"], s.sent[0]["requestId"]);
    });

    test('a changed text, or the same text sent again on purpose, is a new send', () async {
      final s = serve([0, 200, 200]);
      final c = SendNotificationCubit();
      await send(c);
      await send(c, 'Open');
      await send(c, 'Open');
      expect(s.sent.map((b) => b["requestId"]).toSet().length, 3);
    });
  });
}

// Market release step 2.1: the voice after a scan.
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:zymmanagement/network/dio_client.dart';
import 'package:zymmanagement/user/features/selfscan/presentation/pages/self_scan_page.dart';
import 'package:zymmanagement/user/features/selfscan/presentation/widgets/scan_voice_switch.dart';
import 'package:zymmanagement/user/features/selfscan/scan_voice.dart';

const gymQr = 'zym:1:65a1b2c3d4e5f60718293a4b:2:AbCdEfGhIjKlMnOpQrStUv';

class FakeServer implements HttpClientAdapter {
  final Map<String, dynamic> body;
  final int status;
  FakeServer(this.body, this.status);

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async =>
      ResponseBody.fromString(jsonEncode(body), status, headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      });

  @override
  void close({bool force = false}) {}
}

void main() {
  final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  final spoken = <String>[];
  final languages = <Object?>[];

  void phoneVoice({bool broken = false}) {
    messenger.setMockMethodCallHandler(const MethodChannel('flutter_tts'), (call) async {
      if (broken) throw PlatformException(code: 'no engine');
      if (call.method == 'setLanguage') languages.add(call.arguments);
      if (call.method == 'speak') {
        final a = call.arguments;
        spoken.add(a is Map ? a["text"] as String : a as String);
      }
      return 1;
    });
  }

  setUp(() {
    spoken.clear();
    languages.clear();
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    phoneVoice();
  });

  test('the text: first name, in or out', () {
    String t(String? name, {bool out = false}) => ScanVoice.text(name: name, checkOut: out);
    expect(t('Sarthak Raj'), 'Sarthak, check-in successful');
    expect(t('  Sarthak   Kumar Singh ', out: true), 'Sarthak, check-out successful');
    expect(t(''), 'check-in successful');
    expect(t(null, out: true), 'check-out successful');
  });

  test('speaks Indian English; silent when switched off', () async {
    await ScanVoice.say(name: 'Sarthak Raj', checkOut: false);
    expect(spoken, ['Sarthak, check-in successful']);
    expect(languages, ['en-IN']);

    await ScanVoice.setOn(false);
    await ScanVoice.say(name: 'Sarthak Raj', checkOut: true);
    expect(spoken, hasLength(1));
  });

  test('a phone without a voice causes no error', () async {
    phoneVoice(broken: true);
    await ScanVoice.say(name: 'Sarthak', checkOut: false);
    expect(spoken, isEmpty);
  });

  test('Android 11+ may use the voice engine (manifest entry)', () {
    expect(File('android/app/src/main/AndroidManifest.xml').readAsStringSync(),
        contains('android.intent.action.TTS_SERVICE'));
  });

  testWidgets('the switch in Profile is on at first, and is remembered', (tester) async {
    Future<void> open() async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: ScanVoiceSwitch(key: UniqueKey()))));
      await tester.pumpAndSettle();
    }

    bool value() => tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value;
    await open();
    expect(value(), isTrue);
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    expect(await ScanVoice.isOn(), isFalse);
    await open();
    expect(value(), isFalse);
  });

  group('the scan page', () {
    /// Scans the gym's QR; the server answers [body].
    Future<void> scan(WidgetTester tester, Map<String, dynamic> body, {int status = 200}) async {
      messenger.setMockMethodCallHandler(
          const MethodChannel('dev.steenbakker.mobile_scanner/scanner/method'), (call) async => null);
      for (final name in ['event', 'deviceOrientation']) {
        messenger.setMockMethodCallHandler(
            MethodChannel('dev.steenbakker.mobile_scanner/scanner/$name'), (call) async => null);
      }
      messenger.setMockMethodCallHandler(const MethodChannel('flutter.baseflow.com/geolocator'), (call) async {
        return switch (call.method) {
          'isLocationServiceEnabled' => true,
          'checkPermission' => 3, // always
          'getCurrentPosition' => {
              'latitude': 28.6, 'longitude': 77.2, 'accuracy': 5.0, 'is_mocked': false,
              'timestamp': DateTime.now().millisecondsSinceEpoch,
            },
          _ => null,
        };
      });
      DioClient.dio.httpClientAdapter = FakeServer(body, status);
      await tester.pumpWidget(const MaterialApp(home: SelfScanPage()));
      await tester.pump();
      final camera = tester.widget<MobileScanner>(find.byType(MobileScanner));
      camera.onDetect!(const BarcodeCapture(barcodes: [Barcode(rawValue: gymQr)]));
      for (var i = 0; i < 50 && find.text('Done').evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 10));
      }
      await tester.pump(const Duration(milliseconds: 50));
    }

    Map<String, dynamic> marked(String type) => {
          "success": true,
          "type": type,
          "data": {"member": {"name": "Sarthak Raj"}, "attendance": {}},
        };

    testWidgets('check-in is spoken', (tester) async {
      await scan(tester, marked("check-in"));
      expect(find.text('Checked in'), findsOneWidget);
      expect(spoken, ['Sarthak, check-in successful']);
    });

    testWidgets('check-out is spoken', (tester) async {
      await scan(tester, marked("check-out"));
      expect(find.text('Checked out'), findsOneWidget);
      expect(spoken, ['Sarthak, check-out successful']);
    });

    testWidgets('no voice on the phone: the page still shows the check-in', (tester) async {
      phoneVoice(broken: true);
      await scan(tester, marked("check-in"));
      expect(find.text('Checked in'), findsOneWidget);
    });

    testWidgets('a refused scan says nothing', (tester) async {
      await scan(tester, {"success": false, "type": "other-gym", "message": "x"}, status: 403);
      expect(find.text('Wrong gym'), findsOneWidget);
      expect(spoken, isEmpty);
    });
  });
}

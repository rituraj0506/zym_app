// Market release step 2.1: the voice after a scan.
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:zymmanagement/user/features/selfscan/presentation/pages/self_scan_page.dart';
import 'package:zymmanagement/user/features/selfscan/presentation/widgets/scan_voice_switch.dart';
import 'package:zymmanagement/user/features/selfscan/scan_voice.dart';

import 'screens/scan_helper.dart';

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
    Future<void> scan(WidgetTester tester, Map<String, dynamic> body, {int status = 200}) =>
        scanGymQr(tester, const MaterialApp(home: SelfScanPage()), FakeServer(body, status));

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

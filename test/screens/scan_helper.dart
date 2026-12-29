// Scans the gym's QR in a test, without a camera or GPS.
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:zymmanagement/network/dio_client.dart';

const gymQr = 'zym:1:65a1b2c3d4e5f60718293a4b:2:AbCdEfGhIjKlMnOpQrStUv';

/// Scans the gym's QR; the camera is on [app]'s SelfScanPage, [server] answers.
Future<void> scanGymQr(WidgetTester tester, Widget app, HttpClientAdapter server) async {
  final messenger = tester.binding.defaultBinaryMessenger;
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
  DioClient.dio.httpClientAdapter = server;
  await tester.pumpWidget(app);
  await tester.pump();
  final camera = tester.widget<MobileScanner>(find.byType(MobileScanner));
  camera.onDetect!(const BarcodeCapture(barcodes: [Barcode(rawValue: gymQr)]));
  for (var i = 0; i < 50 && find.text('Done').evaluate().isEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 10));
  }
  await tester.pump(const Duration(milliseconds: 50));
}

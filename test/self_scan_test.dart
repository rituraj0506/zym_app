// Phase 2 (self check-in) app logic and widgets. Camera / GPS screens are checked
// on a phone (tracker Phase 2 exit gate).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/attendance/presentation/widgets/attendance_source_badge.dart';
import 'package:zymmanagement/owner/models/attendance_by_date_response.dart' as by_date;
import 'package:zymmanagement/owner/models/today_attendance_response.dart' as today;
import 'package:zymmanagement/owner/models/today_checkoutmember_response.dart' as checked_out;
import 'package:zymmanagement/owner/models/today_presentmember_response.dart' as present;
import 'package:zymmanagement/user/features/selfscan/presentation/widgets/self_scan_button.dart';
import 'package:zymmanagement/user/features/selfscan/self_scan_logic.dart';
import 'package:zymmanagement/utils/location_helper.dart';

Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: Center(child: child)));

// The server's format: zym:1:<24 hex gymId>:<version>:<22-char signature>
const validQr = 'zym:1:65a1b2c3d4e5f60718293a4b:2:AbCdEfGhIjKlMnOpQrStUv';

void main() {
  group('isGymQrText', () {
    test('accepts the gym QR, also inside a link', () {
      expect(isGymQrText(validQr), isTrue);
      expect(isGymQrText('https://example.com/q/$validQr'), isTrue);
    });

    test('rejects member QR tokens and junk', () {
      for (final t in [
        null,
        '',
        'b3f1c2d4-uuid-member-token',
        'zym:1:short:1:abc',
        'zym:2:65a1b2c3d4e5f60718293a4b:2:AbCdEfGhIjKlMnOpQrStUv',
        'x' * 600,
      ]) {
        expect(isGymQrText(t), isFalse, reason: '$t');
      }
    });
  });

  group('selfScanErrorText', () {
    test('too-far shows the distance', () {
      final t = selfScanErrorText({'type': 'too-far', 'distanceM': 334, 'message': 'x'});
      expect(t.title, "You're not at the gym");
      expect(t.message, contains('334 m'));
      expect(t.canRetry, isTrue);
    });

    test('server message used where the server knows best', () {
      final t = selfScanErrorText({
        'type': 'gym-location-missing',
        'message': 'Ask the owner to set the gym location.',
      });
      expect(t.message, 'Ask the owner to set the gym location.');
      expect(t.canRetry, isFalse);
    });

    test('no retry when retrying cannot help', () {
      for (final type in ['wait', 'already-completed', 'gym-closed', 'gym-location-missing', 'rate-limited']) {
        expect(selfScanErrorText({'type': type, 'message': 'm'}).canRetry, isFalse, reason: type);
      }
    });

    test('unknown type / no network falls back to the message', () {
      final t = selfScanErrorText({'type': 'server-error', 'message': 'No internet connection'});
      expect(t.message, 'No internet connection');
      expect(t.canRetry, isTrue);
      expect(selfScanErrorText({}).message, 'Something went wrong');
    });

    test('every known type has its own title', () {
      for (final type in ['invalid-qr', 'other-gym', 'old-qr']) {
        expect(selfScanErrorText({'type': type}).title, isNot("Couldn't mark attendance"), reason: type);
      }
    });
  });

  test('LocationFix → the body the server expects', () {
    const fix = LocationFix(lat: 28.6, lng: 77.2, accuracy: 12.5, isMocked: false);
    expect(fix.toJson(), {'lat': 28.6, 'lng': 77.2, 'accuracy': 12.5, 'isMocked': false});
  });

  group('flagged in the lists', () {
    testWidgets('Flagged chip, alone or with Manual', (t) async {
      await t.pumpWidget(wrap(const AttendanceSourceBadge(source: 'self', flagged: true)));
      expect(find.text('Flagged'), findsOneWidget);
      expect(find.text('Manual'), findsNothing);
      await t.pumpWidget(wrap(
        const AttendanceSourceBadge(source: 'self', checkOutSource: 'manual', flagged: true),
      ));
      expect(find.text('Manual'), findsOneWidget);
      expect(find.text('Flagged'), findsOneWidget);
    });

    testWidgets('not flagged → no Flagged chip', (t) async {
      await t.pumpWidget(wrap(const AttendanceSourceBadge(source: 'self')));
      expect(find.text('Flagged'), findsNothing);
    });

    test('models read flagged; old records default to false', () {
      final json = {'_id': 'a', 'source': 'self', 'flagged': true};
      expect(today.AttendanceData.fromJson(json).flagged, isTrue);
      expect(by_date.AttendanceData.fromJson(json).flagged, isTrue);
      expect(present.PresentMemberData.fromJson(json).flagged, isTrue);
      expect(checked_out.CheckedOutData.fromJson(json).flagged, isTrue);
      expect(today.AttendanceData.fromJson({'_id': 'b'}).flagged, isFalse);
      expect(today.AttendanceData.fromJson(json).toJson()['flagged'], isTrue);
    });
  });

  testWidgets('SelfScanButton shows its label', (t) async {
    await t.pumpWidget(wrap(const SelfScanButton()));
    expect(find.text('Scan Gym QR'), findsOneWidget);
    expect(find.byIcon(Icons.qr_code_scanner_rounded), findsOneWidget);
  });
}

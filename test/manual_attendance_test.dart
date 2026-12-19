// Phase 1 (owner manual attendance): badge, model parsing, button states.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/attendance/presentation/widgets/attendance_source_badge.dart';
import 'package:zymmanagement/owner/features/attendance/presentation/widgets/manual_attendance_button.dart';
import 'package:zymmanagement/owner/models/attendance_by_date_response.dart' as by_date;
import 'package:zymmanagement/owner/models/today_attendance_response.dart' as today;
import 'package:zymmanagement/owner/models/today_checkoutmember_response.dart' as checked_out;
import 'package:zymmanagement/owner/models/today_presentmember_response.dart' as present;

Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: Center(child: child)));

void main() {
  group('AttendanceSourceBadge', () {
    testWidgets('self-scan, old scan records and no source show nothing', (t) async {
      await t.pumpWidget(wrap(const AttendanceSourceBadge(source: 'self', checkOutSource: 'self')));
      expect(find.byType(Text), findsNothing);
      await t.pumpWidget(wrap(const AttendanceSourceBadge(source: 'scan')));
      expect(find.byType(Text), findsNothing);
      await t.pumpWidget(wrap(const AttendanceSourceBadge()));
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('manual check-in shows Manual', (t) async {
      await t.pumpWidget(wrap(const AttendanceSourceBadge(source: 'manual')));
      expect(find.text('Manual'), findsOneWidget);
    });

    testWidgets('scan check-in + manual check-out shows Manual', (t) async {
      await t.pumpWidget(wrap(
        const AttendanceSourceBadge(source: 'scan', checkOutSource: 'manual'),
      ));
      expect(find.text('Manual'), findsOneWidget);
    });

    testWidgets('self check-in + manual check-out shows Manual', (t) async {
      await t.pumpWidget(wrap(
        const AttendanceSourceBadge(source: 'self', checkOutSource: 'manual'),
      ));
      expect(find.text('Manual'), findsOneWidget);
    });
  });

  group('models read source / checkOutSource', () {
    final json = <String, dynamic>{
      '_id': 'a1',
      'status': 'checked-out',
      'autoCheckout': false,
      'source': 'manual',
      'checkOutSource': 'scan',
    };

    test('today list', () {
      final d = today.AttendanceData.fromJson(json);
      expect(d.source, 'manual');
      expect(d.checkOutSource, 'scan');
      expect(d.toJson()['source'], 'manual');
    });

    test('by-date list', () {
      final d = by_date.AttendanceData.fromJson(json);
      expect(d.source, 'manual');
      expect(d.checkOutSource, 'scan');
    });

    test('present list', () {
      expect(present.PresentMemberData.fromJson(json).source, 'manual');
    });

    test('checked-out list', () {
      expect(checked_out.CheckedOutData.fromJson(json).checkOutSource, 'scan');
    });

    test('an old record without the fields parses with nulls', () {
      final d = today.AttendanceData.fromJson({'_id': 'a2', 'status': 'checked-in'});
      expect(d.source, isNull);
      expect(d.checkOutSource, isNull);
    });
  });

  group('ManualAttendanceButton', () {
    testWidgets('inactive member: disabled, with a reason', (t) async {
      await t.pumpWidget(wrap(const ManualAttendanceButton(
        memberId: 'm1', memberName: 'Ravi', isActive: false,
      )));
      final button = t.widget<FilledButton>(find.byWidgetPredicate((w) => w is FilledButton));
      expect(button.onPressed, isNull);
      expect(find.text('Only active members can be marked present.'), findsOneWidget);
    });

    testWidgets('active member: asks to confirm; Cancel marks nothing', (t) async {
      var marked = false;
      await t.pumpWidget(wrap(ManualAttendanceButton(
        memberId: 'm1', memberName: 'Ravi', isActive: true,
        onMarked: () => marked = true,
      )));

      await t.tap(find.text('Mark Attendance (no phone)'));
      await t.pumpAndSettle();
      expect(find.text('Mark attendance?'), findsOneWidget);
      expect(find.textContaining('Ravi'), findsOneWidget);

      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(find.text('Mark attendance?'), findsNothing);
      expect(marked, isFalse);
      expect(find.text('Marking...'), findsNothing);
    });
  });
}

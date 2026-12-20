// Owner Attendance tab: counts, Inside / Left, search, names, durations,
// auto checkout, and errors (first load vs. a failed refresh).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/attendance/presentation/cubit/attendance_state.dart';
import 'package:zymmanagement/owner/features/attendance/presentation/cubit/attendance_by_date_cubit.dart';
import 'package:zymmanagement/owner/features/attendance/presentation/pages/attendance_by_date.dart';
import 'package:zymmanagement/owner/features/attendance/presentation/widgets/attendance_visit_tile.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'screens/attendance_screen_test.dart';
import 'screens/screenshot_helper.dart' show loadRealFonts;

/// A cubit that loads fine the first time and fails afterwards.
class FailsOnRefresh extends FakeAttendanceCubit {
  FailsOnRefresh(super.visits);
  @override
  Future<void> fetchAttendanceData() async {
    if (loads == 0) return super.fetchAttendanceData();
    loads++;
    emit(const AttendanceLoading());
    emit(const AttendanceError('No internet connection'));
  }
}

Future<void> pumpPage(WidgetTester t, FakeAttendanceCubit cubit) async {
  t.view.physicalSize = const Size(390, 1600) * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(attendanceApp(cubit));
  await t.pump();
}

void main() {
  setUpAll(loadRealFonts);

  test('visit length', () {
    final a = DateTime(2026, 12, 20, 6, 5);
    expect(visitDuration(a, DateTime(2026, 12, 20, 7, 20)), '1h 15m');
    expect(visitDuration(a, DateTime(2026, 12, 20, 6, 50)), '45m');
    expect(visitDuration(a, DateTime(2026, 12, 20, 8, 5)), '2h');
    expect(visitDuration(a, a), '<1m');
  });

  testWidgets('counts and rows; latest check-in first', (t) async {
    await pumpPage(t, FakeAttendanceCubit(sampleVisits));
    expect(find.text('7'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('Inside'), findsNWidgets(1 + 4)); // tab + 4 pills
    expect(find.text('Left'), findsNWidgets(1 + 3));
    expect(find.text('Manual'), findsNWidgets(2));
    expect(find.text('Flagged'), findsOneWidget);
    expect(find.textContaining('Out 7:20 AM'), findsOneWidget);
    expect(find.text('1h 15m'), findsNWidgets(2));
    final top = t.getTopLeft(find.text('Karan Joshi')).dy;
    expect(top, lessThan(t.getTopLeft(find.text('Vikram Singh')).dy));
  });

  testWidgets('Inside and Left tabs filter the list', (t) async {
    await pumpPage(t, FakeAttendanceCubit(sampleVisits));
    await t.tap(find.text('Inside').first);
    await t.pump();
    expect(find.text('Karan Joshi'), findsOneWidget);
    expect(find.text('Rohit Kumar'), findsNothing);

    await t.tap(find.text('Left').first);
    await t.pump();
    expect(find.text('Rohit Kumar'), findsOneWidget);
    expect(find.text('Karan Joshi'), findsNothing);
  });

  testWidgets('search by name or number, with a no-match state', (t) async {
    await pumpPage(t, FakeAttendanceCubit(sampleVisits));
    await t.enterText(find.byType(TextField), 'priya');
    await t.pump();
    expect(find.text('Priya Sharma'), findsOneWidget);
    expect(find.text('Karan Joshi'), findsNothing);

    await t.enterText(find.byType(TextField), '983333');
    await t.pump();
    expect(find.text('Rohit Kumar'), findsOneWidget);

    await t.enterText(find.byType(TextField), 'zzz');
    await t.pump();
    expect(find.text('No one found'), findsOneWidget);

    await t.tap(find.byTooltip('Clear'));
    await t.pump();
    expect(find.text('Karan Joshi'), findsOneWidget);
  });

  testWidgets('a member without a login name still shows the member name', (t) async {
    await pumpPage(t, FakeAttendanceCubit([
      {
        ...visit('8', 'x', (6, 0)),
        'member': {'_id': 'm8', 'name': 'Asha Rao', 'mobNo': '9800000008'},
      },
    ]));
    expect(find.text('Asha Rao'), findsOneWidget);
  });

  testWidgets('auto checkout is called out', (t) async {
    await pumpPage(t, FakeAttendanceCubit([visit('9', 'Dev Patel', (18, 0), outAt: (22, 0), auto: true)]));
    expect(find.text('Auto out'), findsOneWidget);
  });

  testWidgets('empty day', (t) async {
    await pumpPage(t, FakeAttendanceCubit(const []));
    expect(find.text('No check-ins yet today'), findsOneWidget);
    await t.tap(find.text('Inside').first);
    await t.pump();
    expect(find.text('No one is inside'), findsOneWidget);
  });

  testWidgets('first load fails: error with Retry', (t) async {
    final cubit = FakeAttendanceCubit(sampleVisits, error: 'Server is busy');
    await pumpPage(t, cubit);
    expect(find.text('Could not load attendance'), findsOneWidget);
    expect(find.text('Server is busy'), findsOneWidget);
    final before = cubit.loads;
    await t.tap(find.text('Retry'));
    await t.pump();
    expect(cubit.loads, before + 1);
  });

  testWidgets('a failed refresh keeps the list and shows a message', (t) async {
    final cubit = FailsOnRefresh(sampleVisits);
    await pumpPage(t, cubit);
    expect(find.text('Karan Joshi'), findsOneWidget);
    await cubit.fetchAttendanceData();
    await t.pump();
    expect(find.text('Karan Joshi'), findsOneWidget);
    expect(find.text('Could not load attendance'), findsNothing);
    expect(find.text('No internet connection'), findsOneWidget); // snackbar
  });

  group('past day page', () {
    Future<FakeByDateCubit> pumpDay(WidgetTester t, DateTime day, List<Map<String, dynamic>> visits) async {
      t.view.physicalSize = const Size(390, 1600) * 3;
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final cubit = FakeByDateCubit(visits);
      await t.pumpWidget(MaterialApp(
        home: BlocProvider<AttendanceByDateCubit>.value(
          value: cubit,
          child: AttendanceByDate(selectedDate: day),
        ),
      ));
      await t.pump();
      await t.pump();
      return cubit;
    }

    testWidgets('summary, no check-out on a past day, search', (t) async {
      final day = DateTime(2026, 12, 18);
      final cubit = await pumpDay(t, day, sampleVisits);
      expect(cubit.days.single, day);
      expect(find.text('Friday, 18 December 2026'), findsOneWidget);
      expect(find.text('7 check-ins  \u00B7  4 without check-out'), findsOneWidget);
      expect(find.text('No check-out'), findsNWidgets(4));
      expect(find.text('Inside'), findsNothing); // nobody is "inside" on a past day
      expect(find.text('Left'), findsNWidgets(3));

      await t.enterText(find.byType(TextField), 'arjun');
      await t.pump();
      expect(find.text('Arjun Mehta'), findsOneWidget);
      expect(find.text('Karan Joshi'), findsNothing);
    });

    testWidgets('a day without check-ins', (t) async {
      await pumpDay(t, DateTime(2026, 12, 18), const []);
      expect(find.text('No check-ins on this day'), findsOneWidget);
      expect(find.text('0 check-ins'), findsOneWidget);
    });
  });
}

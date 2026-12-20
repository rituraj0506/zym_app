// Screenshots of the owner's Attendance tab with sample data (see screenshot_helper.dart).
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/attendance/presentation/cubit/attendance_by_date_cubit.dart';
import 'package:zymmanagement/owner/features/attendance/presentation/cubit/attendance_by_date_state.dart';
import 'package:zymmanagement/owner/features/attendance/presentation/cubit/attendance_cubit.dart';
import 'package:zymmanagement/owner/features/attendance/presentation/pages/attendance_by_date.dart';
import 'package:zymmanagement/owner/models/attendance_by_date_response.dart';
import 'package:zymmanagement/owner/features/attendance/presentation/cubit/attendance_state.dart';
import 'package:zymmanagement/owner/features/attendance/presentation/pages/attendance_details_page.dart';
import 'package:zymmanagement/owner/models/today_attendance_response.dart';
import 'package:zymmanagement/owner/models/today_checkoutmember_response.dart';
import 'package:zymmanagement/owner/models/today_presentmember_response.dart';
import 'package:zymmanagement/theme/app_theme.dart';

import 'screenshot_helper.dart';

/// Today at [h]:[m] local, as the API sends it (UTC ISO).
String today(int h, int m) {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day, h, m).toUtc().toIso8601String();
}

Map<String, dynamic> visit(String id, String name, (int, int) inAt,
    {(int, int)? outAt, String source = 'self', String? outSource, bool flagged = false, bool auto = false, bool userOnly = false}) {
  return {
    '_id': id,
    'member': {
      '_id': 'm$id',
      if (!userOnly) 'name': name,
      'mobNo': '98$id$id$id$id',
      'user': {'_id': 'u$id', 'name': name, 'mobNo': '98$id$id$id$id'},
    },
    'checkInTime': today(inAt.$1, inAt.$2),
    if (outAt != null) 'checkOutTime': today(outAt.$1, outAt.$2),
    'status': outAt == null ? 'checked-in' : 'checked-out',
    'autoCheckout': auto,
    'source': source,
    'checkOutSource': ?outSource,
    'flagged': flagged,
  };
}

final sampleVisits = [
  visit('1', 'Karan Joshi', (7, 42)),
  visit('2', 'Neha Gupta', (7, 15), source: 'manual'),
  visit('3', 'Rohit Kumar', (6, 5), outAt: (7, 20)),
  visit('4', 'Priya Sharma', (6, 30), flagged: true),
  visit('5', 'Arjun Mehta', (5, 50), outAt: (7, 5), outSource: 'manual'),
  visit('6', 'Sneha Patil', (5, 40), userOnly: true),
  visit('7', 'Vikram Singh', (5, 35), outAt: (6, 45)),
];

class FakeAttendanceCubit extends AttendanceCubit {
  final List<Map<String, dynamic>> visits;
  final String? error;
  int loads = 0;
  FakeAttendanceCubit(this.visits, {this.error});

  @override
  Future<void> fetchAttendanceData() async {
    loads++;
    emit(const AttendanceLoading());
    if (error != null) {
      emit(AttendanceError(error!));
      return;
    }
    final inside = visits.where((v) => v['status'] == 'checked-in').toList();
    final left = visits.where((v) => v['status'] == 'checked-out').toList();
    todayAttendanceResponseModel = TodayAttendanceResponseModel.fromJson(
        {'success': true, 'totalAttendance': visits.length, 'data': visits});
    todayPresentMembersResponseModel = TodayPresentMembersResponseModel.fromJson(
        {'success': true, 'totalPresent': inside.length, 'data': inside});
    todayCheckedOutResponseModel = TodayCheckedOutResponseModel.fromJson(
        {'success': true, 'totalCheckedOut': left.length, 'data': left});
    emit(const AttendanceLoaded());
  }
}

class FakeByDateCubit extends AttendanceByDateCubit {
  final List<Map<String, dynamic>> visits;
  final days = <DateTime>[];
  FakeByDateCubit(this.visits);

  @override
  Future<void> fetchAttendanceByDate({required DateTime selectedDate}) async {
    days.add(selectedDate);
    emit(const AttendanceByDateLoading());
    emit(AttendanceByDateLoaded(
      attendance: AttendanceByDateResponseModel.fromJson(
          {'success': true, 'totalAttendance': visits.length, 'data': visits}),
    ));
  }
}

Widget attendanceApp(AttendanceCubit cubit) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: BlocProvider<AttendanceCubit>.value(
        value: cubit,
        child: const AttendanceDetailsPage(),
      ),
    );

void main() {
  setUpAll(loadRealFonts);

  for (final (name, visits) in [
    ('attendance_today', sampleVisits),
    ('attendance_empty', <Map<String, dynamic>>[]),
  ]) {
    testWidgets('screenshot: $name', (t) async {
      usePhoneSize(t);
      final key = GlobalKey();
      await t.pumpWidget(RepaintBoundary(key: key, child: attendanceApp(FakeAttendanceCubit(visits))));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      await savePng(t, key, name);
    }, skip: screenshotDir == null);
  }

  testWidgets('screenshot: attendance_past_day', (t) async {
    usePhoneSize(t);
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: BlocProvider<AttendanceByDateCubit>(
          create: (_) => FakeByDateCubit(sampleVisits),
          child: AttendanceByDate(selectedDate: DateTime(2026, 12, 18)),
        ),
      ),
    ));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await savePng(t, key, 'attendance_past_day');
  }, skip: screenshotDir == null);
}

// Screenshot of the owner dashboard with sample data (see screenshot_helper.dart).
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/home/presentation/cubit/owner_dashboard_cubit.dart';
import 'package:zymmanagement/owner/features/home/presentation/cubit/owner_dashboard_state.dart';
import 'package:zymmanagement/owner/features/home/presentation/pages/owner_dashboard_page.dart';
import 'package:zymmanagement/owner/models/owner_dashboard_response.dart';
import 'package:zymmanagement/theme/app_theme.dart';

import 'screenshot_helper.dart';

String _at(int days, int hour, [int minute = 0]) {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day + days, hour, minute).toUtc().toIso8601String();
}

final sample = OwnerDashboardResponse.fromJson({
  'success': true,
  'data': {
    'owner': {'_id': 'o1', 'name': 'Rahul Verma', 'email': 'rahul@ironfit.in', 'mobNo': '9876543210', 'role': 'owner'},
    'gym': {
      '_id': 'g1',
      'gymName': 'Iron Fit Gym',
      'gymImage': '',
      'address': 'MG Road',
      'city': 'Pune',
      'openingTime': '05:30 AM',
      'closingTime': '10:00 PM',
    },
    'stats': {
      'totalMembers': 248,
      'activeMembers': 187,
      'expiringSoon': 25,
      'expiredPlans': 36,
      'checkInsToday': 87,
      'presentInsideGym': 23,
      'todayCollection': 4500,
      'monthCollection': 128400,
    },
    'expiringMembers': [
      {'_id': 'm1', 'name': 'Priya Sharma', 'mobNo': '9811111111', 'expiryDate': _at(0, 12)},
      {'_id': 'm2', 'name': 'Arjun Mehta', 'mobNo': '9822222222', 'expiryDate': _at(1, 12)},
      {'_id': 'm3', 'name': 'Sneha Patil', 'mobNo': '9833333333', 'expiryDate': _at(3, 12)},
      {'_id': 'm4', 'name': 'Vikram Singh', 'mobNo': '9844444444', 'expiryDate': _at(6, 12)},
    ],
    'recentCheckIns': [
      {'_id': 'a1', 'memberId': 'm5', 'name': 'Karan Joshi', 'checkInTime': _at(0, 7, 42), 'source': 'self'},
      {'_id': 'a2', 'memberId': 'm6', 'name': 'Neha Gupta', 'checkInTime': _at(0, 7, 15), 'source': 'manual'},
      {'_id': 'a3', 'memberId': 'm7', 'name': 'Rohit Kumar', 'checkInTime': _at(0, 6, 5), 'checkOutTime': _at(0, 7, 20), 'source': 'self'},
    ],
  },
});

class FakeDashboardCubit extends OwnerDashboardCubit {
  final OwnerDashboardState fixed;
  FakeDashboardCubit(this.fixed);

  @override
  Future<void> initializeDashboard() async => emit(fixed);

  int loads = 0;

  @override
  Future<void> getDashboardData({bool keepDataOnError = false}) async {
    loads++;
    emit(fixed);
  }
}

void main() {
  setUpAll(loadRealFonts);

  for (final (name, state) in [
    ('owner_dashboard', OwnerDashboardLoaded(dashboardData: sample, isGymSetupComplete: true)),
    ('owner_dashboard_no_gym', OwnerDashboardLoaded(
        dashboardData: OwnerDashboardResponse.fromJson({
          'success': true,
          'data': {
            'owner': {'_id': 'o1', 'name': 'Rahul Verma'},
            'gym': null,
            'stats': {'totalMembers': 0, 'activeMembers': 0, 'expiredPlans': 0, 'checkInsToday': 0, 'presentInsideGym': 0},
          },
        }),
        isGymSetupComplete: false)),
  ]) {
    testWidgets('screenshot: $name', (t) async {
      usePhoneSize(t);
      final key = GlobalKey();
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          home: BlocProvider<OwnerDashboardCubit>(
            create: (_) => FakeDashboardCubit(state),
            child: const Scaffold(body: OwnerDashboardPage()),
          ),
        ),
      ));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byType(OwnerDashboardPage), findsOneWidget);
      await savePng(t, key, name);
    }, skip: screenshotDir == null);
  }
}

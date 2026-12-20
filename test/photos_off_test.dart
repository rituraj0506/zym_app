// Photos are switched off (lib/utils/photo_config.dart): even records that
// still carry an old photo link show initials and never load an image.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/attendance/presentation/widgets/attendance_visit_tile.dart';
import 'package:zymmanagement/owner/features/home/presentation/cubit/owner_dashboard_cubit.dart';
import 'package:zymmanagement/owner/features/home/presentation/cubit/owner_dashboard_state.dart';
import 'package:zymmanagement/owner/features/home/presentation/pages/owner_dashboard_page.dart';
import 'package:zymmanagement/owner/features/member/presentation/pages/member_tile.dart';
import 'package:zymmanagement/owner/models/owner_dashboard_response.dart';
import 'package:zymmanagement/utils/photo_config.dart';

import 'screens/owner_dashboard_screen_test.dart' show FakeDashboardCubit;

const oldLink = 'http://zym-app-backend.onrender.com/uploads/1790665676960.jpg';

/// No CircleAvatar on screen has an image.
void expectNoImages(WidgetTester t) {
  for (final a in t.widgetList<CircleAvatar>(find.byType(CircleAvatar))) {
    expect(a.backgroundImage, isNull);
    expect(a.foregroundImage, isNull);
  }
  expect(find.byType(Image), findsNothing);
}

void main() {
  test('the switch is off and showPhoto says no to any link', () {
    expect(kPhotosEnabled, isFalse);
    expect(showPhoto(oldLink), isFalse);
    expect(showPhoto('https://cdn.example.com/a.jpg'), isFalse);
    expect(showPhoto(''), isFalse);
    expect(showPhoto(null), isFalse);
  });

  testWidgets('member row: initials, no image', (t) async {
    await t.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: MemberTile(
          name: 'Priya Sharma',
          mobNo: '9811111111',
          status: 'active',
          image: oldLink,
          isTablet: false,
        ),
      ),
    ));
    expect(find.text('PS'), findsOneWidget);
    expectNoImages(t);
  });

  testWidgets('attendance row: initials, no image', (t) async {
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AttendanceVisitTile(
          visit: AttendanceVisit(
            name: 'Karan Joshi',
            phone: '9855555555',
            photo: oldLink,
            checkIn: DateTime.now().subtract(const Duration(hours: 1)),
            checkOut: null,
            checkedOut: false,
            autoCheckout: false,
            source: 'self',
            checkOutSource: null,
            flagged: false,
          ),
        ),
      ),
    ));
    expect(find.text('KJ'), findsOneWidget);
    expectNoImages(t);
  });

  testWidgets('dashboard: gym and member avatars are initials', (t) async {
    t.view.physicalSize = const Size(390, 2400) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final data = OwnerDashboardResponse.fromJson({
      'success': true,
      'data': {
        'owner': {'name': 'Rahul Verma'},
        'gym': {'gymName': 'Iron Fit Gym', 'gymImage': oldLink},
        'stats': {'totalMembers': 1},
        'expiringMembers': [
          {'_id': 'm1', 'name': 'Priya Sharma', 'profilePhoto': oldLink, 'expiryDate': DateTime.now().toUtc().toIso8601String()},
        ],
        'recentCheckIns': [
          {'_id': 'a1', 'name': 'Neha Gupta', 'profilePhoto': oldLink, 'checkInTime': DateTime.now().toUtc().toIso8601String()},
        ],
      },
    });
    await t.pumpWidget(MaterialApp(
      home: BlocProvider<OwnerDashboardCubit>(
        create: (_) => FakeDashboardCubit(OwnerDashboardLoaded(dashboardData: data, isGymSetupComplete: true)),
        child: const OwnerDashboardPage(),
      ),
    ));
    await t.pump();
    expect(find.text('IF'), findsOneWidget);
    expect(find.text('PS'), findsOneWidget);
    expect(find.text('NG'), findsOneWidget);
    expectNoImages(t);
  });
}

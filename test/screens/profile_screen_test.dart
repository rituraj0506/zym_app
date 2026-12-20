// Screenshots of the owner's Profile tab with sample data (see screenshot_helper.dart).
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/expiredplan/presentation/cubit/expired_plan_cubit.dart';
import 'package:zymmanagement/owner/features/fee/cubit/transaction_details_cubit.dart';
import 'package:zymmanagement/owner/features/home/presentation/cubit/owner_dashboard_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/member_cubit.dart';
import 'package:zymmanagement/owner/features/profile/presentation/cubit/gym_profile_cubit.dart';
import 'package:zymmanagement/owner/features/profile/presentation/cubit/gym_profile_state.dart';
import 'package:zymmanagement/owner/features/profile/presentation/pages/profile_page.dart';
import 'package:zymmanagement/owner/models/gym_profile_response.dart';
import 'package:zymmanagement/theme/app_theme.dart';

import 'screenshot_helper.dart';

String inDays(int d) {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day + d, 12).toUtc().toIso8601String();
}

GymProfileResponse profileWith({String? gymName = 'Iron Fit Gym', int subscriptionDays = 120}) =>
    GymProfileResponse.fromJson({
      'success': true,
      'data': {
        '_id': 'g1',
        'owner': {
          '_id': 'o1',
          'name': 'Rahul Verma',
          'email': 'rahul@ironfit.in',
          'mobNo': '9876543210',
          'role': 'owner',
          'subscriptionExpiryDate': inDays(subscriptionDays),
        },
        'gymName': gymName,
        'address': 'MG Road',
        'city': 'Pune',
        'state': 'Maharashtra',
        'openingTime': '05:30 AM',
        'closingTime': '10:00 PM',
      },
    });

class FakeGymProfileCubit extends GymProfileCubit {
  final GymProfileState fixed;
  int loads = 0;
  FakeGymProfileCubit(this.fixed);
  @override
  Future<void> getGymProfile() async {
    loads++;
    emit(fixed);
  }
}

Widget profileApp(GymProfileCubit cubit) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routes: {'/login': (_) => const Scaffold(body: Text('Login screen'))},
      home: MultiBlocProvider(
        providers: [
          BlocProvider<GymProfileCubit>.value(value: cubit),
          BlocProvider<OwnerDashboardCubit>(create: (_) => OwnerDashboardCubit()),
          BlocProvider<MemberCubit>(create: (_) => MemberCubit()),
          BlocProvider<ExpiredPlanCubit>(create: (_) => ExpiredPlanCubit()),
          BlocProvider<TransactionDetailsCubit>(create: (_) => TransactionDetailsCubit()),
        ],
        child: const ProfilePage(),
      ),
    );

void main() {
  setUpAll(loadRealFonts);

  for (final (name, state) in [
    ('profile', GymProfileDataSuccess(profileWith())),
    ('profile_plan_ending', GymProfileDataSuccess(profileWith(subscriptionDays: 4))),
    ('profile_no_gym', GymProfileDataSuccess(profileWith(gymName: null))),
  ]) {
    testWidgets('screenshot: $name', (t) async {
      usePhoneSize(t);
      final key = GlobalKey();
      await t.pumpWidget(RepaintBoundary(key: key, child: profileApp(FakeGymProfileCubit(state))));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      await savePng(t, key, name);
    }, skip: screenshotDir == null);
  }
}

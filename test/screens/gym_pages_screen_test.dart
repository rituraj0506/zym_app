// Screenshots of Gym details and Change password (see screenshot_helper.dart).
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/home/presentation/cubit/owner_dashboard_cubit.dart';
import 'package:zymmanagement/owner/features/profile/presentation/cubit/gym_profile_cubit.dart';
import 'package:zymmanagement/owner/features/profile/presentation/cubit/gym_profile_state.dart';
import 'package:zymmanagement/owner/features/profile/presentation/pages/change_password_page.dart';
import 'package:zymmanagement/owner/features/profile/presentation/pages/create_gym_profile_page.dart';
import 'package:zymmanagement/owner/features/profile/presentation/pages/gym_details_page.dart';
import 'package:zymmanagement/owner/features/profile/presentation/pages/update_gym_profile_page.dart';
import 'package:zymmanagement/owner/models/gym_profile_response.dart';
import 'package:zymmanagement/theme/app_theme.dart';

import 'profile_screen_test.dart' show FakeGymProfileCubit;
import 'screenshot_helper.dart';

GymProfileResponse fullGym({String? description = 'Strength and cardio gym with personal trainers.'}) =>
    GymProfileResponse.fromJson({
      'success': true,
      'data': {
        '_id': 'g1',
        'owner': {'_id': 'o1', 'name': 'Rahul Verma', 'email': 'rahul@ironfit.in', 'mobNo': '9876543210', 'role': 'owner'},
        'gymName': 'Iron Fit Gym',
        'address': '12, MG Road, Near City Mall',
        'city': 'Pune',
        'state': 'Maharashtra',
        'pincode': '411001',
        'description': description,
        'openingTime': '05:30 AM',
        'closingTime': '10:00 PM',
        'createdAt': '2026-03-14T06:30:00.000Z',
      },
    });

Widget gymDetailsApp(GymProfileCubit cubit) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: BlocProvider<GymProfileCubit>.value(value: cubit, child: const GymDetailsPage()),
    );

Widget editGymApp(GymProfileCubit cubit) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: BlocProvider<GymProfileCubit>.value(value: cubit, child: const UpdateGymProfilePage()),
    );

Widget createGymApp([GymProfileCubit? cubit, Widget home = const CreateGymProfilePage()]) => MultiBlocProvider(
      providers: [
        BlocProvider<GymProfileCubit>.value(value: cubit ?? GymProfileCubit()),
        BlocProvider<OwnerDashboardCubit>(create: (_) => OwnerDashboardCubit()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: home,
      ),
    );

Widget changePasswordApp() => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const ChangePasswordPage(),
    );

void main() {
  setUpAll(loadRealFonts);

  final cases = <(String, Widget Function())>[
    ('gym_details', () => gymDetailsApp(FakeGymProfileCubit(GymProfileDataSuccess(fullGym())))),
    ('change_password', changePasswordApp),
    ('create_gym', createGymApp),
    ('gym_none', () => gymDetailsApp(FakeGymProfileCubit(GymProfileError('Gym profile not found')))),
    ('edit_gym', () => editGymApp(FakeGymProfileCubit(GymProfileDataSuccess(fullGym())))),
  ];
  for (final (name, make) in cases) {
    testWidgets('screenshot: $name', (t) async {
      usePhoneSize(t);
      final key = GlobalKey();
      await t.pumpWidget(RepaintBoundary(key: key, child: make()));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      await savePng(t, key, name);
    }, skip: screenshotDir == null);
  }
}

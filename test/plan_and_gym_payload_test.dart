// What the plan and gym forms send to the server (written against the old pages,
// step 4.3 group 3): the new design may not change it.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/network/dio_client.dart';
import 'package:zymmanagement/owner/features/home/presentation/cubit/owner_dashboard_cubit.dart';
import 'package:zymmanagement/owner/features/plan/presentation/cubit/plan_cubit.dart';
import 'package:zymmanagement/owner/features/plan/presentation/pages/add_plan__page.dart';
import 'package:zymmanagement/owner/features/profile/presentation/cubit/gym_profile_cubit.dart';
import 'package:zymmanagement/owner/features/profile/presentation/cubit/gym_profile_state.dart';
import 'package:zymmanagement/owner/features/profile/presentation/pages/create_gym_profile_page.dart';
import 'package:zymmanagement/owner/features/profile/presentation/pages/update_gym_profile_page.dart';
import 'package:zymmanagement/theme/app_theme.dart';

import 'member_form_payload_test.dart' show fieldsOf;
import 'screens/gym_form_helper.dart';
import 'screens/gym_pages_screen_test.dart' show fullGym;
import 'screens/plans_screen_test.dart' show plansOf, planSample;
import 'two_gyms_test.dart' show Server;

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  (int, Object) stop() => (400, {'success': false, 'message': 'stop here'});

  Future<Server> open(WidgetTester t, Widget page, {GymProfileCubit? gym}) async {
    t.view.physicalSize = const Size(1000, 4000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = Server({
      '/plans/allplan': () => (200, {'success': true, 'data': []}),
      '/plans/create': stop,
      '/plans/update/p3': stop,
      '/gym-profile/create': stop,
      '/gym-profile/update': stop,
    });
    DioClient.dio.httpClientAdapter = s;
    await t.pumpWidget(MultiBlocProvider(
      providers: [
        BlocProvider<PlanCubit>(create: (_) => PlanCubit()),
        BlocProvider<GymProfileCubit>.value(value: gym ?? GymProfileCubit()),
        BlocProvider<OwnerDashboardCubit>(create: (_) => OwnerDashboardCubit()),
      ],
      child: MaterialApp(theme: AppTheme.lightTheme, home: page),
    ));
    await t.pumpAndSettle();
    return s;
  }

  Future<void> tap(WidgetTester t, String text) async {
    await t.tap(find.text(text));
    await t.pumpAndSettle();
  }

  testWidgets('create a plan', (t) async {
    final s = await open(t, const AddPlanPage());
    await tap(t, '6 Months');
    await t.enterText(find.byType(TextFormField).first, '7000');
    await t.enterText(find.byType(TextFormField).last, ' Cardio too ');
    await t.pump();
    await tap(t, 'Create plan');
    await tap(t, 'Create');
    expect(s.calls.last, 'POST /plans/create');
    expect(jsonDecode(s.sent.last), {
      'planName': '6 Months', 'durationInMonths': 6, 'price': 7000, 'description': 'Cardio too',
    });
  });

  testWidgets('edit a plan', (t) async {
    final plan = plansOf(planSample).data!.firstWhere((p) => p.id == 'p3');
    final s = await open(t, AddPlanPage(plan: plan));
    await t.enterText(find.byType(TextFormField).first, '4200');
    await t.pump();
    await tap(t, 'Save plan');
    await tap(t, 'Save');
    expect(s.calls.last, 'PUT /plans/update/p3');
    expect(jsonDecode(s.sent.last), {
      'planName': 'Quarterly', 'durationInMonths': 3, 'price': 4200, 'description': '',
    });
  });

  testWidgets('create the gym', (t) async {
    final s = await open(t, const CreateGymProfilePage());
    await enterGym(t, gymNameField, 'Iron Fit');
    await enterGym(t, streetField, '12, MG Road');
    await enterGym(t, 'City', 'Pune');
    await enterGym(t, 'State', 'Maharashtra');
    await enterGym(t, 'Pincode', '411001');
    await chooseTime(t, opensField, '5', '30', 'AM');
    await chooseTime(t, closesField, '10', '05', 'PM');
    await tap(t, 'Create gym');
    expect(s.calls, ['POST /gym-profile/create']);
    expect(fieldsOf(s.sent.single), {
      'gymName': 'Iron Fit', 'address': '12, MG Road', 'city': 'Pune', 'state': 'Maharashtra',
      // Before this step '5:30 AM'; now written as Edit gym does.
      'pincode': '411001', 'description': '', 'openingTime': '05:30 AM', 'closingTime': '10:05 PM',
    });
  });

  testWidgets('edit the gym', (t) async {
    final s = await open(t, const UpdateGymProfilePage(),
        gym: GymProfileCubit()..emit(GymProfileDataSuccess(fullGym())));
    await t.enterText(find.widgetWithText(TextFormField, 'Pune'), ' Mumbai ');
    await t.pump();
    await tap(t, 'Save changes');
    expect(s.calls, ['PUT /gym-profile/update']);
    expect(fieldsOf(s.sent.single), {
      'gymName': 'Iron Fit Gym', 'address': '12, MG Road, Near City Mall', 'city': 'Mumbai',
      'state': 'Maharashtra', 'pincode': '411001',
      'description': 'Strength and cardio gym with personal trainers.',
      'openingTime': '05:30 AM', 'closingTime': '10:00 PM',
    });
  });
}

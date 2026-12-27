// Screenshots of Plans and Add / Edit plan (see screenshot_helper.dart).
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/plan/presentation/cubit/plan_cubit.dart';
import 'package:zymmanagement/owner/features/plan/presentation/cubit/plan_state.dart';
import 'package:zymmanagement/owner/features/plan/presentation/pages/add_plan__page.dart';
import 'package:zymmanagement/owner/features/plan/presentation/pages/plan_details_page.dart';
import 'package:zymmanagement/owner/models/gym_plan_response.dart';
import 'package:zymmanagement/theme/app_theme.dart';

import 'screenshot_helper.dart';

GymPlansResponse plansOf(List<Map<String, dynamic>> data) =>
    GymPlansResponse.fromJson({
      'success': true,
      'totalPlans': data.length,
      'data': [for (final p in data) if (p['isActive'] != false) p],
      'disabledPlans': [for (final p in data) if (p['isActive'] == false) p],
    });

final planSample = [
  {'_id': 'p12', 'planName': 'Annual', 'durationInMonths': 12, 'price': 12000, 'isActive': true, 'description': 'Best value. Includes a diet chart every month.'},
  {'_id': 'p1', 'planName': '1 Month', 'durationInMonths': 1, 'price': 1500, 'isActive': true, 'memberCount': 42},
  {'_id': 'p3', 'planName': 'Quarterly', 'durationInMonths': 3, 'price': 4000, 'isActive': true},
  {'_id': 'p6', 'planName': 'Half Yearly', 'durationInMonths': 6, 'price': 7000, 'isActive': true},
];

final stoppedSample = {'_id': 'old', 'planName': 'Old Offer', 'durationInMonths': 2, 'price': 999, 'isActive': false, 'memberCount': 3};

/// Plans from memory; create / update / disable recorded, success unless told.
class FakePlans extends PlanCubit {
  List<Map<String, dynamic>> data;
  String? loadError;
  String? saveError;
  final calls = <String>[];
  int loads = 0;
  FakePlans(this.data, {this.loadError, this.saveError});

  @override
  Future<void> getAllPlans() async {
    loads++;
    emit(PlanDetailsLoading());
    if (loadError != null) {
      emit(PlanDetailsError(loadError!));
      return;
    }
    emit(PlanDetailsLoaded(plansOf(data)));
  }

  @override
  Future<void> createPlan({required String planName, required int durationInMonths, required int price, required String description}) async {
    calls.add('create $planName $durationInMonths $price');
    emit(PlanCreateLoading());
    if (saveError != null) return emit(PlanCreateError(saveError!));
    data = [...data, {'_id': 'n', 'planName': planName, 'durationInMonths': durationInMonths, 'price': price, 'isActive': true}];
    emit(PlanCreateSuccess('Plan created successfully'));
  }

  @override
  Future<void> updatePlan({required String id, required String planName, required int durationInMonths, required int price, required String description}) async {
    calls.add('update $id $planName $durationInMonths $price');
    emit(PlanUpdateLoading());
    if (saveError != null) return emit(PlanUpdateError(saveError!));
    emit(PlanUpdateSuccess('Plan updated successfully'));
  }

  @override
  Future<void> disablePlan({required String id}) async {
    calls.add('disable $id');
    emit(PlanOfferLoading());
    _offer(id, false);
    emit(PlanOfferSuccess('Plan disabled successfully'));
    await getAllPlans();
  }

  @override
  Future<void> enablePlan({required String id}) async {
    calls.add('enable $id');
    emit(PlanOfferLoading());
    if (saveError != null) return emit(PlanOfferError(saveError!));
    _offer(id, true);
    emit(PlanOfferSuccess('Plan enabled successfully'));
    await getAllPlans();
  }

  void _offer(String id, bool on) =>
      data = [for (final p in data) p['_id'] == id ? {...p, 'isActive': on} : p];
}

Widget plansApp(PlanCubit cubit, {Widget home = const PlanDetailsPage()}) => BlocProvider<PlanCubit>.value(
      value: cubit,
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: AppTheme.lightTheme, home: home),
    );

void main() {
  setUpAll(loadRealFonts);

  final cases = <(String, Widget Function())>[
    ('plans', () => plansApp(FakePlans(planSample))),
    ('plans_stopped', () => plansApp(FakePlans([...planSample.take(2), stoppedSample]))),
    ('plans_empty', () => plansApp(FakePlans(const []))),
    ('plan_new', () => plansApp(FakePlans(planSample.take(2).toList()), home: const AddPlanPage())),
    ('plan_new_all_added', () => plansApp(FakePlans(planSample), home: const AddPlanPage())),
    ('plan_edit', () => plansApp(FakePlans(planSample), home: AddPlanPage(plan: plansOf(planSample).data![2]))),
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

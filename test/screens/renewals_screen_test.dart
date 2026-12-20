// Screenshots of Renewals (ending soon / expired) and the Renew sheet (see screenshot_helper.dart).
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/expiredplan/presentation/cubit/expired_plan_cubit.dart';
import 'package:zymmanagement/owner/features/expiredplan/presentation/cubit/expired_plan_state.dart';
import 'package:zymmanagement/owner/features/expiredplan/presentation/cubit/renew_member_cubit.dart';
import 'package:zymmanagement/owner/features/expiredplan/presentation/pages/expired_plan_details.dart';
import 'package:zymmanagement/owner/features/expiredplan/presentation/pages/renew_member_page.dart';
import 'package:zymmanagement/owner/features/home/presentation/cubit/owner_dashboard_cubit.dart';
import 'package:zymmanagement/owner/features/plan/presentation/cubit/plan_cubit.dart';
import 'package:zymmanagement/owner/features/plan/presentation/cubit/plan_state.dart';
import 'package:zymmanagement/owner/models/expiredplan_response.dart';
import 'package:zymmanagement/owner/models/expiringsoonplan_response.dart';
import 'package:zymmanagement/owner/models/gym_plan_response.dart';
import 'package:zymmanagement/theme/app_theme.dart';

import 'screenshot_helper.dart';

String endIn(int days) {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day + days, 23, 59).toUtc().toIso8601String();
}

Map<String, dynamic> m(String id, String name, int endsIn, {String plan = '1 Month', bool userOnly = false}) => {
      '_id': id,
      if (!userOnly) 'name': name,
      if (!userOnly) 'mobNo': '98$id$id$id$id',
      'user': {'_id': 'u$id', 'name': name, 'mobNo': '98$id$id$id$id'},
      'plan': {'_id': 'p$id', 'planName': plan},
      'expiryDate': endIn(endsIn),
      'memberStatus': endsIn < 0 ? 'expired' : 'active',
    };

final soonSample = [
  m('1', 'Priya Sharma', 0),
  m('2', 'Arjun Mehta', 1, plan: 'Quarterly'),
  m('3', 'Sneha Patil', 4),
  m('4', 'Karan Joshi', 6, plan: 'Annual', userOnly: true),
];
final expiredSample = [
  m('5', 'Vikram Singh', -1),
  m('6', 'Neha Gupta', -12, plan: 'Quarterly'),
  m('7', 'Rohit Kumar', -52),
];

class FakeExpiredCubit extends ExpiredPlanCubit {
  final List<Map<String, dynamic>> soon;
  final List<Map<String, dynamic>> ended;
  final String? error;
  int loads = 0;
  FakeExpiredCubit({this.soon = const [], this.ended = const [], this.error});

  @override
  Future<void> fetchAll() async {
    loads++;
    if (error != null) {
      emit(ExpiredPlanError(error!));
      return;
    }
    expiringSoonPlan = ExpiringSoonPlan.fromJson({
      'success': true,
      'pagination': {'totalMembers': soon.length, 'totalPages': 1, 'currentPage': 1, 'hasNextPage': false},
      'data': soon,
    });
    expiredPlan = ExpiredPlan.fromJson({
      'success': true,
      'pagination': {'totalMembers': ended.length, 'totalPages': 1, 'currentPage': 1, 'hasNextPage': false},
      'data': ended,
    });
    emit(const ExpiredPlanLoaded());
  }
}

final samplePlans = GymPlansResponse.fromJson({
  'success': true,
  'data': [
    {'_id': 'p1', 'planName': '1 Month', 'durationInMonths': 1, 'price': 1500, 'isActive': true},
    {'_id': 'p3', 'planName': 'Quarterly', 'durationInMonths': 3, 'price': 4000, 'isActive': true},
    {'_id': 'p12', 'planName': 'Annual', 'durationInMonths': 12, 'price': 12000, 'isActive': true},
    {'_id': 'old', 'planName': 'Old Festival Offer', 'durationInMonths': 2, 'price': 999, 'isActive': false},
  ],
});

class FakePlanCubit extends PlanCubit {
  @override
  Future<void> getAllPlans() async => emit(PlanDetailsLoaded(samplePlans));
}

Widget renewalsApp(ExpiredPlanCubit cubit, {int tab = 0}) => MultiBlocProvider(
      providers: [
        BlocProvider<ExpiredPlanCubit>.value(value: cubit),
        BlocProvider<OwnerDashboardCubit>(create: (_) => OwnerDashboardCubit()),
        BlocProvider<PlanCubit>(create: (_) => FakePlanCubit()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: ExpiredMemberDetails(initialTab: tab),
      ),
    );

Widget renewSheetApp({required DateTime? expiry, bool allowRejoin = false}) => MultiBlocProvider(
      providers: [
        BlocProvider<ExpiredPlanCubit>(create: (_) => FakeExpiredCubit()),
        BlocProvider<PlanCubit>(create: (_) => FakePlanCubit()..getAllPlans()),
        BlocProvider<RenewMemberCubit>(create: (_) => RenewMemberCubit()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: Scaffold(
          backgroundColor: Colors.black54,
          body: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              height: 740,
              child: RenewMemberPage(
                memberId: 'm7',
                expiryDate: expiry,
                allowRejoin: allowRejoin,
                memberName: 'Rohit Kumar',
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  setUpAll(loadRealFonts);

  final cases = <(String, Widget Function())>[
    ('renewals_soon', () => renewalsApp(FakeExpiredCubit(soon: soonSample, ended: expiredSample))),
    ('renewals_expired', () => renewalsApp(FakeExpiredCubit(soon: soonSample, ended: expiredSample), tab: 1)),
    ('renew_sheet', () => renewSheetApp(expiry: DateTime.now().subtract(const Duration(days: 52)), allowRejoin: true)),
  ];
  for (final (name, make) in cases) {
    testWidgets('screenshot: $name', (t) async {
      usePhoneSize(t);
      final key = GlobalKey();
      await t.pumpWidget(RepaintBoundary(key: key, child: make()));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      if (name == 'renew_sheet') {
        await t.tap(find.text('1 Month'));
        await t.pump();
      }
      await savePng(t, key, name);
    }, skip: screenshotDir == null);
  }
}

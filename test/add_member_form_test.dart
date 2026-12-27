// Adding / editing a member who came along from the gym's register (step 3.1).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/member/presentation/cubit/member_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/pages/add_member_page.dart';
import 'package:zymmanagement/owner/features/plan/presentation/cubit/plan_cubit.dart';
import 'package:zymmanagement/owner/models/member_response.dart';

import 'screens/plans_screen_test.dart' show FakePlans, planSample;

class SavedMembers extends MemberCubit {
  final calls = <String>[];

  @override
  Future<void> addMember({
    required String name,
    required String age,
    required String mobNo,
    required String aadhaarNo,
    required String email,
    required String password,
    required String planId,
    required String paymentMode,
    required File? profilePhoto,
    bool isExistingMember = false,
    String? customExpiryDate,
    String? joiningDate,
  }) async =>
      calls.add('add $name $planId existing=$isExistingMember ends=${customExpiryDate != null}');

  @override
  Future<void> updateMember({
    required String memberId,
    required String name,
    required String age,
    required String mobNo,
    required String aadhaarNo,
    required String email,
    required String planId,
    File? profilePhoto,
    String? customExpiryDate,
  }) async =>
      calls.add('update $memberId $planId');
}

void main() {
  Future<SavedMembers> open(WidgetTester t, {MemberData? member}) async {
    t.view.physicalSize = const Size(1000, 4000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final saved = SavedMembers();
    await t.pumpWidget(MultiBlocProvider(
      providers: [
        BlocProvider<MemberCubit>.value(value: saved),
        BlocProvider<PlanCubit>.value(value: FakePlans(planSample)),
      ],
      child: MaterialApp(home: AddMemberPage(member: member)),
    ));
    await t.pumpAndSettle();
    return saved;
  }

  Future<void> pick(WidgetTester t, String plan) async {
    await t.tap(find.byType(DropdownButtonFormField<String>).last);
    await t.pumpAndSettle();
    await t.tap(find.textContaining(plan).last);
    await t.pumpAndSettle();
  }

  testWidgets('existing member: the plan must be picked, then it is sent with the end date', (t) async {
    final saved = await open(t);
    await t.enterText(find.widgetWithText(TextFormField, 'Enter full name'), 'Rahul');
    await t.enterText(find.widgetWithText(TextFormField, 'Enter email address'), 'rahul@test.local');
    await t.enterText(find.widgetWithText(TextFormField, 'Enter 10-digit mobile number'), '9876543210');
    await t.tap(find.byType(Switch));
    await t.pumpAndSettle();
    expect(find.text('Current Plan'), findsOneWidget);
    expect(find.text('Payment Mode'), findsNothing);
    await t.tap(find.text('Select Expiry Date'));
    await t.pumpAndSettle();
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();

    await t.tap(find.text('Save Member'));
    await t.pumpAndSettle();
    expect(find.text('Please select a plan'), findsOneWidget);
    expect(saved.calls, isEmpty);

    await pick(t, 'Quarterly');
    await t.tap(find.text('Save Member'));
    await t.pumpAndSettle();
    expect(saved.calls, ['add Rahul p3 existing=true ends=true']);
  });

  MemberData rahul(Map<String, dynamic> plan) => MemberData.fromJson({
        '_id': 'm1',
        'name': 'Rahul',
        'mobNo': '9876543210',
        'user': {'_id': 'u1', 'name': 'Rahul', 'email': 'rahul@test.local', 'mobNo': '9876543210'},
        'plan': plan,
        'isExistingMember': true,
        'joiningDate': '2023-04-10T06:30:00.000Z',
        'expiryDate': '2027-03-15T18:29:59.999Z',
        'createdAt': '2026-10-01T06:30:00.000Z',
      });

  testWidgets('edit: the plan of an existing member can be corrected', (t) async {
    final saved = await open(t, member: rahul({'_id': 'p3', 'planName': 'Quarterly', 'durationInMonths': 3}));
    await pick(t, 'Half Yearly');
    await t.tap(find.text('Update Member'));
    await t.pumpAndSettle();
    expect(saved.calls, ['update m1 p6']);
  });

  testWidgets('edit: a plan no longer offered is shown and kept', (t) async {
    final saved = await open(t, member: rahul({'_id': 'old', 'planName': 'Summer Offer', 'durationInMonths': 2}));
    expect(find.text('Summer Offer'), findsOneWidget);
    await t.tap(find.text('Update Member'));
    await t.pumpAndSettle();
    expect(saved.calls, ['update m1 old']);
  });
}

// What the member form sends to the server (written against the old form, step
// 4.3 group 2): the new design may not change a single field.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/network/dio_client.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/member_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/pages/add_member_page.dart';
import 'package:zymmanagement/owner/features/plan/presentation/cubit/plan_cubit.dart';
import 'package:zymmanagement/owner/models/member_response.dart';
import 'package:zymmanagement/theme/app_theme.dart';

import 'screens/member_form_helper.dart';
import 'screens/plans_screen_test.dart' show FakePlans, planSample;
import 'two_gyms_test.dart' show Server;

/// The fields of the form as they were sent.
Map<String, String> fieldsOf(String sent) => {
      for (final m in RegExp('name="(.*?)"\r\n\r\n(.*?)\r\n--', dotAll: true).allMatches(sent))
        m[1]!: m[2]!,
    };

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  Future<Server> open(WidgetTester t, [MemberData? member]) async {
    t.view.physicalSize = const Size(1000, 4000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    (int, Object) stop() => (400, {'success': false, 'message': 'stop here'});
    final s = Server({'/members/add': stop, '/members/update/m1': stop});
    DioClient.dio.httpClientAdapter = s;
    await t.pumpWidget(MultiBlocProvider(
      providers: [
        BlocProvider<MemberCubit>(create: (_) => MemberCubit()),
        BlocProvider<PlanCubit>.value(value: FakePlans(planSample)),
      ],
      child: MaterialApp(theme: AppTheme.lightTheme, home: AddMemberPage(member: member)),
    ));
    await t.pumpAndSettle();
    return s;
  }

  Future<void> ok(WidgetTester t, String field) async {
    await t.tap(find.text(field));
    await t.pumpAndSettle();
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
  }

  Future<void> details(WidgetTester t) async {
    await openMoreDetails(t);
    await enter(t, 'Enter email address', ' rahul@test.local ');
    await enter(t, 'Enter age', '27');
    await enter(t, 'Enter Aadhaar number', '123412341234');
  }

  testWidgets('new member', (t) async {
    final s = await open(t);
    await enter(t, 'Enter full name', ' Rahul Verma ');
    await enter(t, 'Enter 10-digit mobile number', '98765432109'); // the 11th digit is refused
    await details(t);
    await choosePayment(t, 'UPI');
    await choosePlan(t, 'Quarterly');
    await save(t);
    expect(s.calls, ['POST /members/add']);
    expect(fieldsOf(s.sent.single), {
      'name': 'Rahul Verma', 'age': '27', 'mobNo': '9876543210', 'aadhaarNo': '123412341234',
      'email': 'rahul@test.local', 'planId': 'p3', 'paymentMode': 'upi',
    });
  });

  testWidgets('new member with only what is needed', (t) async {
    final s = await open(t);
    await enter(t, 'Enter full name', 'Rahul');
    await enter(t, 'Enter 10-digit mobile number', '9876543210');
    await choosePlan(t, 'Quarterly');
    await save(t);
    expect(fieldsOf(s.sent.single), {
      'name': 'Rahul', 'age': '', 'mobNo': '9876543210', 'aadhaarNo': '',
      'email': '', 'planId': 'p3', 'paymentMode': 'cash',
    });
  });

  testWidgets('existing member; then changed back to new', (t) async {
    final s = await open(t);
    await enter(t, 'Enter full name', 'Rahul');
    await enter(t, 'Enter 10-digit mobile number', '9876543210');
    await chooseExisting(t, true);
    await ok(t, startDateHint);
    await ok(t, 'Select end date');
    await choosePlan(t, 'Half Yearly');
    await save(t);
    final n = DateTime.now();
    expect(fieldsOf(s.sent.single), {
      'name': 'Rahul', 'age': '', 'mobNo': '9876543210', 'aadhaarNo': '',
      'email': '', 'planId': 'p6', 'paymentMode': 'cash', 'isExistingMember': 'true',
      'joiningDate': DateTime(n.year, n.month, n.day).toIso8601String(),
      'customExpiryDate': DateTime(n.year, n.month, n.day + 30, 23, 59, 59).toIso8601String(),
    });

    await chooseExisting(t, false);
    await choosePlan(t, 'Quarterly');
    await save(t);
    expect(fieldsOf(s.sent.last), {
      'name': 'Rahul', 'age': '', 'mobNo': '9876543210', 'aadhaarNo': '',
      'email': '', 'planId': 'p3', 'paymentMode': 'cash',
    });
  });

  testWidgets('edit: a locked plan is sent as it is, without dates', (t) async {
    final s = await open(t, formMember(existing: false));
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    await openMoreDetails(t);
    await enter(t, 'Enter age', '31');
    await save(t);
    expect(s.calls, ['PUT /members/update/m1']);
    expect(fieldsOf(s.sent.single), {
      'name': 'Rahul Verma', 'age': '31', 'mobNo': '9876543210', 'aadhaarNo': '123412341234',
      'email': 'rahul@test.local', 'planId': 'p3',
    });
  });

  testWidgets('edit: an existing member with a new plan and end date', (t) async {
    final s = await open(t, formMember(existing: true));
    await choosePlan(t, 'Half Yearly');
    await save(t);
    final before = fieldsOf(s.sent.single);
    expect(DateTime.parse(before.remove('customExpiryDate')!).toUtc(),
        DateTime.utc(2027, 3, 15, 12, 0, 0));
    expect(before, {
      'name': 'Rahul Verma', 'age': '27', 'mobNo': '9876543210', 'aadhaarNo': '123412341234',
      'email': 'rahul@test.local', 'planId': 'p6',
    });
    await ok(t, '15 Mar 2027');
    await save(t);
    expect(fieldsOf(s.sent.last)['customExpiryDate'],
        DateTime(2027, 3, 15, 23, 59, 59).toIso8601String());
  });
}

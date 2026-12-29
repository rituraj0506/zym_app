// Screenshots of the owner's screens about one member (see screenshot_helper.dart).
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/member/presentation/cubit/member_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/pages/add_member_page.dart';
import 'package:zymmanagement/owner/features/member/presentation/pages/member_profile_sheet.dart';
import 'package:zymmanagement/owner/features/member/presentation/widgets/share_login_sheet.dart';
import 'package:zymmanagement/owner/features/plan/presentation/cubit/plan_cubit.dart';
import 'package:zymmanagement/owner/models/member_login.dart';
import 'package:zymmanagement/owner/models/member_response.dart';
import 'package:zymmanagement/theme/app_theme.dart';

import 'member_form_helper.dart';
import 'plans_screen_test.dart' show FakePlans, planSample;
import 'renewals_screen_test.dart' as renewals;
import 'screenshot_helper.dart';

Widget formApp({MemberData? member, List<Map<String, dynamic>>? plans}) => MultiBlocProvider(
      providers: [
        BlocProvider<MemberCubit>(create: (_) => MemberCubit()),
        BlocProvider<PlanCubit>(create: (_) => FakePlans(plans ?? planSample)),
      ],
      child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          home: AddMemberPage(member: member)),
    );

/// A page with a button that opens a sheet.
Widget sheetApp(void Function(BuildContext) open) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: Builder(
            builder: (c) => TextButton(onPressed: () => open(c), child: const Text('open'))),
      ),
    );

Widget profileApp(MemberData member) =>
    sheetApp((c) => MemberProfileSheet.show(c, member: member));

Widget loginApp([String name = 'Rahul Verma']) => sheetApp((c) => ShareLoginSheet.show(
    c, MemberLogin(name: name, gymName: 'Iron House', mobNo: '9876543210', password: '04827193')));

Future<void> openSheet(WidgetTester t) async {
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
}

/// The remove sheet of the first expired member.
Widget removeApp() => renewals
    .renewalsApp(renewals.FakeExpiredCubit(ended: renewals.expiredSample), tab: 1);
Future<void> openRemove(WidgetTester t) async {
  await t.tap(find.byTooltip('More').first);
  await t.pumpAndSettle();
  await t.tap(find.text('Delete member'));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadRealFonts);

  final cases = <(String, Widget Function(), Future<void> Function(WidgetTester)?)>[
    ('member_add', formApp, null),
    ('member_add_missing', formApp, save),
    ('member_add_existing', formApp, (t) => chooseExisting(t, true)),
    ('member_add_no_plans', () => formApp(plans: const []), null),
    ('member_edit', () => formApp(member: formMember(existing: false)), null),
    ('member_edit_existing', () => formApp(member: formMember(existing: true)), null),
    ('member_profile', () => profileApp(formMember(existing: false)), openSheet),
    ('member_login', loginApp, openSheet),
    ('member_remove', removeApp, openRemove),
  ];
  for (final (name, make, then) in cases) {
    testWidgets('screenshot: $name', (t) async {
      usePhoneSize(t);
      final key = GlobalKey();
      await t.pumpWidget(RepaintBoundary(key: key, child: make()));
      await t.pumpAndSettle();
      await then?.call(t);
      await savePng(t, key, name);
    }, skip: screenshotDir == null);
  }
}

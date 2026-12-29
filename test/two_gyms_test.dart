// Market release step 3.4: a member of two gyms.
import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:zymmanagement/login_screen.dart';
import 'package:zymmanagement/network/dio_client.dart';
import 'package:zymmanagement/network/secure_storge.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/member_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/member_state.dart';
import 'package:zymmanagement/owner/features/member/presentation/pages/add_member_page.dart';
import 'package:zymmanagement/owner/features/plan/presentation/cubit/plan_cubit.dart';
import 'package:zymmanagement/theme/app_theme.dart';
import 'package:zymmanagement/user/features/gyms/choose_gym_page.dart';
import 'package:zymmanagement/user/features/home/presentation/cubit/user_dashboard_cubit.dart';
import 'package:zymmanagement/user/features/notification/presentation/cubit/user_notification_cubit.dart';
import 'package:zymmanagement/user/features/profile/presentation/cubit/user_profile_cubit.dart';
import 'package:zymmanagement/user/features/profile/presentation/pages/user_profile_page.dart';
import 'package:zymmanagement/user/model/user_notification_response.dart';

import 'screens/plans_screen_test.dart' show FakePlans, planSample;
import 'screens/screenshot_helper.dart';

class Server implements HttpClientAdapter {
  final Map<String, FutureOr<(int, Object)> Function()> answers;
  final calls = <String>[];
  final sent = <String>[];
  Server(this.answers);

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    calls.add('${o.method} ${o.path}');
    sent.add(s == null ? '' : latin1.decode([for (final part in await s.toList()) ...part]));
    final (status, body) = await answers[o.path]!();
    return ResponseBody.fromString(jsonEncode(body), status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> gym(String id, String name, {bool running = true, String status = 'active', bool current = false}) => {
      'memberId': id, 'gymName': name, 'address': 'MG Road', 'status': status,
      'expiryDate': '2030-03-15T18:29:59.999Z', 'running': running, 'current': current,
    };
(int, Object) gyms(List<Object> list) => (200, {'success': true, 'data': list});
(int, Object) profile(String name, int count) => (200, {
      'success': true,
      'data': {
        '_id': 'm', 'gyms': count, 'memberStatus': 'active',
        'user': {'_id': 'u', 'name': name, 'mobNo': '9800000001'},
        'gym': {'_id': 'g', 'gymName': name, 'address': 'MG Road'},
      },
    });

void main() {
  setUpAll(loadRealFonts);
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({'dashboard_cache': '{}', 'cached_user_profile': '{"success":true}'});
  });

  final key = GlobalKey();
  Server serve(Map<String, FutureOr<(int, Object)> Function()> answers) {
    final s = Server(answers);
    DioClient.dio.httpClientAdapter = s;
    return s;
  }

  Future<void> open(WidgetTester t, Widget page, {UserProfileCubit? profileCubit}) async {
    usePhoneSize(t, size: const Size(390, 1400));
    await t.pumpWidget(MultiBlocProvider(
      providers: [
        BlocProvider<UserDashboardCubit>(create: (_) => UserDashboardCubit()),
        BlocProvider<UserNotificationCubit>(create: (_) => UserNotificationCubit()),
        BlocProvider<UserProfileCubit>.value(value: profileCubit ?? UserProfileCubit()),
      ],
      child: RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          home: page,
          routes: {'/dashboardContainer': (_) => const Text('member home')},
        ),
      ),
    ));
    await t.pumpAndSettle();
  }

  for (final several in [true, false]) {
    testWidgets('login with chooseGym=$several', (t) async {
      serve({
        '/users/login': () => (200, {
              'success': true, 'token': 'tok',
              'data': {'role': 'member', 'mustChangePassword': false, 'chooseGym': several},
            }),
        '/members/my-gyms': () => gyms([gym('b', 'Bravo Gym', current: true), gym('a', 'Alpha Gym')]),
      });
      await open(t, const LoginScreen());
      await t.enterText(find.byType(TextFormField).first, '9800000001');
      await t.enterText(find.byType(TextFormField).last, 'mine-123');
      await t.tap(find.text('Login'));
      await t.pumpAndSettle();
      expect(find.byType(ChooseGymPage), several ? findsOneWidget : findsNothing);
      expect(find.text('member home'), several ? findsNothing : findsOneWidget);
      expect(await SecureStorageService.getToken(), 'tok');
    });
  }

  testWidgets('choosing a gym saves it, forgets the last gym and opens the home', (t) async {
    final s = serve({
      '/members/my-gyms': () => gyms([
            gym('b', 'Bravo Gym', current: true), gym('a', 'Alpha Gym'),
            gym('c', 'Closed Gym', running: false, status: 'paused'), gym('d', 'Old Gym', running: false, status: 'expired'),
          ]),
      '/members/my-gyms/a': () => (200, {'success': true}),
    });
    await open(t, const ChooseGymPage());
    await savePng(t, key, 'choose_gym');
    for (final off in ['Closed Gym', 'Old Gym']) {
      await t.tap(find.text(off));
      await t.pumpAndSettle();
    }
    expect(s.calls, ['GET /members/my-gyms']);

    final before = SecureStorageService.logouts;
    await t.tap(find.text('Alpha Gym'));
    await t.pumpAndSettle();
    expect(s.calls.last, 'PUT /members/my-gyms/a');
    expect(find.text('member home'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect([prefs.getString('dashboard_cache'), prefs.getString('cached_user_profile')], [null, null]);
    expect(SecureStorageService.logouts, before + 1); // late answers of the last gym are refused
  });

  testWidgets('a refusal says why and stays; no running plan: an ended one can be opened', (t) async {
    serve({
      '/members/my-gyms': () => gyms([gym('d', 'Old Gym', running: false, status: 'expired')]),
      '/members/my-gyms/d': () => (403, {'success': false, 'message': "This gym's account is inactive."}),
    });
    await open(t, const ChooseGymPage());
    await t.tap(find.text('Old Gym'));
    await t.pumpAndSettle();
    expect(find.text("This gym's account is inactive."), findsOneWidget);
    expect(find.byType(ChooseGymPage), findsOneWidget);
  });

  for (final count in [1, 2]) {
    testWidgets('Profile of a member of $count gym(s)', (t) async {
      serve({
        '/members/my-profile': () => profile('Alpha Gym', count),
        '/members/my-gyms': () => gyms([gym('a', 'Alpha Gym', current: true), gym('b', 'Bravo Gym')]),
      });
      await open(t, const UserProfilePage());
      await savePng(t, key, 'profile_$count');
      expect(find.text('Change gym'), count > 1 ? findsOneWidget : findsNothing);
      if (count == 1) return;
      await t.ensureVisible(find.text('Change gym'));
      await t.tap(find.text('Change gym'));
      await t.pumpAndSettle();
      expect(find.text('Bravo Gym'), findsOneWidget);
    });
  }

  test('a message knows its gym, also after it is read', () {
    final n = UserNotificationItem.fromJson({'_id': 'n', 'title': 't', 'message': 'm', 'gymName': 'Alpha Gym'});
    expect(n.copyWith(isRead: true).gymName, 'Alpha Gym');
  });

  group('owner adds a known number', () {
    Future<(Server, MemberCubit)> save(WidgetTester t) async {
      var nth = 0;
      final s = serve({
        '/members/add': () => nth++ == 0
            ? (409, {'success': false, 'knownLogin': true, 'message': 'This mobile number already uses GymFlow.'})
            : (400, {'success': false, 'message': 'stop here'}),
      });
      final cubit = MemberCubit();
      t.view.physicalSize = const Size(1000, 4000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MultiBlocProvider(
        providers: [
          BlocProvider<MemberCubit>.value(value: cubit),
          BlocProvider<PlanCubit>.value(value: FakePlans(planSample)),
        ],
        child: const MaterialApp(home: AddMemberPage()),
      ));
      await t.pumpAndSettle();
      await t.enterText(find.widgetWithText(TextFormField, 'Enter full name'), 'Rahul');
      await t.enterText(find.widgetWithText(TextFormField, 'Enter 10-digit mobile number'), '9876543210');
      await t.tap(find.byType(DropdownButtonFormField<String>).last);
      await t.pumpAndSettle();
      await t.tap(find.textContaining('Quarterly').last);
      await t.pumpAndSettle();
      await t.tap(find.text('Save member'));
      await t.pumpAndSettle();
      expect(find.text('This number already uses GymFlow'), findsOneWidget);
      expect(find.textContaining('9876543210'), findsWidgets);
      return (s, cubit);
    }

    testWidgets('confirmed: the same form is sent again with the confirmation', (t) async {
      final (s, _) = await save(t);
      await t.tap(find.text('Add to my gym'));
      await t.pumpAndSettle();
      expect(s.calls, ['POST /members/add', 'POST /members/add']);
      expect(s.sent[0], isNot(contains('confirmKnown')));
      expect(s.sent[1], contains('confirmKnown'));
      expect(s.sent[1], contains('Rahul'));
    });

    testWidgets('not confirmed: nothing is sent and the form can be saved again', (t) async {
      final (s, cubit) = await save(t);
      await t.tap(find.text('Check number'));
      await t.pumpAndSettle();
      expect(s.calls.length, 1);
      expect(cubit.state, isNot(isA<AddMemberLoading>()));
      expect(find.text('Save member'), findsOneWidget);
    });
  });
}

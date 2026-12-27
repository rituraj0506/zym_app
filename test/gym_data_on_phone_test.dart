// Market release step 1.6: after a logout, nothing of the last user's gym stays on the
// phone or arrives later, whoever logs in next.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:zymmanagement/clear_screens.dart';
import 'package:zymmanagement/network/dio_client.dart';
import 'package:zymmanagement/network/secure_storge.dart';
import 'package:zymmanagement/owner/features/attendance/presentation/cubit/attendance_by_date_cubit.dart';
import 'package:zymmanagement/owner/features/attendance/presentation/cubit/attendance_cubit.dart';
import 'package:zymmanagement/owner/features/expiredplan/presentation/cubit/expired_plan_cubit.dart';
import 'package:zymmanagement/owner/features/fee/cubit/member_fee_cubit.dart';
import 'package:zymmanagement/owner/features/fee/cubit/transaction_details_cubit.dart';
import 'package:zymmanagement/owner/features/home/presentation/cubit/owner_dashboard_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/active_member_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/inactive_member_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/member_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/search_member_cubit.dart';
import 'package:zymmanagement/owner/features/plan/presentation/cubit/plan_cubit.dart';
import 'package:zymmanagement/owner/features/profile/presentation/cubit/gym_profile_cubit.dart';
import 'package:zymmanagement/owner/features/sendnotification/presentation/cubit/send_notification_cubit.dart';
import 'package:zymmanagement/user/features/home/presentation/cubit/user_dashboard_cubit.dart';
import 'package:zymmanagement/user/features/notification/presentation/cubit/user_notification_cubit.dart';
import 'package:zymmanagement/user/features/profile/presentation/cubit/user_profile_cubit.dart';

/// Answers once [hold] is done (at once without it).
class FakeServer implements HttpClientAdapter {
  final Object body;
  final int status;
  final Future<void>? hold;
  FakeServer(this.body, {this.status = 200, this.hold});

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    await hold;
    return ResponseBody.fromString(jsonEncode(body), status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

/// Each cubit kept for the whole app, and a load that changes its state.
final Map<Cubit<Object?> Function(), Future<void> Function(dynamic)> cubits = {
  OwnerDashboardCubit.new: (c) => c.getDashboardData(),
  UserDashboardCubit.new: (c) => c.fetchUserDashboard(),
  UserNotificationCubit.new: (c) => c.fetchNotifications(),
  GymProfileCubit.new: (c) => c.getGymProfile(),
  PlanCubit.new: (c) => c.getAllPlans(),
  MemberCubit.new: (c) => c.getAllMembers(),
  SearchMemberCubit.new: (c) => c.searchMembers(keyword: 'ravi'),
  ActiveMemberCubit.new: (c) => c.getActiveMembers(),
  InActiveMemberCubit.new: (c) => c.getINActiveMembers(),
  UserProfileCubit.new: (c) => c.getUserProfile(),
  AttendanceCubit.new: (c) => c.fetchAttendanceData(),
  ExpiredPlanCubit.new: (c) => c.fetchAll(),
  AttendanceByDateCubit.new: (c) => c.fetchAttendanceByDate(selectedDate: DateTime(2026, 12, 27)),
  SendNotificationCubit.new: (c) => c.sendNotification(title: 't', message: 'm', targetType: 'all'),
  MemberFeeCubit.new: (c) => c.getPaymentHistory('m1'),
  TransactionDetailsCubit.new: (c) => c.fetchTransactionDetails(),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({'auth_token': 'gym-a', 'user_role': 'owner'});
    SharedPreferences.setMockInitialValues({});
  });

  test('every cubit in main.dart is cleared on logout and is tested here', () {
    final main = File('lib/main.dart').readAsStringSync();
    final kept = RegExp(r'=>\s*(\w+Cubit)\(\)').allMatches(main).map((m) => m[1]!).toSet();
    final clear = File('lib/clear_screens.dart').readAsStringSync();
    final cleared = RegExp(r'read<(\w+)>\(\)').allMatches(clear).map((m) => m[1]!).toSet();
    expect(kept, isNotEmpty);
    expect(cleared, kept);
    expect(cubits.keys.map((make) => make().runtimeType.toString()).toSet(), kept);
  });

  testWidgets('clearScreens brings every cubit back to its first state', (tester) async {
    final all = {for (final e in cubits.entries) e.key(): e.value};
    late BuildContext context;

    T get<T>() => all.keys.whereType<T>().single;
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: get<OwnerDashboardCubit>()),
          BlocProvider.value(value: get<UserDashboardCubit>()),
          BlocProvider.value(value: get<UserNotificationCubit>()),
          BlocProvider.value(value: get<GymProfileCubit>()),
          BlocProvider.value(value: get<PlanCubit>()),
          BlocProvider.value(value: get<MemberCubit>()),
          BlocProvider.value(value: get<SearchMemberCubit>()),
          BlocProvider.value(value: get<ActiveMemberCubit>()),
          BlocProvider.value(value: get<InActiveMemberCubit>()),
          BlocProvider.value(value: get<UserProfileCubit>()),
          BlocProvider.value(value: get<AttendanceCubit>()),
          BlocProvider.value(value: get<ExpiredPlanCubit>()),
          BlocProvider.value(value: get<AttendanceByDateCubit>()),
          BlocProvider.value(value: get<SendNotificationCubit>()),
          BlocProvider.value(value: get<MemberFeeCubit>()),
          BlocProvider.value(value: get<TransactionDetailsCubit>()),
        ],
        child: Builder(builder: (c) {
          context = c;
          return const SizedBox();
        }),
      ),
    );

    final first = {for (final c in all.keys) c: c.state.runtimeType};
    await tester.runAsync(() async {
      DioClient.dio.httpClientAdapter = FakeServer({"success": false, "message": "no"}, status: 400);
      for (final e in all.entries) {
        await e.value(e.key);
      }
    });
    for (final c in all.keys) {
      expect(c.state.runtimeType, isNot(first[c]), reason: '${c.runtimeType} should have changed');
    }

    clearScreens(context);
    for (final c in all.keys) {
      expect(c.state.runtimeType, first[c], reason: '${c.runtimeType} is not cleared');
    }
  });

  group('an answer that comes back after the logout', () {
    test('is neither shown nor saved, also when the next user is already logged in', () async {
      final hold = Completer<void>();
      DioClient.dio.httpClientAdapter = FakeServer(
        {"success": true, "data": {"gym": {"gymName": "Gym A"}}},
        hold: hold.future,
      );
      final cubit = OwnerDashboardCubit();
      final states = <Object>[];
      cubit.stream.listen(states.add);
      final loading = cubit.getDashboardData();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      await SecureStorageService.clearAll();
      await SecureStorageService.saveToken('gym-b');
      cubit.clearDashboard();
      hold.complete();
      await loading;
      await Future<void>.delayed(Duration.zero);

      expect(states.map((s) => s.runtimeType.toString()), isNot(contains('OwnerDashboardLoaded')));
      expect((await SharedPreferences.getInstance()).getString('dashboard_cache'), isNull);
      expect(await SecureStorageService.getToken(), 'gym-b');
    });

    test('the same answer without a logout is shown (the check above is real)', () async {
      DioClient.dio.httpClientAdapter = FakeServer({"success": true, "data": {"gym": {"gymName": "Gym A"}}});
      final cubit = OwnerDashboardCubit();
      await cubit.getDashboardData();
      expect(cubit.state.runtimeType.toString(), 'OwnerDashboardLoaded');
    });
  });
}

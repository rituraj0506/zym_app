// Market release step 1.3: a server that sleeps, and data that stays on screen.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:zymmanagement/network/connection_status.dart';
import 'package:zymmanagement/network/dio_client.dart';
import 'package:zymmanagement/network/retry.dart';
import 'package:zymmanagement/owner/features/home/presentation/cubit/owner_dashboard_cubit.dart';
import 'package:zymmanagement/owner/features/home/presentation/cubit/owner_dashboard_state.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/active_member_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/active_member_state.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/inactive_member_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/inactive_member_state.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/member_cubit.dart';
import 'package:zymmanagement/user/features/home/presentation/cubit/user_dashboard_cubit.dart';
import 'package:zymmanagement/user/features/home/presentation/cubit/user_dashboard_state.dart';

/// Answers with [statuses] one after the other (the last one repeats). 0 = no network.
class FakeServer implements HttpClientAdapter {
  List<int> statuses;
  Object body;
  int hits = 0;
  FakeServer(this.statuses, [this.body = const {"success": true, "message": "ok"}]);

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    final status = statuses[hits < statuses.length ? hits : statuses.length - 1];
    hits++;
    if (status == 0) throw DioException(requestOptions: o, type: DioExceptionType.connectionError);
    if (status == -1) throw DioException(requestOptions: o, type: DioExceptionType.receiveTimeout);
    return ResponseBody.fromString(
      status == 200 ? jsonEncode(body) : '<html></html>',
      status,
      headers: {Headers.contentTypeHeader: [status == 200 ? Headers.jsonContentType : 'text/html']},
    );
  }

  @override
  void close({bool force = false}) {}
}

FakeServer serve(List<int> statuses, [Object? body]) {
  final s = body == null ? FakeServer(statuses) : FakeServer(statuses, body);
  DioClient.dio.httpClientAdapter = s;
  return s;
}

Map<String, dynamic> page(List<String> ids, {bool more = false}) => {
  "success": true,
  "pagination": {"totalMembers": ids.length, "totalPages": 1, "currentPage": 1, "limit": 10, "hasNextPage": more, "hasPrevPage": false},
  "data": [for (final id in ids) {"_id": id, "name": id, "mobNo": "9000000000"}],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({'auth_token': 't'});
    SharedPreferences.setMockInitialValues({});
    RetryInterceptor.startingWaits = const [Duration.zero, Duration.zero, Duration.zero];
    RetryInterceptor.offlineWaits = const [Duration.zero];
    ConnectionStatus.status.value = ServerStatus.ok;
  });

  group('repeating a request', () {
    test('a GET is repeated while the server starts, and then answers', () async {
      final s = serve([503, 502, 200]);
      final r = await DioClient.dio.get('/x');
      expect(r.data["message"], "ok");
      expect(s.hits, 3);
    });

    test('it gives up after 3 repeats', () async {
      final s = serve([503]);
      await expectLater(DioClient.dio.get('/x'), throwsA(isA<DioException>()));
      expect(s.hits, 4);
    });

    test('no network: one quick repeat', () async {
      final s = serve([0]);
      await expectLater(DioClient.dio.get('/x'), throwsA(isA<DioException>()));
      expect(s.hits, 2);
    });

    test('a 500 or a long wait is not repeated', () async {
      for (final status in [500, -1]) {
        final s = serve([status]);
        await expectLater(DioClient.dio.get('/x'), throwsA(isA<DioException>()));
        expect(s.hits, 1);
      }
    });

    test('POST, PUT and DELETE are never repeated', () async {
      for (final method in ['POST', 'PUT', 'DELETE']) {
        for (final status in [503, 0, -1]) {
          final s = serve([status, 200]);
          await expectLater(
            DioClient.dio.request('/x', options: Options(method: method)),
            throwsA(isA<DioException>()),
          );
          expect(s.hits, 1, reason: '$method $status');
        }
      }
    });

    test('login may be repeated', () async {
      final s = serve([503, 200]);
      await DioClient.dio.post('/users/login', options: Options(extra: {...RetryInterceptor.safeToRepeat}));
      expect(s.hits, 2);
    });
  });

  group('status bar', () {
    testWidgets('shows after 4 s of waiting and goes when the answer is here', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: ConnectionBar(child: Text('page'))));
      final request = Object();
      ConnectionStatus.started(request);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Connecting to the server...'), findsNothing);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Connecting to the server...'), findsOneWidget);
      expect(find.text('page'), findsOneWidget);
      ConnectionStatus.finished(request);
      await tester.pump();
      expect(find.text('Connecting to the server...'), findsNothing);
    });

    testWidgets('a failed load shows for 4 s', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: ConnectionBar(child: Text('page'))));
      final request = Object();
      ConnectionStatus.started(request);
      ConnectionStatus.finished(request, failed: true);
      await tester.pump();
      expect(find.text("Can't reach the server"), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      expect(find.text("Can't reach the server"), findsNothing);
    });
  });

  group('data stays on screen when a refresh fails', () {
    test('owner home, also with numbers saved on the phone', () async {
      SharedPreferences.setMockInitialValues({'dashboard_cache': jsonEncode({"success": true, "data": null})});
      serve([0]);
      final cubit = OwnerDashboardCubit();
      await cubit.initializeDashboard();
      expect(cubit.state, isA<OwnerDashboardLoaded>());
    });

    test('member home does not load forever', () async {
      SharedPreferences.setMockInitialValues({'dashboard_cache': jsonEncode({"success": true, "data": null})});
      serve([0]);
      final cubit = UserDashboardCubit();
      await cubit.fetchUserDashboard();
      await cubit.fetchUserDashboard(forceRefresh: true);
      expect(cubit.state, isA<UserDashboardLoaded>());
      cubit.reset();
      expect(cubit.userDashboardResponse, isNull);
    });

    test('all members', () async {
      final cubit = MemberCubit();
      serve([200], page(['a', 'b']));
      await cubit.getAllMembers();
      serve([0]);
      await cubit.refreshMembers();
      expect(cubit.allMembers.map((m) => m.id), ['a', 'b']);
      serve([200], page(['c']));
      await cubit.refreshMembers();
      expect(cubit.allMembers.map((m) => m.id), ['c']);
    });

    test('active members; logout forgets them', () async {
      final cubit = ActiveMemberCubit();
      serve([200], page(['a', 'b']));
      await cubit.getActiveMembers();
      serve([0]);
      await cubit.getActiveMembers(isRefresh: true);
      expect((cubit.state as ActiveMemberLoaded).members.length, 2);
      serve([200], page(['c']));
      await cubit.getActiveMembers(isRefresh: true);
      expect(cubit.members.map((m) => m.id), ['c']);
      cubit.reset();
      serve([0]);
      await cubit.getActiveMembers(isRefresh: true);
      expect(cubit.state, isA<ActiveMemberError>());
    });

    test('inactive members; logout forgets them', () async {
      final cubit = InActiveMemberCubit();
      serve([200], page(['a', 'b']));
      await cubit.getINActiveMembers();
      serve([0]);
      await cubit.getINActiveMembers(isRefresh: true);
      expect((cubit.state as InActiveMemberLoaded).members.length, 2);
      cubit.reset();
      await cubit.getINActiveMembers(isRefresh: true);
      expect(cubit.state, isA<InActiveMemberError>());
    });

    test('the next page is added, not replaced', () async {
      final cubit = ActiveMemberCubit();
      serve([200], page(['a'], more: true));
      await cubit.getActiveMembers();
      serve([200], page(['b']));
      await cubit.getActiveMembers();
      expect(cubit.members.map((m) => m.id), ['a', 'b']);
    });
  });
}

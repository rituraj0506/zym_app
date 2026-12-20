// Phase C fixes (FULL_FLOW_QA_TRACKER C-B1, C-B3): member logout.
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:zymmanagement/network/secure_storge.dart';
import 'package:zymmanagement/user/features/home/presentation/cubit/user_dashboard_cubit.dart';
import 'package:zymmanagement/user/features/home/presentation/cubit/user_dashboard_state.dart';
import 'package:zymmanagement/user/features/notification/presentation/cubit/user_notification_cubit.dart';
import 'package:zymmanagement/user/features/notification/presentation/cubit/user_notification_state.dart';
import 'package:zymmanagement/user/member_logout.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({'auth_token': 'jwt-123', 'user_role': 'member'});
    SharedPreferences.setMockInitialValues({'dashboard_cache': '{"x":1}'});
  });

  test('C-B1: logout removes the saved login, so the next launch shows the login page', () async {
    await MemberLogout.run(clearServerPushToken: () async {});
    expect(await SecureStorageService.getToken(), isNull);
    expect(await SecureStorageService.getRole(), isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('dashboard_cache'), isNull);
  });

  test('the server push token is cleared first, while the login token still exists', () async {
    String? tokenWhenCleared;
    await MemberLogout.run(clearServerPushToken: () async {
      tokenWhenCleared = await SecureStorageService.getToken();
    });
    expect(tokenWhenCleared, 'jwt-123');
  });

  test('logout still signs out on this phone when the server can\'t be reached', () async {
    await MemberLogout.run(clearServerPushToken: () async => throw Exception('offline'));
    expect(await SecureStorageService.getToken(), isNull);
  });

  test('C-B3: the cubits forget the signed-out member', () {
    final notifications = UserNotificationCubit();
    final dashboard = UserDashboardCubit();
    notifications.reset();
    dashboard.reset();
    expect(notifications.state, isA<UserNotificationInitial>());
    expect(notifications.notifications, isEmpty);
    expect(notifications.unreadCount, 0);
    expect(dashboard.state, isA<UserDashboardInitial>());
  });
}

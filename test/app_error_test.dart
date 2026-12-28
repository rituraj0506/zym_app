// Market release step 1.2: no technical text ever reaches a screen.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/api_serves/active_member_api_service.dart';
import 'package:zymmanagement/api_serves/attendance_by_date_api_service.dart';
import 'package:zymmanagement/api_serves/change_password_api_service.dart';
import 'package:zymmanagement/api_serves/dashboard_api_service.dart';
import 'package:zymmanagement/api_serves/delete_member_api_services.dart';
import 'package:zymmanagement/api_serves/expiredplan_api_service.dart';
import 'package:zymmanagement/api_serves/fee_details_api_service.dart';
import 'package:zymmanagement/api_serves/manual_attendance_api_service.dart';
import 'package:zymmanagement/api_serves/member_api_services.dart';
import 'package:zymmanagement/api_serves/member_import_api_service.dart';
import 'package:zymmanagement/api_serves/plan_api_services.dart';
import 'package:zymmanagement/api_serves/renew_member_api_services.dart';
import 'package:zymmanagement/api_serves/search_member_api_service.dart';
import 'package:zymmanagement/api_serves/self_attendance_api_service.dart';
import 'package:zymmanagement/api_serves/send_notification_api_service.dart';
import 'package:zymmanagement/api_serves/today_attendance_api_services.dart';
import 'package:zymmanagement/api_serves/transaction_details_api_service.dart';
import 'package:zymmanagement/network/app_error.dart';
import 'package:zymmanagement/network/dio_client.dart';
import 'package:zymmanagement/network/retry.dart';
import 'package:zymmanagement/user/api_service/my_gyms_api_service.dart';
import 'package:zymmanagement/user/api_service/user_dashboard_api_services.dart';
import 'package:zymmanagement/user/api_service/user_notification_api_service.dart';
import 'package:zymmanagement/user/api_service/user_profile_api_services.dart';

class FakeServer implements HttpClientAdapter {
  final ResponseBody Function(RequestOptions) answer;
  FakeServer(this.answer);
  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async => answer(o);
  @override
  void close({bool force = false}) {}
}

ResponseBody json(Object body, int status) => ResponseBody.fromString(jsonEncode(body), status,
    headers: {Headers.contentTypeHeader: [Headers.jsonContentType]});
ResponseBody html(int status) => ResponseBody.fromString('<html>Bad Gateway</html>', status,
    headers: {Headers.contentTypeHeader: ['text/html']});
Never fail(RequestOptions o, DioExceptionType type) =>
    throw DioException(requestOptions: o, type: type, message: 'The request took longer than 0:00:10.000000');

final calls = <String, Future<Object?> Function()>{
  'active members': () => ActiveMemberApiService.getAllActiveMembers(page: 1, limit: 10),
  'inactive members': () => ActiveMemberApiService.getAllINActiveMembers(page: 1, limit: 10),
  'members': () => MemberApiServices.getAllMembers(page: 1, limit: 10),
  'add member': () => MemberApiServices.addMember(formData: FormData()),
  'update member': () => MemberApiServices.updateMember(memberId: 'm', formData: FormData()),
  'search': () => SearchMemberApiService.searchMembers('a'),
  'import template': MemberImportApiService.template,
  'import check': () => MemberImportApiService.check(Uint8List(3), 'm.csv'),
  'import': () => MemberImportApiService.run(Uint8List(3), 'm.csv'),
  'new password': () => MemberApiServices.newPassword('m'),
  'first password': () => ChangePasswordApiService.firstPassword(token: 't', temporaryPassword: 'a', newPassword: 'b'),
  'delete member': () => DeleteMemberApiServices.deleteMember(memberId: 'm'),
  'renew': () => RenewMemberApiServices.renewMember(memberId: 'm', planId: 'p', paymentMode: 'cash'),
  'rejoin': () => RenewMemberApiServices.rejoinMember(memberId: 'm', planId: 'p', paymentMode: 'cash'),
  'expiring soon': () => ExpiredPlanApiService.planExpiringSoon(page: 1, limit: 10),
  'expired': () => ExpiredPlanApiService.planExpired(page: 1, limit: 10),
  'plans': PlanApiServices.gymProfileData,
  'disable plan': () => PlanApiServices.disablePlan(id: 'p'),
  'enable plan': () => PlanApiServices.enablePlan(id: 'p'),
  'owner dashboard': DashboardApiService.getDashBoardDetails,
  'gym profile': DashboardApiService.gymProfileData,
  'payments': () => TransactionDetailsApiService.transactionData(page: 1),
  'today collection': TransactionDetailsApiService.todayCollection,
  'monthly collection': TransactionDetailsApiService.monthlyCollection,
  'today attendance': TodayAttendanceApiServices.todayAttendance,
  'present': TodayAttendanceApiServices.todayPresentMember,
  'checked out': TodayAttendanceApiServices.todayCheckOutMember,
  'attendance by date': () => AttendanceByDateApiService.attendanceByDate(selectedDate: DateTime(2026, 12, 27)),
  'manual attendance': () => ManualAttendanceApiService.markManual(memberId: 'm'),
  'qr settings': SelfAttendanceApiService.getSettings,
  'change password': () => ChangePasswordApiService.changePassword(currentPassword: 'a', newPassword: 'b'),
  'send notification': () => SendNotificationApiService.sendNotification(title: 't', message: 'm', targetType: 'all', requestId: 'r'),
  'notification history': () => SendNotificationApiService.getHistory(),
  'payment history': () => FeeDetailsApiService.memberPaymentHistory('m'),
  'receipt': () => FeeDetailsApiService.memberPaymentReceipt('p'),
  'receipt pdf': () => FeeDetailsApiService.memberPaymentReceiptPdf('p'),
  'member home': UserDashboardApiServices.userProfileData,
  'member profile': UserProfileApiServices.userProfileData,
  'my gyms': MyGymsApiService.list,
  'choose gym': () => MyGymsApiService.choose('m'),
  'member notifications': () => UserNotificationApiService.getMyNotifications(),
};

const fileErrors = {
  'receipt pdf': 'Could not get the receipt. Please try again.',
  'import template': 'Could not get the template. Please try again.',
};

/// What the user sees when [call] fails.
Future<String> shown(Future<Object?> Function() call) async {
  try {
    await call();
  } catch (e) {
    return e is Map ? e["message"].toString() : errorText(e);
  }
  return '(no error)';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    RetryInterceptor.startingWaits = const [Duration.zero];
    RetryInterceptor.offlineWaits = const [Duration.zero];
  });

  group('errorText', () {
    final cases = <(Object?, String)>[
      (Exception('Exception: Exception: Plan not found'), 'Plan not found'),
      ('Current password is incorrect', 'Current password is incorrect'),
      (const AppError('Hello'), 'Hello'),
      (const SocketException('Failed host lookup: zym-app-backend'), AppError.noInternet),
      (TimeoutException('x'), AppError.slowServer),
      (const FormatException('Unexpected character <html>'), AppError.general),
      (TypeError(), AppError.general),
      (Exception('null'), AppError.general),
      (null, AppError.general),
    ];
    for (final (error, text) in cases) {
      test('${error.runtimeType} "$error" → $text', () => expect(errorText(error), text));
    }
  });

  group('every API call', () {
    final failures = <String, (ResponseBody Function(RequestOptions), String)>{
      'no internet': ((o) => fail(o, DioExceptionType.connectionError), AppError.noInternet),
      'timeout': ((o) => fail(o, DioExceptionType.receiveTimeout), AppError.slowServer),
      '500 with a technical text': ((_) => json({"success": false, "message": "E11000 dup key"}, 500), AppError.general),
      '503 page while waking up': ((_) => html(503), AppError.serverStarting),
      '404 page': ((_) => html(404), AppError.general),
    };
    failures.forEach((name, f) {
      calls.forEach((call, run) {
        test('$name: $call', () async {
          var method = '';
          DioClient.dio.httpClientAdapter = FakeServer((o) {
            method = o.method;
            return f.$1(o);
          });
          // Files: a 4xx answer has its own text
          final file404 = name == '404 page' ? fileErrors[call] : null;
          final text = await shown(run);
          // An add or a renewal may still have gone through.
          final unsure = name == 'timeout' && method != 'GET' && !const {'send notification', 'import check', 'choose gym'}.contains(call);
          expect(
            text,
            file404 ?? (unsure ? AppError.notSure : f.$2),
          );
        });
      });
    });

    calls.forEach((call, run) {
      if (fileErrors.containsKey(call)) return;
      test('a 400 keeps the server\'s message: $call', () async {
        DioClient.dio.httpClientAdapter =
            FakeServer((_) => json({"success": false, "message": "Member not found"}, 400));
        expect(await shown(run), 'Member not found');
      });
    });
  });

  test('no screen or cubit shows a raw error text', () {
    final bad = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path.endsWith('app_error.dart')) continue;
      if (RegExp(r'(?<![\w.])e(rror)?\.toString\(\)').hasMatch(f.readAsStringSync())) bad.add(f.path);
    }
    expect(bad, isEmpty);
  });
}

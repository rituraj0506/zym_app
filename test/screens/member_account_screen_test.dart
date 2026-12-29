// Screenshots of the member's Profile, Payments, notifications and Choose gym with
// sample data (see screenshot_helper.dart), and the data for
// member_account_look_test.dart.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:zymmanagement/user/dashboard_container.dart';
import 'package:zymmanagement/user/features/gyms/choose_gym_page.dart';
import 'package:zymmanagement/user/features/home/presentation/pages/user_home_page.dart';
import 'package:zymmanagement/user/features/notification/presentation/pages/user_notifications_page.dart';
import 'package:zymmanagement/user/features/payments/my_payments_page.dart';

import '../two_gyms_test.dart' show Server, gym, gyms;
import 'member_home_screen_test.dart';
import 'screenshot_helper.dart';

/// The answer of /members/my-profile.
Map<String, dynamic> profileData({
  String name = 'Priya Sharma',
  String gymName = 'Iron Fit Gym',
  String plan = '3 Months',
  String status = 'active',
  String? expiry = '2030-02-13T18:29:59.999Z',
  int gyms = 2,
  bool oldServer = false,
}) =>
    {
      '_id': 'm', 'gyms': gyms, 'memberStatus': status, 'joiningDate': '2026-03-10T04:00:00.000Z',
      'expiryDate': expiry, 'lastAttendanceDate': '2026-12-29T01:12:00.000Z',
      if (oldServer) 'aadhaarNo': '123412341234',
      'user': {'_id': 'u', 'name': name, 'mobNo': 9800000001, 'email': 'priya@example.com'},
      'plan': {'_id': 'p', 'planName': plan, 'price': 2500, 'durationInMonths': 3},
      'gym': {
        '_id': 'g', 'gymName': gymName, 'address': '12, MG Road',
        if (!oldServer) ...{
          'city': 'Pune', 'state': 'Maharashtra', 'pincode': 411001,
          'openingTime': '05:30 AM', 'closingTime': '10:00 PM',
        },
      },
    };

Map<String, dynamic> payment(String id,
        {num amount = 2500, String mode = 'upi', String type = 'renewal', String plan = '3 Months'}) =>
    {
      '_id': id, 'receiptNumber': 'REC-$id', 'amount': amount, 'paymentMode': mode, 'paymentType': type,
      'startDate': '2026-11-13T18:30:00.000Z', 'endDate': '2027-02-13T18:29:59.999Z',
      'paidDate': '2026-11-14T05:00:00.000Z',
      'plan': {'_id': 'p', 'planName': plan, 'durationInMonths': 3},
    };

Map<String, dynamic> notice(String id, String title, String text, {bool read = false}) => {
      '_id': id, 'title': title, 'message': text, 'isRead': read, 'gymName': 'Iron Fit Gym',
      'createdAt': '2026-11-27T20:30:00.000Z',
    };

final notices = [
  notice('n1', 'Gym closed on Monday', 'We are closed for Holi. See you on Tuesday at 5:30 AM.'),
  notice('n2', 'Your plan ends soon', 'Your plan ends in 5 days. Renew it at the desk.', read: true),
];

/// The server these pages talk to, on top of [memberServer].
Server accountServer({
  Map<String, dynamic>? profile,
  Map<String, dynamic>? home,
  List<Object>? payments,
  List<Object>? messages,
}) {
  final s = memberServer(home ?? homeData());
  s.answers.addAll({
    '/members/my-profile': () => (200, {'success': true, 'data': profile ?? profileData()}),
    '/payment/my': () => (200, {
          'success': true,
          'data': payments ?? [payment('1'), payment('2', amount: 1499.5, mode: 'cash', type: 'new_membership')],
        }),
    '/notification/my-notifications': () => (200, {'success': true, 'data': messages ?? notices}),
    '/notification/n1/read': () => (200, {'success': true}),
    '/notification/mark-all-read': () => (200, {'success': true}),
    '/members/my-gyms': () => gyms([
          gym('a', 'Iron Fit Gym', current: true), gym('b', 'Power House'),
          gym('c', 'Closed Gym', running: false, status: 'paused'),
        ]),
  });
  return s;
}

void main() {
  setUpAll(loadRealFonts);
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  Future<GlobalKey> open(WidgetTester t, Widget page, {double height = 844}) async {
    usePhoneSize(t, size: Size(390, height));
    accountServer();
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: key, child: memberApp(page)));
    await t.pumpAndSettle();
    return key;
  }

  final skip = screenshotDir == null;

  testWidgets('profile', (t) async {
    final key = await open(t, const DashboardContainer(home: UserHomePage(now: sampleNow)), height: 1200);
    await t.tap(find.byIcon(Icons.person_outline_rounded).last);
    await t.pumpAndSettle();
    await savePng(t, key, 'profile');
  }, skip: skip);

  testWidgets('notifications', (t) async {
    await savePng(t, await open(t, const UserNotificationsPage()), 'notifications');
  }, skip: skip);

  testWidgets('choose gym', (t) async {
    await savePng(t, await open(t, const ChooseGymPage()), 'choose_gym');
  }, skip: skip);

  testWidgets('payments', (t) async {
    await savePng(t, await open(t, const MyPaymentsPage()), 'payments');
  }, skip: skip);
}

// Payments (labels, grouping, details, refresh, logout clears the cache) and
// Edit gym (fills itself, saves only real changes, pincode, only its own save
// closes the page, failed save keeps the form, discard prompt).
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/fee/cubit/transaction_details_cubit.dart';
import 'package:zymmanagement/owner/features/fee/presentation/pages/transaction_details_page.dart';
import 'package:zymmanagement/owner/features/profile/presentation/cubit/gym_profile_cubit.dart';
import 'package:zymmanagement/owner/features/profile/presentation/cubit/gym_profile_state.dart';
import 'package:zymmanagement/owner/features/profile/presentation/pages/update_gym_profile_page.dart';
import 'package:zymmanagement/owner/features/profile/presentation/widgets/gym_form.dart';
import 'package:zymmanagement/owner/models/monthly_colllection_response.dart';
import 'package:zymmanagement/owner/models/today_collection_response.dart';
import 'package:zymmanagement/owner/models/transaction_history_response.dart';

import 'screens/gym_pages_screen_test.dart' show fullGym;
import 'screens/payments_screen_test.dart';
import 'screens/screenshot_helper.dart' show loadRealFonts;

/// Records the save; success or failure as asked.
class SavingGymCubit extends GymProfileCubit {
  GymProfileState? loadAs;
  bool failSave;
  Map<String, String>? saved;
  int loads = 0;
  SavingGymCubit({this.loadAs, this.failSave = false});

  @override
  Future<void> getGymProfile() async {
    loads++;
    if (loadAs != null) emit(loadAs!);
  }

  @override
  Future<void> updateGymProfile({
    required String gymName,
    required String address,
    required String city,
    required String stateName,
    required String pincode,
    required String description,
    required String openingTime,
    required String closingTime,
    required dynamic image,
  }) async {
    saved = {'gymName': gymName, 'pincode': pincode, 'openingTime': openingTime, 'description': description};
    emit(GymProfileUpdateLoading());
    await Future<void>.delayed(Duration.zero);
    if (failSave) {
      emit(GymProfileError('Server is busy'));
    } else {
      emit(GymProfileDataSuccess(fullGym()));
    }
  }
}

Future<void> pumpEdit(WidgetTester t, GymProfileCubit cubit) async {
  t.view.physicalSize = const Size(390, 1900) * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  // Above MaterialApp, as in the app, so pushed pages see the cubit.
  await t.pumpWidget(BlocProvider<GymProfileCubit>.value(
    value: cubit,
    child: MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const UpdateGymProfilePage()),
              ),
              child: const Text('open edit'),
            ),
          ),
        ),
      ),
    ),
  ));
  await t.tap(find.text('open edit'));
  await t.pumpAndSettle();
}

Finder fieldWithText(String text) => find.widgetWithText(TextFormField, text);

void main() {
  setUpAll(loadRealFonts);

  group('payment labels', () {
    test('rupees, types, modes, days', () {
      expect(formatRupees(128400), '\u20B91,28,400');
      expect(formatRupees(499.5), '\u20B9499.50');
      expect(formatRupees(null), '\u20B90');
      expect(paymentTypeLabel('new_membership'), 'New member');
      expect(paymentTypeLabel('renewal'), 'Renewal');
      expect(paymentTypeLabel('rejoin'), 'Rejoin');
      expect(paymentModeLabel('upi'), 'UPI');
      expect(paymentModeLabel(null), 'Cash');
      final now = DateTime(2026, 12, 20, 10);
      expect(dayHeading(DateTime(2026, 12, 20, 6), now), 'Today');
      expect(dayHeading(DateTime(2026, 12, 19, 23), now), 'Yesterday');
      expect(dayHeading(DateTime(2026, 12, 17), now), 'Thu, 17 Dec');
      expect(dayHeading(DateTime(2025, 12, 17), now), 'Wed, 17 Dec 2025');
    });

    test('a decimal amount no longer breaks the list', () {
      final h = TransactionHistory.fromJson({
        'data': [
          {'_id': 'x', 'amount': 499.5, 'paymentType': 'renewal'},
        ],
      });
      expect(h.data!.single.amount, 499.5);
      expect(TodayCollectionResponse.fromJson({'totalCollection': 1250.75}).totalCollection, 1250.75);
      expect(MonthlyCollection.fromJson({'totalCollection': 10}).totalCollection, 10);
    });

    test('logout clears the cached payments (a next owner never sees them)', () {
      final c = TransactionDetailsCubit();
      c.transactions.addAll(TransactionHistory.fromJson({'data': samplePayments}).data!);
      c.todayCollection = TodayCollectionResponse.fromJson({'totalCollection': 5500});
      c.monthlyCollection = MonthlyCollection.fromJson({'totalCollection': 9000});
      c.currentPage = 3;
      c.clearTransaction();
      expect(c.transactions, isEmpty);
      expect(c.todayCollection, isNull);
      expect(c.monthlyCollection, isNull);
      expect(c.currentPage, 1);
    });
  });

  group('payments page', () {
    Future<FakeTransactionCubit> pumpPay(WidgetTester t, FakeTransactionCubit cubit) async {
      t.view.physicalSize = const Size(390, 1800) * 3;
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(paymentsApp(cubit));
      await t.pump();
      await t.pump();
      return cubit;
    }

    testWidgets('summary, days, readable rows; fetches the latest on open', (t) async {
      final cubit = await pumpPay(t, FakeTransactionCubit(samplePayments));
      expect(cubit.loads, 2); // what is cached, then the latest
      expect(find.text('\u20B95,500'), findsOneWidget);
      expect(find.text('\u20B91,28,400'), findsOneWidget);
      expect(find.text('5 payments in all'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Yesterday'), findsOneWidget);
      expect(find.text('\u20B9499.50'), findsOneWidget);
      expect(find.textContaining('new_membership'), findsNothing);
      expect(find.textContaining('New member'), findsNWidgets(2));
      expect(find.text('Cash'), findsNWidgets(2));
      expect(find.textContaining('9:40 AM'), findsOneWidget); // local time, not UTC
    });

    testWidgets('tapping a payment shows its details and the receipt button', (t) async {
      await pumpPay(t, FakeTransactionCubit(samplePayments));
      await t.tap(find.text('Priya Sharma'));
      await t.pumpAndSettle();
      expect(find.text('FIT-17891'), findsOneWidget);
      expect(find.text('Paid by'), findsOneWidget);
      expect(find.text('Share receipt'), findsOneWidget);
    });

    testWidgets('empty and error', (t) async {
      await pumpPay(t, FakeTransactionCubit(const [], today: 0, month: 0));
      expect(find.text('No payments yet'), findsOneWidget);
    });

    testWidgets('error with Retry', (t) async {
      final cubit = await pumpPay(t, FakeTransactionCubit(const [], error: 'No internet connection'));
      expect(find.text('Could not load payments'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(cubit.loads, greaterThanOrEqualTo(1));
    });
  });

  group('time helpers', () {
    test('parse and format gym times', () {
      expect(parseGymTime('05:30 AM'), const TimeOfDay(hour: 5, minute: 30));
      expect(parseGymTime('5:30 pm'), const TimeOfDay(hour: 17, minute: 30));
      expect(parseGymTime('12:00 AM'), const TimeOfDay(hour: 0, minute: 0));
      expect(parseGymTime('12:15 PM'), const TimeOfDay(hour: 12, minute: 15));
      expect(parseGymTime('25:00'), isNull);
      expect(formatGymTime(const TimeOfDay(hour: 22, minute: 0)), '10:00 PM');
      expect(formatGymTime(const TimeOfDay(hour: 0, minute: 5)), '12:05 AM');
    });
  });

  group('edit gym', () {
    testWidgets('filled from the loaded gym; Save waits for a real change', (t) async {
      final cubit = SavingGymCubit()..emit(GymProfileDataSuccess(fullGym()));
      await pumpEdit(t, cubit);
      expect(fieldWithText('Iron Fit Gym'), findsOneWidget);
      expect(find.text('05:30 AM'), findsOneWidget);
      expect(find.text('No changes to save'), findsOneWidget);
      await t.enterText(fieldWithText('Iron Fit Gym'), 'Iron Fit Gym Kothrud');
      await t.pump();
      expect(find.text('Save changes'), findsOneWidget);
    });

    testWidgets('saves, then closes with a message', (t) async {
      final cubit = SavingGymCubit()..emit(GymProfileDataSuccess(fullGym()));
      await pumpEdit(t, cubit);
      await t.enterText(fieldWithText('Iron Fit Gym'), 'Iron Fit Gym Kothrud');
      await t.pump();
      await t.tap(find.text('Save changes'));
      await t.pumpAndSettle();
      expect(cubit.saved!['gymName'], 'Iron Fit Gym Kothrud');
      expect(cubit.saved!['openingTime'], '05:30 AM');
      expect(find.text('Gym details saved'), findsOneWidget);
      expect(find.text('open edit'), findsOneWidget); // back on the previous page
    });

    testWidgets('a wrong pincode is stopped before saving', (t) async {
      final cubit = SavingGymCubit()..emit(GymProfileDataSuccess(fullGym()));
      await pumpEdit(t, cubit);
      await t.enterText(fieldWithText('411001'), '4110');
      await t.pump();
      await t.tap(find.text('Save changes'));
      await t.pump();
      expect(find.text('Enter the 6-digit pincode'), findsOneWidget);
      expect(cubit.saved, isNull);
    });

    testWidgets('a background reload does not close the page', (t) async {
      final cubit = SavingGymCubit()..emit(GymProfileDataSuccess(fullGym()));
      await pumpEdit(t, cubit);
      cubit.emit(GymProfileFetchingLoading());
      cubit.emit(GymProfileDataSuccess(fullGym()));
      await t.pumpAndSettle();
      expect(find.text('Edit gym'), findsOneWidget);
      expect(find.text('Gym details saved'), findsNothing);
    });

    testWidgets('a failed save keeps the form and says why', (t) async {
      final cubit = SavingGymCubit(failSave: true)..emit(GymProfileDataSuccess(fullGym()));
      await pumpEdit(t, cubit);
      await t.enterText(fieldWithText('Iron Fit Gym'), 'New Name');
      await t.pump();
      await t.tap(find.text('Save changes'));
      await t.pumpAndSettle();
      expect(find.text('Server is busy'), findsOneWidget);
      expect(fieldWithText('New Name'), findsOneWidget);
      expect(find.text('Save changes'), findsOneWidget);
    });

    testWidgets('opened before the gym loaded: loads and fills', (t) async {
      final cubit = SavingGymCubit(loadAs: GymProfileDataSuccess(fullGym()));
      await pumpEdit(t, cubit);
      expect(cubit.loads, 1);
      expect(fieldWithText('Iron Fit Gym'), findsOneWidget);
    });

    testWidgets('leaving with unsaved changes asks first', (t) async {
      final cubit = SavingGymCubit()..emit(GymProfileDataSuccess(fullGym()));
      await pumpEdit(t, cubit);
      await t.enterText(fieldWithText('Iron Fit Gym'), 'Changed');
      await t.pump();
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
      await t.tap(find.text('Keep editing'));
      await t.pumpAndSettle();
      expect(find.text('Edit gym'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      await t.tap(find.text('Discard'));
      await t.pumpAndSettle();
      expect(find.text('open edit'), findsOneWidget);
    });
  });
}

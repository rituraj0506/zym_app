// Screenshots of the owner's Payments page with sample data (see screenshot_helper.dart).
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/fee/cubit/transaction_details_cubit.dart';
import 'package:zymmanagement/owner/features/fee/cubit/transaction_details_state.dart';
import 'package:zymmanagement/owner/features/fee/presentation/pages/transaction_details_page.dart';
import 'package:zymmanagement/owner/models/monthly_colllection_response.dart';
import 'package:zymmanagement/owner/models/today_collection_response.dart';
import 'package:zymmanagement/owner/models/transaction_history_response.dart';
import 'package:zymmanagement/theme/app_theme.dart';

import 'screenshot_helper.dart';

String at(int daysAgo, int h, int m) {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day - daysAgo, h, m).toUtc().toIso8601String();
}

Map<String, dynamic> pay(String id, String name, num amount, String type, String mode, String plan, String paid) => {
      '_id': id,
      'member': {'_id': 'm$id', 'name': name, 'mobNo': '98$id$id$id'},
      'plan': {'_id': 'p$id', 'planName': plan},
      'receiptNumber': 'FIT-1789$id',
      'amount': amount,
      'paymentMode': mode,
      'paymentType': type,
      'startDate': paid,
      'endDate': paid,
      'paidDate': paid,
    };

final samplePayments = [
  pay('1', 'Priya Sharma', 1500, 'renewal', 'upi', '1 Month', at(0, 9, 40)),
  pay('2', 'Arjun Mehta', 4000, 'new_membership', 'cash', 'Quarterly', at(0, 7, 5)),
  pay('3', 'Sneha Patil', 499.5, 'rejoin', 'bank', '1 Month', at(1, 18, 20)),
  pay('4', 'Vikram Singh', 1500, 'renewal', 'cash', '1 Month', at(1, 6, 50)),
  pay('5', 'Neha Gupta', 12000, 'new_membership', 'upi', 'Annual', at(3, 8, 15)),
];

class FakeTransactionCubit extends TransactionDetailsCubit {
  final List<Map<String, dynamic>> payments;
  final num today;
  final num month;
  final String? error;
  int loads = 0;
  FakeTransactionCubit(this.payments, {this.today = 5500, this.month = 128400, this.error});

  void _emitLoaded() {
    final h = TransactionHistory.fromJson({
      'success': true,
      'pagination': {'totalPayments': payments.length, 'currentPage': 1, 'totalPages': 1},
      'data': payments,
    });
    transactions
      ..clear()
      ..addAll(h.data ?? []);
    hasMore = false;
    todayCollection = TodayCollectionResponse.fromJson({'success': true, 'totalCollection': today});
    monthlyCollection = MonthlyCollection.fromJson({'success': true, 'totalCollection': month});
    emit(TransactionLoaded(
      transactionHistory: h,
      todayCollection: todayCollection!,
      monthlyCollection: monthlyCollection!,
    ));
  }

  @override
  Future<void> fetchTransactionDetails({bool forceRefresh = false}) async {
    loads++;
    if (error != null) {
      emit(TransactionError(error!));
      return;
    }
    _emitLoaded();
  }

  @override
  Future<void> refreshQuietly() async {
    loads++;
    if (error == null) _emitLoaded();
  }
}

Widget paymentsApp(TransactionDetailsCubit cubit) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: BlocProvider<TransactionDetailsCubit>.value(
        value: cubit,
        child: const TransactionDetailsPage(),
      ),
    );

void main() {
  setUpAll(loadRealFonts);

  for (final (name, make) in <(String, TransactionDetailsCubit Function())>[
    ('payments', () => FakeTransactionCubit(samplePayments)),
    ('payments_empty', () => FakeTransactionCubit(const [], today: 0, month: 0)),
  ]) {
    testWidgets('screenshot: $name', (t) async {
      usePhoneSize(t);
      final key = GlobalKey();
      await t.pumpWidget(RepaintBoundary(key: key, child: paymentsApp(make())));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      await savePng(t, key, name);
    }, skip: screenshotDir == null);
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../../api_serves/fee_details_api_service.dart';
import '../../../../../widgets/ui.dart';
import '../../../../models/transaction_history_response.dart';
import '../../cubit/transaction_details_cubit.dart';
import '../../cubit/transaction_details_state.dart';
import '../widgets/receipt_share_sheet.dart';

final _rupees = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '\u20B9',
  decimalDigits: 0,
);
final _rupeesExact = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '\u20B9',
  decimalDigits: 2,
);

/// "₹1,28,400"; paise only when there are any ("₹499.50").
String formatRupees(num? amount) {
  final a = amount ?? 0;
  return a == a.roundToDouble() ? _rupees.format(a) : _rupeesExact.format(a);
}

/// "New member" / "Renewal" / "Rejoin" for the API's payment types.
String paymentTypeLabel(String? type) => switch (type) {
  'new_membership' => 'New member',
  'renewal' => 'Renewal',
  'rejoin' => 'Rejoin',
  _ => 'Payment',
};

/// "Cash" / "UPI" / "Bank".
String paymentModeLabel(String? mode) => switch ((mode ?? '').toLowerCase()) {
  'upi' => 'UPI',
  'bank' => 'Bank',
  'cash' => 'Cash',
  _ => (mode ?? '').isEmpty ? 'Cash' : mode!,
};

/// "Today", "Yesterday", "Thu, 18 Dec 2026".
String dayHeading(DateTime day, DateTime now) {
  final d = DateTime(day.year, day.month, day.day);
  final today = DateTime(now.year, now.month, now.day);
  final diff = today.difference(d).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return DateFormat(
    d.year == now.year ? 'EEE, d MMM' : 'EEE, d MMM yyyy',
  ).format(d);
}

/// Owner's Payments: money collected today and this month, and every payment
/// grouped by day, with a receipt for each.
class TransactionDetailsPage extends StatefulWidget {
  const TransactionDetailsPage({super.key});

  @override
  State<TransactionDetailsPage> createState() => _TransactionDetailsPageState();
}

class _TransactionDetailsPageState extends State<TransactionDetailsPage> {
  final ScrollController _scrollController = ScrollController();
  String? _downloadingId;

  @override
  void initState() {
    super.initState();
    final cubit = context.read<TransactionDetailsCubit>();
    // Show what is already loaded at once, then fetch the latest.
    cubit.fetchTransactionDetails().then((_) {
      if (mounted) cubit.refreshQuietly();
    });
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
          _scrollController.position.maxScrollExtent - 200) {
        cubit.loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _shareReceipt(TransactionData p) async {
    final id = p.id ?? '';
    if (id.isEmpty || _downloadingId != null) return;
    setState(() => _downloadingId = id);
    showAppMessage(context, 'Preparing the receipt...', working: true);
    try {
      final bytes = await FeeDetailsApiService.memberPaymentReceiptPdf(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      await showReceiptFromBytes(context, bytes);
    } catch (e) {
      if (!mounted) return;
      showAppMessage(context, 'Could not get the receipt. Please try again.', failed: true);
    } finally {
      if (mounted) setState(() => _downloadingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: Navigator.of(context).canPop() ? 0 : AppGap.page,
        title: const Text('Payments'),
      ),
      body: BlocBuilder<TransactionDetailsCubit, TransactionState>(
        builder: (context, state) {
          final cubit = context.read<TransactionDetailsCubit>();
          Widget body;
          if (state is TransactionLoaded) {
            body = _loaded(state, cubit.transactions, cubit.hasMore);
          } else if (state is TransactionError) {
            body = ErrorView(_clean(state.message),
                title: 'Could not load payments', onRetry: cubit.refresh);
          } else {
            body = const LoadingList(first: 110, top: AppGap.xs);
          }
          return RefreshIndicator(
            onRefresh: cubit.refreshQuietly,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: body,
              ),
            ),
          );
        },
      ),
    );
  }

  String _clean(String m) =>
      m.startsWith('Exception:') ? m.substring(10).trim() : m;

  // ---------------------------------------------------------------- loaded

  Widget _loaded(
    TransactionLoaded state,
    List<TransactionData> payments,
    bool hasMore,
  ) {
    final total = state.transactionHistory.pagination?.totalPayments;

    // Newest first, grouped by the day they were paid.
    final sorted = [...payments]
      ..sort(
        (a, b) =>
            (b.paidDate ?? DateTime(0)).compareTo(a.paidDate ?? DateTime(0)),
      );
    final now = DateTime.now();
    final rows = <Widget>[];
    String? lastHeading;
    for (final p in sorted) {
      final paid = p.paidDate?.toLocal();
      final heading = paid == null ? 'Date not known' : dayHeading(paid, now);
      if (heading != lastHeading) {
        rows.add(_dayLabel(heading));
        lastHeading = heading;
      }
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _paymentRow(p),
        ),
      );
    }

    return ListView(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(AppGap.page, AppGap.xs, AppGap.page, AppGap.xl),
      children: [
        _summary(
          today: state.todayCollection.totalCollection,
          month: state.monthlyCollection.totalCollection,
          count: total,
        ),
        if (sorted.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: AppGap.xl),
            child: EmptyView(
              icon: Icons.receipt_long_outlined,
              title: 'No payments yet',
              text: 'Fees you collect when adding or renewing members show here.',
            ),
          )
        else ...[
          ...rows,
          if (hasMore)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(
                child: SizedBox(
                  height: 24,
                  width: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.4),
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _summary({
    required num? today,
    required num? month,
    required int? count,
  }) {
    final white = AppText.detail.copyWith(color: Colors.white);
    Widget figure(String label, String value) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: white),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value,
                    maxLines: 1, style: AppText.number.copyWith(color: Colors.white)),
              ),
            ],
          ),
        );

    return MainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              figure('Collected today', formatRupees(today)),
              const SizedBox(width: AppGap.page),
              figure('This month', formatRupees(month)),
            ],
          ),
          if (count != null) ...[
            const SizedBox(height: AppGap.s),
            Text('$count ${count == 1 ? 'payment' : 'payments'} in all', style: white),
          ],
        ],
      ),
    );
  }

  Widget _dayLabel(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppGap.xs, AppGap.page, AppGap.xs, AppGap.s),
      child: Semantics(header: true, child: Text(text, style: AppText.detail)),
    );
  }

  Widget _paymentRow(TransactionData p) {
    final name = (p.member?.name ?? '').trim();
    final plan = (p.plan?.planName ?? '').trim();

    return AppCard(
      padding: EdgeInsets.zero,
      onTap: () => _showDetails(p),
      child: AppListRow(
        leading: InitialsAvatar(name.isEmpty ? 'Member' : name),
        title: name.isEmpty ? 'Member' : name,
        // The time first: on a narrow phone only the end can be cut.
        detail: [
          if (p.paidDate != null) DateFormat('h:mm a').format(p.paidDate!.toLocal()),
          paymentTypeLabel(p.paymentType),
          if (plan.isNotEmpty) plan,
        ].join(' \u00B7 '),
        trailing: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(formatRupees(p.amount), style: AppText.bodyBold),
            const SizedBox(height: AppGap.xs),
            StatusLabel(paymentModeLabel(p.paymentMode), Status.neutral),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- details

  void _showDetails(TransactionData p) {
    final date = DateFormat('d MMM yyyy');
    final rows = <(String, String)>[
      ('Receipt no.', p.receiptNumber ?? ''),
      (
        'Paid on',
        p.paidDate == null
            ? ''
            : DateFormat('d MMM yyyy, h:mm a').format(p.paidDate!.toLocal()),
      ),
      ('Type', paymentTypeLabel(p.paymentType)),
      ('Plan', p.plan?.planName ?? ''),
      if (p.startDate != null && p.endDate != null)
        (
          'Covers',
          '${date.format(p.startDate!.toLocal())} \u2013 ${date.format(p.endDate!.toLocal())}',
        ),
      ('Paid by', paymentModeLabel(p.paymentMode)),
      if ((p.transactionId ?? '').trim().isNotEmpty)
        ('Transaction ID', p.transactionId!.trim()),
      if ((p.notes ?? '').trim().isNotEmpty) ('Notes', p.notes!.trim()),
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppGap.page, 0, AppGap.page, AppGap.m),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(formatRupees(p.amount), style: AppText.number),
              Text(
                (p.member?.name ?? '').trim().isEmpty ? 'Member' : p.member!.name!.trim(),
                style: AppText.body,
              ),
              const SizedBox(height: AppGap.m),
              for (final (label, value) in rows)
                if (value.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(width: 112, child: Text(label, style: AppText.detail)),
                        Expanded(
                          child: Text(value,
                              style: AppText.detail.copyWith(color: AppColors.textPrimary)),
                        ),
                      ],
                    ),
                  ),
              const SizedBox(height: AppGap.m),
              if ((p.amount ?? 0) > 0)
                AppButton('Share receipt', icon: Icons.receipt_long_outlined, onPressed: () {
                  Navigator.pop(sheet);
                  _shareReceipt(p);
                }),
            ],
          ),
        ),
      ),
    );
  }
}

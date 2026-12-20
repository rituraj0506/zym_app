import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';

import '../../../../../api_serves/fee_details_api_service.dart';
import '../../../../../theme/app_colors.dart';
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
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Preparing the receipt...')));
    try {
      final bytes = await FeeDetailsApiService.memberPaymentReceiptPdf(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      await showReceiptFromBytes(context, bytes);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not get the receipt. Please try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _downloadingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: Navigator.of(context).canPop() ? 0 : 18,
        title: const Text(
          'Payments',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: BlocBuilder<TransactionDetailsCubit, TransactionState>(
        builder: (context, state) {
          final cubit = context.read<TransactionDetailsCubit>();
          Widget body;
          if (state is TransactionLoaded) {
            body = _loaded(state, cubit.transactions, cubit.hasMore);
          } else if (state is TransactionError) {
            body = _message(
              icon: Icons.cloud_off_rounded,
              title: 'Could not load payments',
              text: _clean(state.message),
              retry: cubit.refresh,
            );
          } else {
            body = _loading();
          }
          return RefreshIndicator(
            color: AppColors.primary,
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
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 32),
      children: [
        _summary(
          today: state.todayCollection.totalCollection,
          month: state.monthlyCollection.totalCollection,
          count: total,
        ),
        if (sorted.isEmpty)
          SizedBox(
            height: 340,
            child: _message(
              icon: Icons.receipt_long_outlined,
              title: 'No payments yet',
              text:
                  'Fees you collect when adding or renewing members show here.',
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
    Widget figure(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: .85),
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.gradientStart, AppColors.gradientEnd],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IntrinsicHeight(
            child: Row(
              children: [
                figure('Collected today', formatRupees(today)),
                Container(
                  width: 1,
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  color: Colors.white.withValues(alpha: .25),
                ),
                figure('This month', formatRupees(month)),
              ],
            ),
          ),
          if (count != null) ...[
            const SizedBox(height: 12),
            Text(
              '$count ${count == 1 ? 'payment' : 'payments'} in all',
              style: TextStyle(
                color: Colors.white.withValues(alpha: .85),
                fontSize: 12.5,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _dayLabel(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }

  Widget _paymentRow(TransactionData p) {
    final name = (p.member?.name ?? '').trim();
    final plan = (p.plan?.planName ?? '').trim();
    final type = paymentTypeLabel(p.paymentType);
    final time = p.paidDate == null
        ? ''
        : DateFormat('h:mm a').format(p.paidDate!.toLocal());
    final subtitle = [
      type,
      if (plan.isNotEmpty) plan,
      if (time.isNotEmpty) time,
    ].join('  \u00B7  ');

    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _showDetails(p),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border.withValues(alpha: .7)),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.primaryLight,
                child: Text(
                  _initials(name.isEmpty ? 'Member' : name),
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? 'Member' : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatRupees(p.amount),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  _modePill(p.paymentMode),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modePill(String? mode) {
    final label = paymentModeLabel(mode);
    final color = switch (label) {
      'UPI' => const Color(0xFF7C3AED),
      'Bank' => const Color(0xFF2563EB),
      _ => const Color(0xFF16A34A),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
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
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                formatRupees(p.amount),
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                (p.member?.name ?? '').trim().isEmpty
                    ? 'Member'
                    : p.member!.name!.trim(),
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              for (final (label, value) in rows)
                if (value.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 112,
                          child: Text(
                            label,
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            value,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              const SizedBox(height: 14),
              if ((p.amount ?? 0) > 0)
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(sheet);
                      _shareReceipt(p);
                    },
                    icon: const Icon(Icons.receipt_long_outlined, size: 19),
                    label: const Text(
                      'Share receipt',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- states

  Widget _loading() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 32),
      children: [
        for (final h in [110.0, 70.0, 70.0, 70.0, 70.0, 70.0])
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Shimmer.fromColors(
              baseColor: const Color(0xFFE9EAF0),
              highlightColor: const Color(0xFFF6F7FA),
              child: Container(
                height: h,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _message({
    required IconData icon,
    required String title,
    required String text,
    Future<void> Function()? retry,
  }) {
    final content = Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 24, 32, 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 64,
              width: 64,
              decoration: const BoxDecoration(
                color: AppColors.primaryLight,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppColors.primary, size: 30),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            if (retry != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(onPressed: retry, child: const Text('Retry')),
            ],
          ],
        ),
      ),
    );
    if (retry == null) return content;
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: SizedBox(height: c.maxHeight, child: content),
      ),
    );
  }
}

String _initials(String text) {
  final parts = text
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) {
    final s = parts.first;
    return s.substring(0, s.length >= 2 ? 2 : 1).toUpperCase();
  }
  return (parts[0][0] + parts[1][0]).toUpperCase();
}

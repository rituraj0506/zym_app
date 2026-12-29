import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../network/app_error.dart';
import '../../../owner/features/fee/presentation/pages/transaction_details_page.dart'
    show formatRupees, paymentModeLabel;
import '../../../owner/features/fee/presentation/widgets/receipt_share_sheet.dart';
import '../../../widgets/ui.dart';
import '../../api_service/my_payments_api_service.dart';

/// What the member paid to the gym that is open, with a receipt for each.
class MyPaymentsPage extends StatefulWidget {
  const MyPaymentsPage({super.key});

  @override
  State<MyPaymentsPage> createState() => _MyPaymentsPageState();
}

class _MyPaymentsPageState extends State<MyPaymentsPage> {
  static const _notListed = "Payments from before your gym used this app are not listed.";
  static final _date = DateFormat('d MMM yyyy');

  List<MyPayment>? _payments;
  String? _failed;

  /// The payment whose receipt is on the way.
  String? _getting;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final payments = await MyPaymentsApiService.list();
      if (!mounted) return;
      setState(() {
        _payments = payments;
        _failed = null;
      });
    } catch (e) {
      if (!mounted) return;
      // A failed refresh leaves the list as it was.
      if (_payments == null) {
        setState(() => _failed = errorText(e));
      } else {
        showAppMessage(context, errorText(e), failed: true);
      }
    }
  }

  Future<void> _receipt(MyPayment p) async {
    if (_getting != null) return;
    setState(() => _getting = p.id);
    try {
      final bytes = await MyPaymentsApiService.receipt(p.id);
      if (!mounted) return;
      await showReceiptFromBytes(context, bytes,
          detail: 'Share it or open it on this phone.');
    } catch (_) {
      if (mounted) {
        showAppMessage(context, 'Could not get the receipt. Please try again.', failed: true);
      }
    } finally {
      if (mounted) setState(() => _getting = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final payments = _payments;
    return Scaffold(
      appBar: AppBar(title: const Text('Payments')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: payments != null
                ? payments.isEmpty
                    ? const EmptyView(
                        icon: Icons.receipt_long_outlined,
                        title: 'No payments yet',
                        text: _notListed)
                    : RefreshIndicator(onRefresh: _load, child: _list(payments))
                : _failed != null
                    ? ErrorView(_failed!, title: "Couldn't load your payments", onRetry: _load)
                    : const LoadingList(rows: 4, rowHeight: 150, top: AppGap.s),
          ),
        ),
      ),
    );
  }

  Widget _list(List<MyPayment> payments) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(AppGap.page, AppGap.s, AppGap.page, AppGap.xl),
        children: [
          for (final p in payments)
            Padding(padding: const EdgeInsets.only(bottom: AppGap.m), child: _card(p)),
          const Text(_notListed, textAlign: TextAlign.center, style: AppText.detail),
        ],
      );

  Widget _card(MyPayment p) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppGap.s,
            children: [
              Text(formatRupees(p.amount), style: AppText.title),
              StatusLabel(paymentModeLabel(p.mode), Status.neutral),
            ],
          ),
          if (p.paid != null) Text('Paid on ${_date.format(p.paid!)}', style: AppText.detail),
          const SizedBox(height: AppGap.s),
          if (p.plan.isNotEmpty) Text(p.plan, style: AppText.bodyBold),
          if (p.from != null && p.until != null)
            Text('${_date.format(p.from!)} to ${_date.format(p.until!)}', style: AppText.detail),
          if (p.receiptNumber.isNotEmpty)
            Text('Receipt no. ${p.receiptNumber}', style: AppText.detail),
          if (p.amount > 0) ...[
            const SizedBox(height: AppGap.m),
            AppButton.soft('Share receipt',
                wide: true,
                icon: Icons.receipt_long_outlined,
                busy: _getting == p.id,
                onPressed: () => _receipt(p)),
          ],
        ],
      ),
    );
  }
}

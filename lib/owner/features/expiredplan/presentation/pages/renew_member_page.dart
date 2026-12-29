import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../../widgets/ui.dart';
import '../../../../models/gym_plan_response.dart';
import '../../../plan/presentation/cubit/plan_cubit.dart';
import '../../../plan/presentation/cubit/plan_state.dart';
import '../cubit/expired_plan_cubit.dart';
import '../cubit/renew_member_cubit.dart';
import '../cubit/renew_member_state.dart';

/// The day [months] after [day]; the 31st becomes the last day of a short
/// month (as the server does: 31 Jan + 1 month = 28/29 Feb).
DateTime addMonthsClamped(DateTime day, int months) {
  final total = day.month - 1 + months;
  final year = day.year + total ~/ 12;
  final month = total % 12 + 1;
  final last = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, day.day > last ? last : day.day);
}

/// What a renew / rejoin gives, the same way the server works it out.
class RenewalPeriod {
  /// The membership is valid through this day.
  final DateTime endsOn;

  /// True when the months are counted from today (rejoin, no end date, or a
  /// renewal that would otherwise still end in the past).
  final bool fromToday;

  const RenewalPeriod(this.endsOn, this.fromToday);
}

RenewalPeriod renewalPeriod({
  required DateTime? currentEnd,
  required int months,
  required bool rejoin,
  required DateTime today,
}) {
  final t = DateTime(today.year, today.month, today.day);
  if (rejoin || currentEnd == null)
    return RenewalPeriod(addMonthsClamped(t, months), true);
  final local = currentEnd.toLocal();
  final from = DateTime(local.year, local.month, local.day);
  final end = addMonthsClamped(from, months);
  // Server rule (19 Dec 2026): a renewal never leaves the member ending in the past.
  if (end.isBefore(t)) return RenewalPeriod(addMonthsClamped(t, months), true);
  return RenewalPeriod(end, false);
}

/// Bottom sheet to renew a member (or, for an expired member, rejoin):
/// pick a plan and how they paid; it shows the new end date before saving.
class RenewMemberPage extends StatefulWidget {
  final String memberId;
  final DateTime? expiryDate;
  final bool allowRejoin;
  final String? memberName;

  const RenewMemberPage({
    super.key,
    required this.memberId,
    this.expiryDate,
    this.allowRejoin = true,
    this.memberName,
  });

  @override
  State<RenewMemberPage> createState() => _RenewMemberPageState();
}

class _RenewMemberPageState extends State<RenewMemberPage> {
  String selectedPlanId = '';
  int? selectedPlanDuration;
  String selectedPaymentMode = 'cash';
  late bool isRejoin;
  bool _planMissing = false;

  final _date = DateFormat('d MMM yyyy');

  int get _daysSinceEnd {
    final e = widget.expiryDate?.toLocal();
    if (e == null) return 0;
    final now = DateTime.now();
    return DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(e.year, e.month, e.day)).inDays;
  }

  @override
  void initState() {
    super.initState();
    // Long gaps start fresh by default; the owner can still switch.
    isRejoin = widget.allowRejoin && _daysSinceEnd > 30;
  }

  void _submit() {
    if (selectedPlanId.isEmpty) {
      setState(() => _planMissing = true);
      return;
    }
    final cubit = context.read<RenewMemberCubit>();
    if (isRejoin) {
      cubit.rejoinMember(
        memberId: widget.memberId,
        planId: selectedPlanId,
        paymentMode: selectedPaymentMode,
      );
    } else {
      cubit.renewMember(
        memberId: widget.memberId,
        planId: selectedPlanId,
        paymentMode: selectedPaymentMode,
      );
    }
  }

  String _clean(String m) =>
      m.startsWith('Exception:') ? m.substring(10).trim() : m;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<RenewMemberCubit, RenewMemberState>(
      listener: (context, state) {
        if (state is! RenewMemberSuccess) return;
        showAppMessage(context, state.message);
        context.read<ExpiredPlanCubit>().fetchAll();
        Navigator.pop(context, true);
      },
      builder: (context, state) {
        // Said here: a message at the bottom of the page is hidden behind this sheet.
        final problem = _planMissing
            ? 'Please select a plan'
            : state is RenewMemberError
                ? _clean(state.message)
                : null;
        return AppSheet(
          title: isRejoin ? 'Rejoin membership' : 'Renew membership',
          detail: _subtitle(),
          bottom: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (problem != null) ...[
                AppNote.failed(problem),
                const SizedBox(height: AppGap.m),
              ],
              AppButton(
                isRejoin ? 'Confirm rejoin' : 'Confirm renewal',
                busy: state is RenewMemberLoading,
                onPressed: _submit,
              ),
            ],
          ),
          children: [
            // Renew continues the old cycle, Rejoin starts fresh today.
            if (widget.allowRejoin) ...[
              ChoiceCards<bool>(
                options: const [
                  (false, 'Renew', 'Continue from the old end date'),
                  (true, 'Rejoin', 'Start fresh from today'),
                ],
                selected: isRejoin,
                onChanged: (rejoin) => setState(() => isRejoin = rejoin),
              ),
              const SizedBox(height: AppGap.l),
            ],
            FieldLabel('Plan', child: _plans()),
            const SizedBox(height: AppGap.l),
            FieldLabel(
              'Paid by',
              child: ChoiceCards<String>(
                options: const [
                  ('cash', 'Cash', null),
                  ('upi', 'UPI', null),
                  ('bank', 'Bank', null),
                ],
                selected: selectedPaymentMode,
                onChanged: (mode) => setState(() => selectedPaymentMode = mode),
              ),
            ),
            const SizedBox(height: AppGap.l),
            _preview(),
          ],
        );
      },
    );
  }

  String _subtitle() {
    final who = (widget.memberName ?? '').trim();
    final e = widget.expiryDate?.toLocal();
    final String when;
    if (e == null) {
      when = 'No end date yet';
    } else if (_daysSinceEnd > 0) {
      when = 'Plan ended on ${_date.format(e)}';
    } else {
      when = 'Plan ends on ${_date.format(e)}';
    }
    return who.isEmpty ? when : '$who  \u00B7  $when';
  }

  Widget _plans() {
    return BlocBuilder<PlanCubit, PlanState>(
      builder: (context, state) {
        if (state is PlanDetailsError) {
          return AppNote.failed(_clean(state.message));
        }
        if (state is! PlanDetailsLoaded) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        // The server only accepts active plans.
        final plans = (state.plans.data ?? [])
            .where((p) => p.isActive != false)
            .toList();
        if (plans.isEmpty) {
          return const AppNote(
            'No active plans. Add a plan first from Profile or the dashboard.',
            status: Status.attention,
          );
        }
        return Column(
          children: [
            for (final p in plans)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _planTile(p),
              ),
          ],
        );
      },
    );
  }

  Widget _planTile(GymPlan plan) {
    final selected = selectedPlanId == plan.id;
    final months = plan.durationInMonths ?? 1;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: selected ? AppColors.primaryLight : AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          side: BorderSide(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: AppListRow(
          leading: Icon(
            selected
                ? Icons.radio_button_checked_rounded
                : Icons.radio_button_off_rounded,
            color: selected ? AppColors.primary : AppColors.hint,
          ),
          title: plan.planName ?? 'Plan',
          detail: months == 1 ? '1 month' : '$months months',
          trailing: Text(
            NumberFormat.currency(
              locale: 'en_IN',
              symbol: '\u20B9',
              decimalDigits: 0,
            ).format(plan.price ?? 0),
            style: AppText.bodyBold,
          ),
          onTap: () => setState(() {
            selectedPlanId = plan.id ?? '';
            selectedPlanDuration = months;
            _planMissing = false;
          }),
        ),
      ),
    );
  }

  /// The new end date, worked out exactly like the server.
  Widget _preview() {
    if (selectedPlanDuration == null) {
      return const AppNote(
        'Pick a plan to see the new end date.',
        icon: Icons.event_outlined,
      );
    }
    final p = renewalPeriod(
      currentEnd: widget.expiryDate,
      months: selectedPlanDuration!,
      rejoin: isRejoin,
      today: DateTime.now(),
    );
    final String why;
    if (isRejoin) {
      why = 'Counted from today.';
    } else if (p.fromToday && widget.expiryDate != null) {
      why =
          'The old plan ended too long ago, so the months are counted from today.';
    } else if (widget.expiryDate == null) {
      why = 'Counted from today.';
    } else {
      why =
          'Added to the old end date (${_date.format(widget.expiryDate!.toLocal())}).';
    }
    return AppNote(
      why,
      title: 'Active till ${_date.format(p.endsOn)}',
      status: Status.good,
      icon: Icons.event_available_rounded,
    );
  }
}

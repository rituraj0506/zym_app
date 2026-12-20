import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../../theme/app_colors.dart';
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please select a plan')));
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
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: BlocConsumer<RenewMemberCubit, RenewMemberState>(
          listener: (context, state) {
            if (state is RenewMemberSuccess) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(state.message)));
              context.read<ExpiredPlanCubit>().fetchAll();
              Navigator.pop(context, true);
            }
            if (state is RenewMemberError) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: const Color(0xFFDC2626),
                  content: Text(_clean(state.message)),
                ),
              );
            }
          },
          builder: (context, state) {
            final saving = state is RenewMemberLoading;
            return Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
                    children: [
                      Text(
                        isRejoin ? 'Rejoin membership' : 'Renew membership',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _subtitle(),
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (widget.allowRejoin) ...[
                        const SizedBox(height: 16),
                        _modeChoice(),
                      ],
                      _label('Plan'),
                      _plans(),
                      _label('Paid by'),
                      _paymentModes(),
                      const SizedBox(height: 16),
                      _preview(),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
                  child: SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton(
                      onPressed: saving ? null : _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        disabledBackgroundColor: AppColors.primary.withValues(
                          alpha: .5,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: saving
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              isRejoin ? 'Confirm rejoin' : 'Confirm renewal',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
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

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 20, 2, 8),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
    ),
  );

  /// Renew (continue the old cycle) or Rejoin (start fresh today).
  Widget _modeChoice() {
    Widget option({
      required bool rejoin,
      required String title,
      required String text,
    }) {
      final selected = isRejoin == rejoin;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => isRejoin = rejoin),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: selected ? AppColors.primaryLight : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? AppColors.primary : AppColors.border,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: selected ? AppColors.primary : AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  text,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          option(
            rejoin: false,
            title: 'Renew',
            text: 'Continue from the old end date',
          ),
          const SizedBox(width: 10),
          option(rejoin: true, title: 'Rejoin', text: 'Start fresh from today'),
        ],
      ),
    );
  }

  Widget _plans() {
    return BlocBuilder<PlanCubit, PlanState>(
      builder: (context, state) {
        if (state is PlanDetailsError) {
          return _note(Icons.cloud_off_rounded, _clean(state.message));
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
          return _note(
            Icons.info_outline_rounded,
            'No active plans. Add a plan first from Profile or the dashboard.',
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
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() {
          selectedPlanId = plan.id ?? '';
          selectedPlanDuration = months;
        }),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? AppColors.primary : AppColors.hint,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan.planName ?? 'Plan',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      months == 1 ? '1 month' : '$months months',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                NumberFormat.currency(
                  locale: 'en_IN',
                  symbol: '\u20B9',
                  decimalDigits: 0,
                ).format(plan.price ?? 0),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _paymentModes() {
    const modes = [('cash', 'Cash'), ('upi', 'UPI'), ('bank', 'Bank')];
    return Row(
      children: [
        for (var i = 0; i < modes.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: ChoiceChip(
              label: SizedBox(
                width: double.infinity,
                child: Text(modes[i].$2, textAlign: TextAlign.center),
              ),
              selected: selectedPaymentMode == modes[i].$1,
              showCheckmark: false,
              onSelected: (_) =>
                  setState(() => selectedPaymentMode = modes[i].$1),
              selectedColor: AppColors.primaryLight,
              backgroundColor: Colors.white,
              labelStyle: TextStyle(
                fontWeight: FontWeight.w600,
                color: selectedPaymentMode == modes[i].$1
                    ? AppColors.primary
                    : AppColors.textPrimary,
              ),
              side: BorderSide(
                color: selectedPaymentMode == modes[i].$1
                    ? AppColors.primary
                    : AppColors.border,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// The new end date, worked out exactly like the server.
  Widget _preview() {
    if (selectedPlanDuration == null) {
      return _note(
        Icons.event_outlined,
        'Pick a plan to see the new end date.',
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
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFA7F3D0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.event_available_rounded,
            color: Color(0xFF16A34A),
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Active till ${_date.format(p.endsOn)}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF065F46),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  why,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF047857),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _note(IconData icon, String text) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.border),
    ),
    child: Row(
      children: [
        Icon(icon, color: AppColors.hint, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    ),
  );
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../../widgets/ui.dart';
import '../../../../models/gym_plan_response.dart';
import '../cubit/plan_cubit.dart';
import '../cubit/plan_state.dart';
import 'add_plan__page.dart';

final _rupees = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '\u20B9',
  decimalDigits: 0,
);

/// "1 month", "3 months".
String monthsLabel(int? months) {
  final m = months ?? 1;
  return m == 1 ? '1 month' : '$m months';
}

/// "₹1,333 / month" for plans longer than a month; null otherwise.
String? perMonthLabel(int? price, int? months) {
  final m = months ?? 1;
  if (m <= 1 || price == null || price <= 0) return null;
  return '${_rupees.format((price / m).round())} / month';
}

/// The gym's membership plans: add, edit and stop offering a plan.
class PlanDetailsPage extends StatefulWidget {
  const PlanDetailsPage({super.key});

  @override
  State<PlanDetailsPage> createState() => _PlanDetailsPageState();
}

class _PlanDetailsPageState extends State<PlanDetailsPage> {
  /// The last loaded list, kept on screen while the cubit is busy with
  /// something else (saving, disabling, another page loading plans).
  List<GymPlan>? _plans;
  List<GymPlan> _stopped = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    final s = context.read<PlanCubit>().state;
    if (s is PlanDetailsLoaded) _take(s);
    context.read<PlanCubit>().getAllPlans();
  }

  void _take(PlanDetailsLoaded s) {
    _plans = _active(s);
    _stopped = s.plans.disabledPlans;
  }

  List<GymPlan> _active(PlanDetailsLoaded s) {
    final list = (s.plans.data ?? []).where((p) => p.isActive != false).toList()
      ..sort(
        (a, b) => (a.durationInMonths ?? 0).compareTo(b.durationInMonths ?? 0),
      );
    return list;
  }

  Future<void> _reload() => context.read<PlanCubit>().getAllPlans();

  Future<void> _openForm([GymPlan? plan]) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AddPlanPage(plan: plan)),
    );
    if (mounted) _reload();
  }

  Future<void> _confirmDisable(GymPlan plan) async {
    final last = (_plans?.length ?? 0) <= 1;
    final yes = await confirmDialog(
      context,
      title: 'Stop offering "${plan.planName ?? 'this plan'}"?',
      warning: last
          ? 'This is your only plan. Without a plan you can\'t add or renew members.'
          : null,
      text: 'It will no longer show when you add or renew members. Members already on '
          'this plan keep their end dates. You can offer it again later from this page.',
      yes: 'Stop offering',
      danger: true,
    );
    if (yes && mounted) {
      context.read<PlanCubit>().disablePlan(id: plan.id ?? '');
    }
  }

  String _clean(String m) =>
      m.startsWith('Exception:') ? m.substring(10).trim() : m;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PlanCubit, PlanState>(
      listener: (context, state) {
        if (state is PlanDetailsLoaded) {
          setState(() {
            _take(state);
            _error = null;
          });
        }
        if (state is PlanDetailsError) {
          setState(() => _error = _clean(state.message));
        }
        if (state is PlanOfferSuccess) {
          showAppMessage(context, state.message);
        }
        if (state is PlanOfferError) {
          showAppMessage(context, _clean(state.message), failed: true);
        }
      },
      builder: (context, state) {
        // Read the list from the state too: a load that finishes before this
        // page listens must still show.
        if (state is PlanDetailsLoaded) _take(state);
        if (state is PlanDetailsError) _error = _clean(state.message);
        final plans = _plans;
        final busy = state is PlanOfferLoading;

        Widget body;
        if (plans == null && _error != null) {
          body = ErrorView(_error!, title: 'Could not load plans', onRetry: _reload);
        } else if (plans == null) {
          body = const LoadingList(rows: 4, rowHeight: 88, top: AppGap.s);
        } else if (plans.isEmpty && _stopped.isEmpty) {
          body = EmptyView(
            icon: Icons.card_membership_outlined,
            title: 'No plans yet',
            text:
                'Add a Monthly, 3 Months, 6 Months or 1 Year plan. You pick one when adding or renewing a member.',
            action: 'Create a plan',
            onAction: () {
              _openForm();
            },
          );
        } else {
          body = ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(AppGap.page, AppGap.s, AppGap.page, AppGap.xl),
            children: [
              Text(
                plans.isEmpty
                    ? 'No active plan. Add one, or offer a stopped plan again, to add or renew members.'
                    : '${plans.length} active ${plans.length == 1 ? 'plan' : 'plans'}',
                style: AppText.detail,
              ),
              const SizedBox(height: AppGap.m),
              for (final p in plans)
                Padding(padding: const EdgeInsets.only(bottom: 10), child: _planCard(p)),
              if (_stopped.isNotEmpty) ...[
                const SectionTitle('Not offered'),
                for (final p in _stopped)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _stoppedCard(p, busy: busy),
                  ),
              ],
            ],
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text('Plans'),
            bottom: busy
                ? const PreferredSize(
                    preferredSize: Size.fromHeight(2),
                    child: LinearProgressIndicator(minHeight: 2),
                  )
                : null,
          ),
          bottomNavigationBar: plans != null && (plans.isNotEmpty || _stopped.isNotEmpty)
              ? BottomAction(
                  child: AppButton(
                    'Add plan',
                    icon: Icons.add_rounded,
                    // Not awaited by the button: the form stays open for a while.
                    onPressed: () {
                      _openForm();
                    },
                  ),
                )
              : null,
          body: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: _reload,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: body,
              ),
            ),
          ),
        );
      },
    );
  }

  String _members(int n) => switch (n) {
    0 => 'No active members',
    1 => '1 active member',
    _ => '$n active members',
  };

  Widget _stoppedCard(GymPlan p, {required bool busy}) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: AppListRow(
        title: p.planName ?? 'Plan',
        detail: '${_rupees.format(p.price ?? 0)} for ${monthsLabel(p.durationInMonths)}'
            '${(p.memberCount ?? 0) > 0 ? ' \u00B7 ${_members(p.memberCount!)}' : ''}',
        trailing: AppButton.soft(
          'Offer again',
          onPressed: busy ? null : () => context.read<PlanCubit>().enablePlan(id: p.id ?? ''),
        ),
      ),
    );
  }

  Widget _planCard(GymPlan p) {
    final perMonth = perMonthLabel(p.price, p.durationInMonths);
    final description = (p.description ?? '').trim();
    return AppCard(
      padding: EdgeInsets.zero,
      child: AppListRow(
        padding: const EdgeInsets.fromLTRB(AppGap.l, AppGap.m, AppGap.xs, AppGap.m),
        leading: ExcludeSemantics(
          child: Container(
            height: 48,
            width: 48,
            padding: const EdgeInsets.all(AppGap.xs),
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(AppRadius.field),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  Text('${p.durationInMonths ?? 1}',
                      style: AppText.section.copyWith(color: AppColors.primaryDark, height: 1.1)),
                  Text('mo', style: AppText.small.copyWith(color: AppColors.primaryDark, height: 1.1)),
                ],
              ),
            ),
          ),
        ),
        title: p.planName ?? 'Plan',
        detail: '${_rupees.format(p.price ?? 0)} for ${monthsLabel(p.durationInMonths)}',
        detailColor: AppColors.textPrimary,
        below: perMonth == null && p.memberCount == null && description.isEmpty
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (perMonth != null)
                    Text(perMonth, style: AppText.detail.copyWith(color: AppColors.success)),
                  if (p.memberCount != null) Text(_members(p.memberCount!), style: AppText.detail),
                  if (description.isNotEmpty)
                    Text(description,
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.detail),
                ],
              ),
        trailing: PopupMenuButton<String>(
          tooltip: 'More',
          icon: const Icon(Icons.more_vert_rounded, color: AppColors.textSecondary, size: 20),
          onSelected: (v) {
            if (v == 'edit') _openForm(p);
            if (v == 'disable') _confirmDisable(p);
          },
          itemBuilder: (_) => [
            const PopupMenuItem(
              value: 'edit',
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.edit_outlined),
                title: Text('Edit plan', style: AppText.body),
              ),
            ),
            PopupMenuItem(
              value: 'disable',
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.block_rounded, color: AppColors.error),
                title: Text('Stop offering',
                    style: AppText.body.copyWith(color: AppColors.error)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

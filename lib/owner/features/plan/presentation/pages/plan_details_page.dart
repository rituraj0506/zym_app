import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';

import '../../../../../theme/app_colors.dart';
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
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Stop offering "${plan.planName ?? 'this plan'}"?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (last) ...[
              const Text(
                'This is your only plan. Without a plan you can\'t add or renew members.',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFDC2626),
                ),
              ),
              const SizedBox(height: 12),
            ],
            const Text(
              'It will no longer show when you add or renew members. Members already on '
              'this plan keep their end dates. You can offer it again later from this page.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
            ),
            child: const Text('Stop offering'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) {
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
        if (state is PlanDetailsError)
          setState(() => _error = _clean(state.message));
        if (state is PlanOfferSuccess) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(state.message)));
        }
        if (state is PlanOfferError) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(_clean(state.message))));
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
          body = _message(
            icon: Icons.cloud_off_rounded,
            title: 'Could not load plans',
            text: _error!,
            action: ('Retry', _reload),
          );
        } else if (plans == null) {
          body = _loading();
        } else if (plans.isEmpty && _stopped.isEmpty) {
          body = _message(
            icon: Icons.card_membership_outlined,
            title: 'No plans yet',
            text:
                'Add a Monthly, 3 Months, 6 Months or 1 Year plan. You pick one when adding or renewing a member.',
            action: ('Create a plan', () => _openForm()),
          );
        } else {
          body = ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 100),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 0, 2, 12),
                child: Text(
                  plans.isEmpty
                      ? 'No active plan. Add one, or offer a stopped plan again, to add or renew members.'
                      : '${plans.length} active ${plans.length == 1 ? 'plan' : 'plans'}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              for (final p in plans)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _planCard(p),
                ),
              if (_stopped.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.fromLTRB(2, 14, 2, 10),
                  child: Text(
                    'Not offered',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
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
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.background,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            titleSpacing: Navigator.of(context).canPop() ? 0 : 18,
            title: const Text(
              'Plans',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            bottom: busy
                ? const PreferredSize(
                    preferredSize: Size.fromHeight(2),
                    child: LinearProgressIndicator(minHeight: 2),
                  )
                : null,
          ),
          floatingActionButton: plans != null && (plans.isNotEmpty || _stopped.isNotEmpty)
              ? FloatingActionButton.extended(
                  onPressed: () => _openForm(),
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: const StadiumBorder(),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text(
                    'Add plan',
                    style: TextStyle(fontWeight: FontWeight.w600),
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
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      decoration: BoxDecoration(
        color: AppColors.inputFill,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: .7)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.planName ?? 'Plan',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_rupees.format(p.price ?? 0)} for ${monthsLabel(p.durationInMonths)}'
                  '${(p.memberCount ?? 0) > 0 ? '  \u00B7  ${_members(p.memberCount!)}' : ''}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: busy
                ? null
                : () => context.read<PlanCubit>().enablePlan(id: p.id ?? ''),
            child: const Text('Offer again'),
          ),
        ],
      ),
    );
  }

  Widget _planCard(GymPlan p) {
    final perMonth = perMonthLabel(p.price, p.durationInMonths);
    final description = (p.description ?? '').trim();
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 6, 14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: .7)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 44,
            width: 44,
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${p.durationInMonths ?? 1}',
                  style: const TextStyle(
                    fontSize: 16,
                    height: 1,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  (p.durationInMonths ?? 1) == 1 ? 'MONTH' : 'MONTHS',
                  style: const TextStyle(
                    fontSize: 8,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .4,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.planName ?? 'Plan',
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: _rupees.format(p.price ?? 0),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      TextSpan(
                        text: '  for ${monthsLabel(p.durationInMonths)}',
                      ),
                    ],
                  ),
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                if (perMonth != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    perMonth,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF16A34A),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                if (p.memberCount != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    _members(p.memberCount!),
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'More',
            icon: const Icon(
              Icons.more_vert_rounded,
              color: AppColors.textSecondary,
              size: 20,
            ),
            onSelected: (v) {
              if (v == 'edit') _openForm(p);
              if (v == 'disable') _confirmDisable(p);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'edit',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.edit_outlined),
                  title: Text('Edit plan'),
                ),
              ),
              PopupMenuItem(
                value: 'disable',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.block_rounded, color: Color(0xFFDC2626)),
                  title: Text(
                    'Stop offering',
                    style: TextStyle(color: Color(0xFFDC2626)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _loading() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 32),
      children: [
        for (var i = 0; i < 4; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Shimmer.fromColors(
              baseColor: const Color(0xFFE9EAF0),
              highlightColor: const Color(0xFFF6F7FA),
              child: Container(
                height: 76,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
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
    required (String, VoidCallback) action,
  }) {
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: SizedBox(
          height: c.maxHeight,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(32, 0, 32, 60),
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
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: action.$2,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      action.$1,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

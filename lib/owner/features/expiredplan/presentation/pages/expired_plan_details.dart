import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../../widgets/ui.dart';
import '../../../../widgets/segmented_tabs.dart';
import '../../../home/presentation/cubit/owner_dashboard_cubit.dart';
import '../../../home/presentation/cubit/owner_dashboard_state.dart';
import '../../../plan/presentation/cubit/plan_cubit.dart';
import '../cubit/delete_member_cubit.dart';
import '../cubit/expired_plan_cubit.dart';
import '../cubit/expired_plan_state.dart';
import '../cubit/renew_member_cubit.dart';
import 'delete_member_page.dart';
import 'renew_member_page.dart';

/// One member on the Renewals page, from either list.
class RenewalMember {
  final String id;
  final String name;
  final String phone;
  final String planName;
  final DateTime? expiryDate;

  const RenewalMember({
    required this.id,
    required this.name,
    required this.phone,
    required this.planName,
    required this.expiryDate,
  });

  /// The member's own name / number; older records only have them on the login user.
  static RenewalMember from(dynamic m) {
    String pick(String? own, String? fromUser) {
      final o = (own ?? '').trim();
      return o.isNotEmpty ? o : (fromUser ?? '').trim();
    }

    return RenewalMember(
      id: (m.id as String?) ?? '',
      name: pick(m.name as String?, m.user?.name as String?),
      phone: pick(m.mobNo as String?, m.user?.mobNo as String?),
      planName: ((m.plan?.planName as String?) ?? '').trim(),
      expiryDate: m.expiryDate as DateTime?,
    );
  }
}

/// "Ends today", "Ends in 3 days", "Expired on 29 Oct" for a plan end date.
String renewalStatus(DateTime? expiry, DateTime now) {
  if (expiry == null) return 'No end date';
  final e = expiry.toLocal();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(e.year, e.month, e.day);
  final diff = day.difference(today).inDays;
  if (diff < 0) {
    if (diff == -1) return 'Expired yesterday';
    return 'Expired on ${DateFormat(e.year == now.year ? 'd MMM' : 'd MMM yyyy').format(e)}';
  }
  if (diff == 0) return 'Ends today';
  if (diff == 1) return 'Ends tomorrow';
  return 'Ends in $diff days';
}

/// The WhatsApp reminder text for a member.
String renewalReminder({
  required String name,
  required String gymName,
  required DateTime? expiry,
  required DateTime now,
}) {
  final first = name.trim().split(RegExp(r'\s+')).first;
  final hi = first.isEmpty ? 'Hi' : 'Hi $first';
  final gym = gymName.trim().isEmpty ? 'the gym' : gymName.trim();
  if (expiry == null) return '$hi, please renew your membership at $gym.';
  final e = expiry.toLocal();
  final date = DateFormat('d MMM').format(e);
  final ended = DateTime(
    e.year,
    e.month,
    e.day,
  ).isBefore(DateTime(now.year, now.month, now.day));
  return ended
      ? '$hi, your membership at $gym ended on $date. Renew now to continue your workouts.'
      : '$hi, your membership at $gym ends on $date. Please renew to keep training without a break.';
}

/// Renewals: members whose plan ends in the next 7 days, and members whose
/// plan has ended, with Remind (WhatsApp), Renew / Rejoin and Delete.
class ExpiredMemberDetails extends StatefulWidget {
  /// 0 = Expiring Soon, 1 = Expired.
  final int initialTab;

  const ExpiredMemberDetails({super.key, this.initialTab = 0});

  @override
  State<ExpiredMemberDetails> createState() => _ExpiredMemberDetailsState();
}

class _ExpiredMemberDetailsState extends State<ExpiredMemberDetails> {
  late int selectedTab = widget.initialTab;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      context.read<ExpiredPlanCubit>().fetchAll();
    });
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels <
        _scrollController.position.maxScrollExtent - 200) {
      return;
    }
    final cubit = context.read<ExpiredPlanCubit>();
    if (selectedTab == 0) {
      cubit.loadMoreExpiringSoon();
    } else {
      cubit.loadMoreExpired();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  String get _gymName {
    final s = context.read<OwnerDashboardCubit>().state;
    return s is OwnerDashboardLoaded
        ? (s.dashboardData.data?.gym?.gymName ?? '')
        : '';
  }

  void _openRenewOrRejoinSheet(RenewalMember m, {required bool allowRejoin}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) {
        return MultiBlocProvider(
          providers: [
            BlocProvider.value(value: context.read<PlanCubit>()..getAllPlans()),
            BlocProvider(create: (_) => RenewMemberCubit()),
          ],
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.88,
            child: RenewMemberPage(
              memberId: m.id,
              expiryDate: m.expiryDate?.toLocal(),
              allowRejoin: allowRejoin,
              memberName: m.name,
            ),
          ),
        );
      },
    );
  }

  void _openDeleteSheet(String memberId) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => BlocProvider(
        create: (_) => DeleteMemberCubit(),
        child: DeleteMemberPage(memberId: memberId),
      ),
    );
  }

  Future<void> _call(String phone) async {
    final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (clean.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: clean);
    try {
      if (await canLaunchUrl(uri)) await launchUrl(uri);
    } catch (e) {
      debugPrint('Error making call: $e');
    }
  }

  Future<void> _remind(RenewalMember m) async {
    final digits = m.phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return;
    final phone = digits.length == 10 ? '91$digits' : digits;
    final text = Uri.encodeComponent(
      renewalReminder(
        name: m.name,
        gymName: _gymName,
        expiry: m.expiryDate,
        now: DateTime.now(),
      ),
    );
    final app = Uri.parse('whatsapp://send?phone=$phone&text=$text');
    final web = Uri.parse('https://wa.me/$phone?text=$text');
    try {
      if (await canLaunchUrl(app)) {
        await launchUrl(app, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(web, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint('Error launching WhatsApp: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: Navigator.of(context).canPop() ? 0 : AppGap.page,
        title: const Text('Renewals'),
      ),
      body: BlocBuilder<ExpiredPlanCubit, ExpiredPlanState>(
        builder: (context, state) {
          final cubit = context.read<ExpiredPlanCubit>();
          final soon = (cubit.expiringSoonPlan?.data ?? [])
              .map(RenewalMember.from)
              .toList();
          final ended = (cubit.expiredPlan?.data ?? [])
              .map(RenewalMember.from)
              .toList();
          final hasData =
              cubit.expiringSoonPlan != null || cubit.expiredPlan != null;
          final soonCount = cubit.expiringSoonPlan?.pagination?.totalMembers;
          final endedCount = cubit.expiredPlan?.pagination?.totalMembers;

          Widget body;
          if (!hasData && state is ExpiredPlanError) {
            body = ErrorView(_clean(state.message),
                title: 'Could not load renewals', onRetry: cubit.fetchAll);
          } else if (!hasData) {
            body = const LoadingList(rowHeight: 150);
          } else {
            body = _list(selectedTab == 0 ? soon : ended);
          }

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppGap.page, AppGap.xs, AppGap.page, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SegmentedTabs(
                          items: [
                            SegmentItem(
                              'Ending soon',
                              hasData ? (soonCount ?? soon.length) : null,
                            ),
                            SegmentItem(
                              'Expired',
                              hasData ? (endedCount ?? ended.length) : null,
                            ),
                          ],
                          selected: selectedTab,
                          onChanged: (i) {
                            if (_scrollController.hasClients) {
                              _scrollController.jumpTo(0);
                            }
                            setState(() => selectedTab = i);
                          },
                        ),
                        const SizedBox(height: 10),
                        Text(
                          selectedTab == 0
                              ? 'Plans ending in the next 7 days. Remind them before the last day.'
                              : 'Plans that have ended. Renew to continue, or rejoin to start fresh from today.',
                          style: AppText.detail,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () => cubit.fetchAll(),
                      child: body,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  String _clean(String m) =>
      m.startsWith('Exception:') ? m.substring(10).trim() : m;

  // ---------------------------------------------------------------- list

  Widget _list(List<RenewalMember> members) {
    if (members.isEmpty) {
      return selectedTab == 0
          ? const EmptyView(
              icon: Icons.event_available_outlined,
              title: 'No plans ending soon',
              text: 'Nobody\'s plan ends in the next 7 days.',
            )
          : const EmptyView(
              icon: Icons.verified_outlined,
              title: 'No expired plans',
              text: 'Every member has a running plan.',
            );
    }
    return ListView.separated(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(AppGap.page, 0, AppGap.page, AppGap.xl),
      itemCount: members.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) => _card(members[i]),
    );
  }

  Widget _card(RenewalMember m) {
    final expired = selectedTab == 1;
    final color = expired ? AppColors.error : AppColors.warning;
    final hasPhone = m.phone.isNotEmpty;
    final name = m.name.isEmpty ? 'Member' : m.name;

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          AppListRow(
            padding: const EdgeInsets.fromLTRB(AppGap.l, AppGap.m, AppGap.xs, AppGap.s),
            leading: InitialsAvatar(name),
            title: name,
            detail: [
              if (m.planName.isNotEmpty) m.planName,
              if (hasPhone) m.phone,
            ].join('  \u00B7  '),
            below: Text(
              renewalStatus(m.expiryDate, DateTime.now()),
              style: AppText.detail.copyWith(color: color, fontWeight: FontWeight.w700),
            ),
            trailing: PopupMenuButton<String>(
              tooltip: 'More',
              color: Colors.white,
              icon: const Icon(Icons.more_vert_rounded,
                  color: AppColors.textSecondary, size: 20),
              onSelected: (v) {
                if (v == 'call') _call(m.phone);
                if (v == 'delete') _openDeleteSheet(m.id);
              },
              itemBuilder: (_) => [
                if (hasPhone)
                  const PopupMenuItem(
                    value: 'call',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.call_outlined),
                      title: Text('Call', style: AppText.body),
                    ),
                  ),
                PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                    title: Text('Delete member',
                        style: AppText.body.copyWith(color: AppColors.error)),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.divider),
          Padding(
            padding: const EdgeInsets.all(AppGap.m),
            child: Row(
              children: [
                if (hasPhone) ...[
                  Expanded(
                    child: SmallButton(
                      'Remind',
                      icon: const FaIcon(FontAwesomeIcons.whatsapp,
                          size: 16, color: AppColors.whatsapp),
                      onPressed: () => _remind(m),
                    ),
                  ),
                  const SizedBox(width: AppGap.s),
                ],
                Expanded(
                  child: AppButton('Renew',
                      wide: false,
                      onPressed: () => _openRenewOrRejoinSheet(m, allowRejoin: expired)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

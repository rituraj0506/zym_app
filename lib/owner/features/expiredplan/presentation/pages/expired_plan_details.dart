import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../../theme/app_colors.dart';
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

  static const _amber = Color(0xFFD97706);
  static const _red = Color(0xFFDC2626);
  static const _whatsapp = Color(0xFF25D366);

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
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: Navigator.of(context).canPop() ? 0 : 18,
        title: const Text(
          'Renewals',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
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
            body = _message(
              icon: Icons.cloud_off_rounded,
              title: 'Could not load renewals',
              text: _clean(state.message),
              action: () => cubit.fetchAll(),
            );
          } else if (!hasData) {
            body = _loading();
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
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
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
                            if (_scrollController.hasClients)
                              _scrollController.jumpTo(0);
                            setState(() => selectedTab = i);
                          },
                        ),
                        const SizedBox(height: 10),
                        Text(
                          selectedTab == 0
                              ? 'Plans ending in the next 7 days. Remind them before the last day.'
                              : 'Plans that have ended. Renew to continue, or rejoin to start fresh from today.',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: RefreshIndicator(
                      color: AppColors.primary,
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
      return LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: c.maxHeight,
            child: _message(
              icon: selectedTab == 0
                  ? Icons.event_available_outlined
                  : Icons.verified_outlined,
              title: selectedTab == 0
                  ? 'No plans ending soon'
                  : 'No expired plans',
              text: selectedTab == 0
                  ? 'Nobody\'s plan ends in the next 7 days.'
                  : 'Every member has a running plan.',
            ),
          ),
        ),
      );
    }
    return ListView.separated(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 32),
      itemCount: members.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) => _card(members[i]),
    );
  }

  Widget _card(RenewalMember m) {
    final expired = selectedTab == 1;
    final status = renewalStatus(m.expiryDate, DateTime.now());
    final color = expired ? _red : _amber;
    final hasPhone = m.phone.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: .7)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 4, 10),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AppColors.primaryLight,
                  child: Text(
                    _initials(m.name.isEmpty ? 'Member' : m.name),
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
                        m.name.isEmpty ? 'Member' : m.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (m.planName.isNotEmpty) m.planName,
                          if (hasPhone) m.phone,
                        ].join('  \u00B7  '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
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
                          title: Text('Call'),
                        ),
                      ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.delete_outline_rounded,
                          color: _red,
                        ),
                        title: Text(
                          'Delete member',
                          style: TextStyle(color: _red),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.divider),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
            child: Row(
              children: [
                Container(
                  height: 8,
                  width: 8,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    status,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ),
                if (hasPhone)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: OutlinedButton.icon(
                      onPressed: () => _remind(m),
                      icon: const FaIcon(
                        FontAwesomeIcons.whatsapp,
                        size: 15,
                        color: _whatsapp,
                      ),
                      label: const Text(
                        'Remind',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        side: const BorderSide(color: AppColors.border),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                FilledButton(
                  onPressed: () =>
                      _openRenewOrRejoinSheet(m, allowRejoin: expired),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'Renew',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- states

  Widget _loading() {
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 32),
      itemCount: 6,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, _) => Shimmer.fromColors(
        baseColor: const Color(0xFFE9EAF0),
        highlightColor: const Color(0xFFF6F7FA),
        child: Container(
          height: 112,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  Widget _message({
    required IconData icon,
    required String title,
    required String text,
    VoidCallback? action,
  }) {
    final content = Center(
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
            if (action != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(onPressed: action, child: const Text('Retry')),
            ],
          ],
        ),
      ),
    );
    if (action == null) return content;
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

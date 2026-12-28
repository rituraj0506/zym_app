import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:zymmanagement/owner/dashboard_screen.dart';
import 'package:zymmanagement/owner/features/attendance/presentation/pages/attendance_details_page.dart';
import 'package:zymmanagement/owner/features/member/presentation/pages/member_details_page.dart';
import 'package:zymmanagement/owner/features/attendance/presentation/widgets/attendance_source_badge.dart';
import 'package:zymmanagement/owner/features/expiredplan/presentation/pages/expired_plan_details.dart';
import 'package:zymmanagement/owner/features/fee/presentation/pages/transaction_details_page.dart';
import 'package:zymmanagement/owner/features/member/presentation/pages/add_member_page.dart';
import 'package:zymmanagement/owner/features/sendnotification/presentation/pages/send_notification_page.dart';
import 'package:zymmanagement/owner/models/owner_dashboard_response.dart';
import 'package:zymmanagement/widgets/ui.dart';
import '../../../plan/presentation/pages/plan_details_page.dart';
import '../../../profile/presentation/pages/create_gym_profile_page.dart';
import '../../../profile/presentation/pages/profile_page.dart';
import '../cubit/owner_dashboard_cubit.dart';
import '../cubit/owner_dashboard_state.dart';

/// Owner home: today at a glance, member health, money, members whose plan
/// ends soon and the latest check-ins. Everything comes from the one
/// dashboard API call.
class OwnerDashboardPage extends StatefulWidget {
  const OwnerDashboardPage({super.key});

  @override
  State<OwnerDashboardPage> createState() => _OwnerDashboardPageState();
}

class _OwnerDashboardPageState extends State<OwnerDashboardPage> {
  final _money = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '\u20B9',
    decimalDigits: 0,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<OwnerDashboardCubit>().initializeDashboard();
    });
  }

  /// Opens a page; on return the numbers are reloaded, since a renewal,
  /// a new member or a payment there changes them.
  Future<void> _push(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (mounted) context.read<OwnerDashboardCubit>().refreshQuietly();
  }

  /// Bottom tab when inside the owner shell, otherwise a pushed page.
  void _openTab(int index, Widget fallback) {
    if (!DashboardScreen.switchTab(context, index)) _push(fallback);
  }

  Future<void> _refresh() =>
      context.read<OwnerDashboardCubit>().getDashboardData();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<OwnerDashboardCubit, OwnerDashboardState>(
      builder: (context, state) {
        if (state is OwnerDashboardError) {
          return Scaffold(
            body: SafeArea(
              child: ErrorView(state.message,
                  title: 'Could not load the dashboard', onRetry: _refresh),
            ),
          );
        }
        if (state is! OwnerDashboardLoaded) {
          return const Scaffold(
            body: SafeArea(child: LoadingList(first: 130, top: 80)),
          );
        }

        final data = state.dashboardData.data;
        final stats = data?.stats;
        const gap = SizedBox(height: AppGap.m);
        const small = SizedBox(height: AppGap.m);

        return Scaffold(
          body: SafeArea(
            child: RefreshIndicator(
              onRefresh: _refresh,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(AppGap.page, AppGap.l, AppGap.page, 60),
                    children: [
                      _header(data),
                      const SizedBox(height: AppGap.page),
                      if (!state.isGymSetupComplete) ...[
                        _setupCard(),
                        const SizedBox(height: AppGap.l),
                      ],
                      _todayCard(stats),
                      gap,
                      SectionTitle('Members', detail: '${stats?.totalMembers ?? 0} total'),
                      _memberTiles(stats),
                      small,
                      _quickActions(),
                      gap,
                      SectionTitle(
                        'Plans ending soon',
                        action: (stats?.expiringSoon ?? 0) > 0 ? 'See all' : null,
                        onAction: () => _push(const ExpiredMemberDetails()),
                      ),
                      _endingSoon(data?.expiringMembers ?? const []),
                      gap,
                      SectionTitle(
                        'Recent check-ins',
                        action: 'See all',
                        onAction: () => _openTab(2, const AttendanceDetailsPage()),
                      ),
                      _recentCheckIns(data?.recentCheckIns ?? const []),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------- header

  Widget _header(OwnerDashboardData? data) {
    final owner = data?.owner?.name?.trim() ?? '';
    final gym = data?.gym?.gymName?.trim() ?? '';
    final name = gym.isNotEmpty ? gym : (owner.isNotEmpty ? owner : 'Owner');

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(DateFormat('EEEE, d MMMM').format(DateTime.now()), style: AppText.detail),
              Semantics(
                header: true,
                child: Text(name,
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title),
              ),
              if (gym.isEmpty) const Text('Gym not set up yet', style: AppText.detail),
            ],
          ),
        ),
        const SizedBox(width: AppGap.m),
        Tooltip(
          message: 'Profile',
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => _openTab(3, const ProfilePage()),
            child: InitialsAvatar(name, photo: data?.gym?.gymImage, size: 48),
          ),
        ),
      ],
    );
  }

  Widget _setupCard() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Set up your gym', style: AppText.section),
          const SizedBox(height: AppGap.xs),
          const Text('Add your gym details to start adding members and plans.',
              style: AppText.detail),
          const SizedBox(height: AppGap.l),
          AppButton('Complete setup',
              icon: Icons.storefront_rounded,
              // Not awaited by the button: the page stays open for a while.
              onPressed: () {
                _push(const CreateGymProfilePage());
              }),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- today

  Widget _todayCard(StatsModel? stats) {
    final white = AppText.body.copyWith(color: Colors.white);
    // Shrinks instead of wrapping, so a large amount doesn't change the card.
    Widget line(String text) => FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text, maxLines: 1, style: white),
        );

    return MainCard(
      onTap: () => _openTab(2, const AttendanceDetailsPage()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Inside the gym now', style: white),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${stats?.presentInsideGym ?? 0}',
                  style: AppText.hero.copyWith(color: Colors.white)),
              const SizedBox(width: AppGap.l),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    line('${stats?.checkInsToday ?? 0} check-ins today'),
                    line('${_money.format(stats?.todayCollection ?? 0)} collected today'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- members

  Widget _memberTiles(StatsModel? stats) {
    return LayoutBuilder(
      builder: (context, place) => TileGrid(
        perRow: place.maxWidth >= 600 ? 4 : 2,
        children: [
          NumberTile(
            value: '${stats?.activeMembers ?? 0}',
            label: 'Active members',
            onTap: () => _openTab(1, const MemberDetailsPage()),
          ),
          NumberTile(
            value: _money.format(stats?.monthCollection ?? 0),
            label: 'Collected this month',
            onTap: () => _push(const TransactionDetailsPage()),
          ),
          NumberTile(
            value: '${stats?.expiringSoon ?? 0}',
            label: 'Ending in 7 days',
            color: AppColors.warning,
            onTap: () => _push(const ExpiredMemberDetails()),
          ),
          NumberTile(
            value: '${stats?.expiredPlans ?? 0}',
            label: 'Expired',
            color: AppColors.error,
            onTap: () => _push(const ExpiredMemberDetails(initialTab: 1)),
          ),
        ],
      ),
    );
  }

  Widget _quickActions() {
    return TileGrid(
      perRow: 3,
      children: [
        _QuickAction('Add member', Icons.person_add_alt_1_outlined,
            main: true, onTap: () => _push(const AddMemberPage())),
        _QuickAction('Plans', Icons.list_alt_rounded,
            onTap: () => _push(const PlanDetailsPage())),
        _QuickAction('Send notice', Icons.campaign_outlined,
            onTap: () => _push(const SendNotificationPage())),
      ],
    );
  }

  // ---------------------------------------------------------------- lists

  String _endsLabel(DateTime? expiry) {
    if (expiry == null) return '';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(expiry.year, expiry.month, expiry.day);
    final days = day.difference(today).inDays;
    if (days <= 0) return 'Ends today';
    if (days == 1) return 'Ends tomorrow';
    return 'Ends in $days days';
  }

  Widget _endingSoon(List<DashboardMember> members) {
    if (members.isEmpty) {
      return const _NothingCard(
          Icons.verified_outlined, 'No plans ending in the next 7 days.');
    }
    return _RowsCard([
      for (final m in members)
        AppListRow(
          leading: InitialsAvatar(_nameOf(m.name), photo: m.profilePhoto),
          title: _nameOf(m.name),
          detail: _endsLabel(m.expiryDate),
          detailColor: AppColors.warning,
          trailing: AppButton.soft('Renew', onPressed: () {
            _push(const ExpiredMemberDetails());
          }),
        ),
    ]);
  }

  Widget _recentCheckIns(List<DashboardCheckIn> checkIns) {
    if (checkIns.isEmpty) {
      return const _NothingCard(Icons.login_rounded, 'No check-ins yet today.');
    }
    final time = DateFormat('h:mm a');
    return _RowsCard([
      for (final c in checkIns)
        AppListRow(
          leading: InitialsAvatar(_nameOf(c.name), photo: c.profilePhoto),
          title: _nameOf(c.name),
          detail: [
            if (c.checkInTime != null) 'In ${time.format(c.checkInTime!)}',
            if (c.checkOutTime != null) 'Out ${time.format(c.checkOutTime!)}',
          ].join('  \u00B7  '),
          below: AttendanceSourceBadge.isNeeded(source: c.source)
              ? AttendanceSourceBadge(source: c.source)
              : null,
          trailing: c.checkOutTime == null
              ? const StatusLabel('Inside', Status.good)
              : const StatusLabel('Left', Status.neutral),
        ),
    ]);
  }

  String _nameOf(String? name) => (name ?? '').trim().isEmpty ? 'Member' : name!.trim();
}

// ------------------------------------------------------------------ widgets

/// Rows in one card with a line between them.
class _RowsCard extends StatelessWidget {
  final List<Widget> rows;
  const _RowsCard(this.rows);

  @override
  Widget build(BuildContext context) => AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final (i, row) in rows.indexed) ...[
              if (i > 0) const Divider(height: 1, color: AppColors.border),
              row,
            ],
          ],
        ),
      );
}

class _NothingCard extends StatelessWidget {
  final IconData icon;
  final String text;
  const _NothingCard(this.icon, this.text);

  @override
  Widget build(BuildContext context) => AppCard(
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.hint),
            const SizedBox(width: AppGap.m),
            Expanded(child: Text(text, style: AppText.detail)),
          ],
        ),
      );
}

class _QuickAction extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool main;
  final VoidCallback onTap;

  const _QuickAction(this.label, this.icon, {required this.onTap, this.main = false});

  @override
  Widget build(BuildContext context) {
    final color = main ? Colors.white : AppColors.primaryDark;
    return Material(
      color: main ? AppColors.textPrimary : AppColors.primaryLight,
      borderRadius: BorderRadius.circular(AppRadius.card),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppGap.s, vertical: 14),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color),
              const SizedBox(height: AppGap.xs),
              Text(label,
                  textAlign: TextAlign.center,
                  style: AppText.detail.copyWith(color: color, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

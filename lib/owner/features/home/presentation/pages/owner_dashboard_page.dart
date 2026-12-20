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
import 'package:zymmanagement/theme/app_colors.dart';
import '../../../plan/presentation/pages/add_plan__page.dart';
import '../../../plan/presentation/pages/plan_details_page.dart';
import '../../../profile/presentation/pages/create_gym_profile_page.dart';
import '../../../profile/presentation/pages/profile_page.dart';
import '../cubit/owner_dashboard_cubit.dart';
import '../cubit/owner_dashboard_state.dart';
import 'package:zymmanagement/utils/photo_config.dart'; // PHOTO: off for now

/// Owner home: today at a glance, member health, money, members whose plan
/// ends soon and the latest check-ins. Everything comes from the one
/// dashboard API call.
class OwnerDashboardPage extends StatefulWidget {
  const OwnerDashboardPage({super.key});

  @override
  State<OwnerDashboardPage> createState() => _OwnerDashboardPageState();
}

class _OwnerDashboardPageState extends State<OwnerDashboardPage> {
  static const _green = Color(0xFF16A34A);
  static const _amber = Color(0xFFD97706);
  static const _red = Color(0xFFDC2626);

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
            backgroundColor: AppColors.background,
            body: _ErrorView(message: state.message, onRetry: _refresh),
          );
        }

        if (state is! OwnerDashboardLoaded) {
          return const Scaffold(
            backgroundColor: AppColors.background,
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final data = state.dashboardData.data;
        final stats = data?.stats;

        return Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            child: RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _refresh,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 110),
                    children: [
                      _header(data),
                      const SizedBox(height: 20),
                      if (!state.isGymSetupComplete) ...[
                        _setupCard(),
                        const SizedBox(height: 20),
                      ],
                      _todayCard(stats),
                      const SizedBox(height: 24),
                      _sectionTitle(
                        'Members',
                        trailing: '${stats?.totalMembers ?? 0} total',
                      ),
                      const SizedBox(height: 12),
                      _memberTiles(stats),
                      const SizedBox(height: 24),
                      _sectionTitle('Quick actions'),
                      const SizedBox(height: 12),
                      _quickActions(),
                      const SizedBox(height: 24),
                      _sectionTitle(
                        'Plans ending soon',
                        action: (stats?.expiringSoon ?? 0) > 0
                            ? 'See all'
                            : null,
                        onAction: () => _push(const ExpiredMemberDetails()),
                      ),
                      const SizedBox(height: 12),
                      _endingSoon(data?.expiringMembers ?? const []),
                      const SizedBox(height: 24),
                      _sectionTitle(
                        'Recent check-ins',
                        action: 'See all',
                        onAction: () =>
                            _openTab(2, const AttendanceDetailsPage()),
                      ),
                      const SizedBox(height: 12),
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

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Widget _header(OwnerDashboardData? data) {
    final owner = data?.owner?.name?.trim();
    final gymName = data?.gym?.gymName?.trim();
    final image = data?.gym?.gymImage ?? '';
    final hasImage = showPhoto(image);

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _greeting(),
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                (owner == null || owner.isEmpty) ? 'Owner' : owner,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(
                    Icons.storefront_outlined,
                    size: 15,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      (gymName == null || gymName.isEmpty)
                          ? 'Gym not set up yet'
                          : gymName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Tooltip(
          message: 'Profile',
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => _openTab(3, const ProfilePage()),
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.border),
              ),
              child: CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.primaryLight,
                backgroundImage: hasImage
                    ? NetworkImage(image.replaceAll('127.0.0.1', '10.0.2.2'))
                    : null,
                onBackgroundImageError: hasImage ? (_, _) {} : null,
                child: hasImage
                    ? null
                    : Text(
                        _initials(gymName ?? owner ?? ''),
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _setupCard() {
    return _Panel(
      padding: const EdgeInsets.all(18),
      border: Border.all(color: AppColors.primary.withValues(alpha: .35)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _IconBox(
                icon: Icons.storefront_rounded,
                color: AppColors.primary,
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Set up your gym',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Add your gym details to start adding members and plans.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => _push(const CreateGymProfilePage()),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Complete setup',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- today

  Widget _todayCard(StatsModel? stats) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _openTab(2, const AttendanceDetailsPage()),
        child: Ink(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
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
              Row(
                children: [
                  const Text(
                    'Today',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    DateFormat('EEE, d MMM').format(DateTime.now()),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: .85),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              IntrinsicHeight(
                child: Row(
                  children: [
                    _todayFigure(
                      '${stats?.presentInsideGym ?? 0}',
                      'Inside now',
                    ),
                    _todayDivider(),
                    _todayFigure('${stats?.checkInsToday ?? 0}', 'Check-ins'),
                    _todayDivider(),
                    _todayFigure(
                      _money.format(stats?.todayCollection ?? 0),
                      'Collected',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _todayFigure(String value, String label) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: .85),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _todayDivider() => Container(
    width: 1,
    margin: const EdgeInsets.symmetric(horizontal: 14),
    color: Colors.white.withValues(alpha: .25),
  );

  // ---------------------------------------------------------------- members

  Widget _memberTiles(StatsModel? stats) {
    final tiles = [
      _StatTile(
        icon: Icons.check_circle_outline_rounded,
        color: _green,
        label: 'Active',
        value: '${stats?.activeMembers ?? 0}',
        onTap: () => _openTab(1, const MemberDetailsPage()),
      ),
      _StatTile(
        icon: Icons.schedule_rounded,
        color: _amber,
        label: 'Ending in 7 days',
        value: '${stats?.expiringSoon ?? 0}',
        onTap: () => _push(const ExpiredMemberDetails()),
      ),
      _StatTile(
        icon: Icons.event_busy_outlined,
        color: _red,
        label: 'Expired',
        value: '${stats?.expiredPlans ?? 0}',
        onTap: () => _push(const ExpiredMemberDetails(initialTab: 1)),
      ),
      _StatTile(
        icon: Icons.account_balance_wallet_outlined,
        color: AppColors.primary,
        label: 'Collected this month',
        value: _money.format(stats?.monthCollection ?? 0),
        onTap: () => _push(const TransactionDetailsPage()),
      ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        final columns = c.maxWidth >= 600 ? 4 : 2;
        const gap = 12.0;
        final w = (c.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [for (final t in tiles) SizedBox(width: w, child: t)],
        );
      },
    );
  }

  Widget _quickActions() {
    final actions = [
      (
        'Add member',
        Icons.person_add_alt_1_outlined,
        () => _push(const AddMemberPage()),
      ),
      ('Add plan', Icons.add_card_outlined, () => _push(const AddPlanPage())),
      ('Plans', Icons.list_alt_rounded, () => _push(const PlanDetailsPage())),
      (
        'Send notice',
        Icons.campaign_outlined,
        () => _push(const SendNotificationPage()),
      ),
    ];

    return _Panel(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
      child: Row(
        children: [
          for (final (label, icon, onTap) in actions)
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      _IconBox(icon: icon, color: AppColors.primary),
                      const SizedBox(height: 8),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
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
      return const _EmptyPanel(
        icon: Icons.verified_outlined,
        text: 'No plans ending in the next 7 days.',
      );
    }

    return _Panel(
      child: Column(
        children: [
          for (var i = 0; i < members.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.divider),
            _row(
              name: members[i].name,
              photo: members[i].profilePhoto,
              subtitle: Text(
                _endsLabel(members[i].expiryDate),
                style: const TextStyle(fontSize: 12, color: _amber),
              ),
              trailing: TextButton(
                onPressed: () => _push(const ExpiredMemberDetails()),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text(
                  'Renew',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _recentCheckIns(List<DashboardCheckIn> checkIns) {
    if (checkIns.isEmpty) {
      return const _EmptyPanel(
        icon: Icons.login_rounded,
        text: 'No check-ins yet today.',
      );
    }

    final time = DateFormat('h:mm a');
    return _Panel(
      child: Column(
        children: [
          for (var i = 0; i < checkIns.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.divider),
            Builder(
              builder: (_) {
                final c = checkIns[i];
                final inside = c.checkOutTime == null;
                final when = c.checkInTime == null
                    ? ''
                    : 'In ${time.format(c.checkInTime!)}'
                          '${inside ? '' : '  \u00B7  Out ${time.format(c.checkOutTime!)}'}';
                return _row(
                  name: c.name,
                  photo: c.profilePhoto,
                  badge: AttendanceSourceBadge(source: c.source),
                  subtitle: Text(
                    when,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  trailing: _Pill(
                    text: inside ? 'Inside' : 'Left',
                    color: inside ? _green : AppColors.textSecondary,
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _row({
    required String? name,
    required String? photo,
    required Widget subtitle,
    required Widget trailing,
    Widget? badge,
  }) {
    final hasPhoto = showPhoto(photo);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 19,
            backgroundColor: AppColors.primaryLight,
            backgroundImage: hasPhoto
                ? NetworkImage(photo!.replaceAll('127.0.0.1', '10.0.2.2'))
                : null,
            onBackgroundImageError: hasPhoto ? (_, _) {} : null,
            child: hasPhoto
                ? null
                : Text(
                    _initials(name ?? ''),
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        (name ?? '').trim().isEmpty ? 'Member' : name!.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    ?badge,
                  ],
                ),
                const SizedBox(height: 2),
                subtitle,
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing,
        ],
      ),
    );
  }

  Widget _sectionTitle(
    String title, {
    String? trailing,
    String? action,
    VoidCallback? onAction,
  }) {
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                Text(
                  trailing,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        if (action != null)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onAction,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Text(
                action,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
      ],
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
  final first = parts.first[0];
  final second = parts.length > 1 ? parts[1][0] : '';
  return (first + second).toUpperCase();
}

// ------------------------------------------------------------------ widgets

class _Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final BoxBorder? border;

  const _Panel({required this.child, this.padding, this.border});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border:
            border ?? Border.all(color: AppColors.border.withValues(alpha: .7)),
      ),
      child: child,
    );
  }
}

class _IconBox extends StatelessWidget {
  final IconData icon;
  final Color color;

  const _IconBox({required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      width: 40,
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: color, size: 21),
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final VoidCallback onTap;

  const _StatTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border.withValues(alpha: .7)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _IconBox(icon: icon, color: color),
                  const Spacer(),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: AppColors.hint,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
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
}

class _Pill extends StatelessWidget {
  final String text;
  final Color color;

  const _Pill({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _EmptyPanel extends StatelessWidget {
  final IconData icon;
  final String text;

  const _EmptyPanel({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return _Panel(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.hint),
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
}

class _ErrorView extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 48,
              color: AppColors.hint,
            ),
            const SizedBox(height: 14),
            const Text(
              'Could not load the dashboard',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: onRetry,
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

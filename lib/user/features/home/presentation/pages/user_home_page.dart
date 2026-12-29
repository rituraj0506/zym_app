import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';

import '../../../../../utils/support_helper.dart';
import '../../../../../widgets/ui.dart';
import '../../../../api_service/fcm_service.dart';
import '../../../../model/user_dashboard_response.dart';
import '../../../gyms/member_screens.dart';
import '../../../notification/presentation/cubit/user_notification_cubit.dart';
import '../../../notification/presentation/cubit/user_notification_state.dart';
import '../../../notification/presentation/pages/user_notifications_page.dart';
import '../../../selfscan/presentation/pages/self_scan_page.dart';
import '../cubit/user_dashboard_cubit.dart';
import '../cubit/user_dashboard_state.dart';
import '../widgets/milestone_badge.dart';
import '../widgets/month_calendar.dart';
import '../widgets/weekly_goal_sheet.dart';
import 'visits_page.dart';

/// From this many days before the end, Home offers to message the gym.
const _endingDays = 7;

class UserHomePage extends StatefulWidget {
  /// The clock; tests set their own.
  final DateTime Function() now;
  const UserHomePage({super.key, this.now = DateTime.now});

  @override
  State<UserHomePage> createState() => _UserHomePageState();
}

class _UserHomePageState extends State<UserHomePage> with WidgetsBindingObserver {
  late final _dashboard = context.read<UserDashboardCubit>();
  late final _notifications = context.read<UserNotificationCubit>();

  // One object, so [dispose] can tell it from the one of a newer Home.
  late final _onMessage = _refresh;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _dashboard.fetchUserDashboard();
    _notifications.fetchNotifications();
    FCMService.onNotificationReceived = _onMessage;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // After choosing another gym the new Home starts before this one ends.
    if (identical(FCMService.onNotificationReceived, _onMessage)) {
      FCMService.onNotificationReceived = null;
    }
    super.dispose();
  }

  /// Left open since yesterday: today's card and the calendar are out of date.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final data = _dashboard.userDashboardResponse?.data;
    if (state == AppLifecycleState.resumed && data != null && !_isFromToday(data)) _refresh();
  }

  Future<void> _refresh() async {
    await Future.wait([
      _dashboard.fetchUserDashboard(forceRefresh: true),
      _notifications.fetchNotifications(isRefresh: true),
    ]);
  }

  /// What was saved on the phone can be from another day. The gym's day is India's.
  bool _isFromToday(MemberDetailsData data) =>
      data.today == null ||
      data.today ==
          DateFormat('yyyy-MM-dd')
              .format(widget.now().toUtc().add(const Duration(hours: 5, minutes: 30)));

  Future<void> _scan() async {
    final marked = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => const SelfScanPage()));
    if (marked == true && mounted) refreshAfterScan(context).ignore();
  }

  Future<void> _changeGoal(int goal) async {
    if (!await showWeeklyGoalSheet(context, goal) || !mounted) return;
    showAppMessage(context, 'Weekly goal saved');
    _dashboard.fetchUserDashboard(forceRefresh: true).ignore();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: BlocBuilder<UserDashboardCubit, UserDashboardState>(
          builder: (context, state) => switch (state) {
            UserDashboardLoaded() => _page(state.userDashboardData.data),
            UserDashboardError() => ErrorView(
                state.message, title: "Couldn't load your home page", onRetry: _refresh),
            _ => const LoadingList(first: 170, rows: 4, rowHeight: 120, top: 80),
          },
        ),
      ),
    );
  }

  Widget _page(MemberDetailsData? data) {
    final visits = data?.visits;
    final today = DateTime.tryParse(data?.today ?? '');
    final daysLeft = data?.plan?.daysLeft;
    final ending = daysLeft != null && daysLeft <= _endingDays;
    final plan = data?.plan == null ? null : _PlanCard(data!, ending: ending);
    final fresh = data != null && _isFromToday(data);

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        // Room under the last card for the round scan button
        padding: const EdgeInsets.fromLTRB(AppGap.page, AppGap.l, AppGap.page, 48),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PageHeader(
                    'Hello${_firstName(data?.member?.name)}',
                    detail: data?.gym?.gymName ?? '',
                    actions: const [_Bell()],
                  ),
                  const SizedBox(height: AppGap.l),
                  _TodayCard(fresh ? data.todayAttendance : null, onScan: _scan),
                  // A plan that ends comes before the rest.
                  if (plan != null && ending) ...[const SizedBox(height: AppGap.m), plan],
                  if (visits != null) ...[
                    const SizedBox(height: AppGap.m),
                    _WeekCard(visits, onChange: () => _changeGoal(visits.weeklyGoal)),
                  ],
                  if (plan != null && !ending) ...[const SizedBox(height: AppGap.m), plan],
                  if (visits != null && today != null) ...[
                    const SizedBox(height: AppGap.s),
                    _month(visits, today),
                  ],
                  if (visits != null) ...[
                    const SizedBox(height: AppGap.s),
                    const SectionTitle('Badges'),
                    _BadgesCard(visits),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _month(Visits visits, DateTime today) {
    void open() => Navigator.push(
        context, MaterialPageRoute<void>(builder: (_) => VisitsPage(today: today)));
    final days = {for (final d in visits.daysThisMonth) DateTime.parse(d).day};
    return Column(
      children: [
        SectionTitle(DateFormat('MMMM').format(today),
            detail: _visits(days.length), action: 'All visits', onAction: open),
        AppCard(
          onTap: open,
          child: MonthCalendar(month: today, visited: days, today: today),
        ),
      ],
    );
  }

  static String _firstName(String? name) {
    final first = (name ?? '').trim().split(RegExp(r'\s+')).first;
    return first.isEmpty ? '' : ', $first';
  }
}

String _visits(int n) => n == 1 ? '1 visit' : '$n visits';

class _Bell extends StatelessWidget {
  const _Bell();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<UserNotificationCubit, UserNotificationState>(
      builder: (context, state) {
        final cubit = context.read<UserNotificationCubit>();
        final unread = cubit.unreadCount;
        return IconButton.outlined(
          tooltip: unread == 0 ? 'Notifications' : 'Notifications, $unread new',
          style: IconButton.styleFrom(
            backgroundColor: AppColors.card,
            foregroundColor: AppColors.textPrimary,
            side: const BorderSide(color: AppColors.border),
            fixedSize: const Size.square(48),
          ),
          onPressed: () async {
            await Navigator.push(context,
                MaterialPageRoute<void>(builder: (_) => const UserNotificationsPage()));
            await cubit.fetchNotifications(isRefresh: true);
          },
          icon: Badge(
            isLabelVisible: unread > 0,
            backgroundColor: AppColors.error,
            label: Text(unread > 9 ? '9+' : '$unread', textScaler: TextScaler.noScaling),
            child: const Icon(Icons.notifications_none_rounded),
          ),
        );
      },
    );
  }
}

/// Today's visit and the scan that starts or ends it.
class _TodayCard extends StatelessWidget {
  final TodayAttendance? visit;
  final VoidCallback onScan;
  const _TodayCard(this.visit, {required this.onScan});

  static String? _time(String? iso) {
    final time = DateTime.tryParse(iso ?? '');
    return time == null ? null : DateFormat('h:mm a').format(time.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    final from = _time(visit?.checkInTime);
    final to = _time(visit?.checkOutTime);
    final isIn = visit?.checkedIn == true;
    final done = isIn && to != null;

    final (title, text) = !isIn
        ? ('Not checked in yet', 'Scan the QR at your gym when you arrive.')
        : done
            ? ('Done for today', from == null ? 'Out at $to' : 'In at $from, out at $to')
            : (from == null ? "You're in" : 'In since $from', 'Scan again when you leave.');

    return MainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.title.copyWith(color: Colors.white)),
                    const SizedBox(height: AppGap.xs),
                    Text(text, style: AppText.detail.copyWith(color: Colors.white)),
                  ],
                ),
              ),
              if (isIn) ...[
                const SizedBox(width: AppGap.m),
                Icon(done ? Icons.check_circle_rounded : Icons.fitness_center_rounded,
                    color: Colors.white, size: 28),
              ],
            ],
          ),
          if (!done) ...[
            const SizedBox(height: AppGap.l),
            AppButton.soft(isIn ? 'Scan to check out' : 'Scan to check in',
                icon: Icons.qr_code_scanner_rounded, wide: true, onPressed: onScan),
          ],
        ],
      ),
    );
  }
}

/// This week against the member's own goal, and the weeks in a row it was reached.
class _WeekCard extends StatelessWidget {
  final Visits visits;
  final VoidCallback onChange;
  const _WeekCard(this.visits, {required this.onChange});

  @override
  Widget build(BuildContext context) {
    final left = visits.weeklyGoal - visits.thisWeek;
    final weeks = visits.weeksInARow;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(AppGap.l, AppGap.xs, AppGap.l, AppGap.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle('This week', action: 'Change goal', onAction: onChange),
          Text(
              left < 0
                  ? '${_visits(visits.thisWeek)}, goal ${visits.weeklyGoal}'
                  : '${visits.thisWeek} of ${_visits(visits.weeklyGoal)}',
              style: AppText.title),
          const SizedBox(height: AppGap.s),
          ExcludeSemantics(
            child: Row(
              children: [
                for (var i = 0; i < visits.weeklyGoal; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: Container(
                      height: 8,
                      decoration: BoxDecoration(
                        color: i < visits.thisWeek ? AppColors.primary : AppColors.border,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
              left <= 0
                  ? 'Goal reached. Well done!'
                  : left == 1
                      ? 'Come once more this week to reach your goal.'
                      : 'Come $left more times this week to reach your goal.',
              style: AppText.detail),
          if (weeks > 1) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: StatusLabel('$weeks weeks in a row', Status.good,
                  icon: Icons.local_fire_department_rounded),
            ),
          ],
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final MemberDetailsData data;
  final bool ending;
  const _PlanCard(this.data, {required this.ending});

  @override
  Widget build(BuildContext context) {
    final plan = data.plan!;
    final days = plan.daysLeft;
    final ended = days != null && days < 0;
    final date =
        plan.expiryDate == null ? null : DateFormat('d MMM yyyy').format(plan.expiryDate!);

    final (title, status) = switch (days) {
      null => ('No end date', Status.neutral),
      < 0 => ('Your plan has ended', Status.bad),
      0 => ('Your plan ends today', Status.attention),
      1 => ('Plan ends tomorrow', Status.attention),
      <= _endingDays => ('Plan ends in $days days', Status.attention),
      _ => ('$days days left', Status.good),
    };
    final phone = data.gym?.phone ?? '';

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Plan: ${plan.planName ?? 'Membership'}', style: AppText.detail),
          const SizedBox(height: 2),
          Text(title,
              style: AppText.section.copyWith(color: ending ? status.color : null)),
          if (date != null)
            Text(ended ? 'It ended on $date.' : 'Valid till $date', style: AppText.detail),
          if (data.member?.memberStatus == 'inactive') ...[
            const SizedBox(height: AppGap.s),
            const Align(
                alignment: Alignment.centerLeft, child: StatusLabel('Inactive', Status.neutral)),
          ],
          if (ending && phone.isNotEmpty) ...[
            const SizedBox(height: AppGap.m),
            AppButton.soft('Message gym',
                wide: true,
                iconWidget: const FaIcon(FontAwesomeIcons.whatsapp,
                    size: 20, color: AppColors.primaryDark),
                onPressed: () =>
                    SupportHelper.openWhatsApp(message: renewMessage(data), phone: phone)),
          ],
        ],
      ),
    );
  }
}

/// The text of "Message gym", ready to send.
String renewMessage(MemberDetailsData data) {
  final plan = data.plan;
  final ended = (plan?.daysLeft ?? 0) < 0;
  final date = plan?.expiryDate == null
      ? ''
      : ' on ${DateFormat('d MMM yyyy').format(plan!.expiryDate!)}';
  return 'Hi ${data.gym?.gymName ?? ''}, this is ${data.member?.name ?? 'a member'} '
      '(${data.member?.mobNo ?? ''}). My plan ${ended ? 'ended' : 'ends'}$date. '
      'I would like to renew it.';
}

class _BadgesCard extends StatelessWidget {
  final Visits visits;
  const _BadgesCard(this.visits);

  @override
  Widget build(BuildContext context) {
    final next = visits.nextMilestone;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final m in milestones) MilestoneBadge(m, earned: visits.total >= m),
            ],
          ),
          const SizedBox(height: AppGap.m),
          Text(
              next == null
                  ? '${_visits(visits.total)} so far. You have every badge!'
                  : '${_visits(visits.total)} so far, '
                      '${next - visits.total} more for the next badge.',
              style: AppText.detail),
        ],
      ),
    );
  }
}

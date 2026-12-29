import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../../widgets/ui.dart';
import '../../../../api_service/fcm_service.dart';
import '../../../../model/user_notification_response.dart';
import '../cubit/user_notification_cubit.dart';
import '../cubit/user_notification_state.dart';

/// The gym's messages to this member, newest first.
class UserNotificationsPage extends StatefulWidget {
  const UserNotificationsPage({super.key});

  @override
  State<UserNotificationsPage> createState() => _UserNotificationsPageState();
}

class _UserNotificationsPageState extends State<UserNotificationsPage>
    with WidgetsBindingObserver {
  late final _cubit = context.read<UserNotificationCubit>();
  bool _allowed = true;
  bool _notNow = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _cubit.fetchNotifications();
    _checkPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back from the phone's settings
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkPermission();
  }

  Future<void> _checkPermission() async {
    try {
      final status = await Permission.notification.status;
      if (!mounted) return;
      setState(() => _allowed = status.isGranted);
      if (status.isGranted) FCMService.initialize().ignore();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<UserNotificationCubit, UserNotificationState>(
      builder: (context, state) => Scaffold(
        appBar: AppBar(
          title: const Text('Notifications'),
          actions: [
            if (state is UserNotificationLoaded && state.unreadCount > 0)
              TextButton(
                  onPressed: () => _cubit.markAllAsRead(), child: const Text('Mark all read')),
            const SizedBox(width: AppGap.s),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: switch (state) {
                UserNotificationLoaded(notifications: []) => Column(children: [
                    _permission(),
                    const Expanded(
                      child: EmptyView(
                          icon: Icons.notifications_none_rounded,
                          title: 'No notifications yet',
                          text: 'Messages from your gym will be here.'),
                    ),
                  ]),
                UserNotificationLoaded() => _list(state.notifications),
                UserNotificationError() => ErrorView(state.message,
                    title: "Couldn't load your notifications",
                    onRetry: () => _cubit.fetchNotifications()),
                _ => const LoadingList(rows: 5, rowHeight: 110, top: AppGap.s),
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _permission() {
    if (_allowed || _notNow) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppGap.m),
      child: AppNote(
        'Turn them on to hear about your plan and news from your gym.',
        title: 'Notifications are off',
        status: Status.attention,
        icon: Icons.notifications_off_outlined,
        action: Wrap(
          spacing: AppGap.s,
          children: [
            AppButton.soft('Open settings', onPressed: () {
              openAppSettings();
            }),
            TextButton(
                onPressed: () => setState(() => _notNow = true), child: const Text('Not now')),
          ],
        ),
      ),
    );
  }

  Widget _list(List<UserNotificationItem> items) => RefreshIndicator(
        onRefresh: () => _cubit.fetchNotifications(isRefresh: true),
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(AppGap.page, AppGap.s, AppGap.page, AppGap.xl),
          itemCount: items.length + 1,
          itemBuilder: (_, i) => i == 0
              ? _permission()
              : Padding(
                  padding: const EdgeInsets.only(bottom: AppGap.m), child: _card(items[i - 1])),
        ),
      );

  Widget _card(UserNotificationItem item) {
    final unread = !item.isRead;
    return AppCard(
      onTap: unread ? () => _cubit.markAsRead(item.id) : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(_icon(item), size: 24, color: unread ? AppColors.primary : AppColors.hint),
          const SizedBox(width: AppGap.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title,
                    style: AppText.bodyBold
                        .copyWith(fontWeight: unread ? FontWeight.w800 : FontWeight.w600)),
                const SizedBox(height: 2),
                Text(item.message,
                    style: AppText.detail
                        .copyWith(color: unread ? AppColors.textPrimary : null)),
                const SizedBox(height: AppGap.s),
                Text(
                  [
                    if (item.createdAt != null) notificationTime(item.createdAt!, DateTime.now()),
                    if (item.gymName.isNotEmpty) item.gymName,
                  ].join(' \u00B7 '),
                  style: AppText.small,
                ),
              ],
            ),
          ),
          if (unread) ...[
            const SizedBox(width: AppGap.s),
            const StatusLabel('New', Status.good),
          ],
        ],
      ),
    );
  }

  static IconData _icon(UserNotificationItem item) {
    final text = '${item.title} ${item.message}'.toLowerCase();
    bool has(String a, String b) => text.contains(a) || text.contains(b);
    if (has('expir', 'renew')) return Icons.timer_outlined;
    if (has('close', 'holiday')) return Icons.event_busy_outlined;
    if (has('offer', 'discount')) return Icons.local_offer_outlined;
    if (text.contains('welcome')) return Icons.celebration_outlined;
    return Icons.campaign_outlined;
  }
}

/// "Just now", "5 min ago", "3 h ago", "Yesterday, 6:30 PM", "27 Nov 2026".
String notificationTime(DateTime at, DateTime now) {
  final time = at.toLocal(), today = now.toLocal();
  final ago = today.difference(time);
  if (ago.inMinutes < 1) return 'Just now';
  if (ago.inMinutes < 60) return '${ago.inMinutes} min ago';
  final days = DateTime.utc(today.year, today.month, today.day)
      .difference(DateTime.utc(time.year, time.month, time.day))
      .inDays;
  if (days == 0) return '${ago.inHours} h ago';
  if (days == 1) return 'Yesterday, ${DateFormat('h:mm a').format(time)}';
  return DateFormat('d MMM yyyy').format(time);
}

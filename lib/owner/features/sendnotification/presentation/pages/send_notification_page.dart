import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../../api_serves/send_notification_api_service.dart';
import '../../../../../network/app_error.dart';
import '../../../../../widgets/ui.dart';
import '../../../home/presentation/cubit/owner_dashboard_cubit.dart';
import '../../../home/presentation/cubit/owner_dashboard_state.dart';
import '../../../profile/presentation/cubit/gym_profile_cubit.dart';
import '../../../profile/presentation/cubit/gym_profile_state.dart';
import '../cubit/send_notification_cubit.dart';
import '../cubit/send_notification_state.dart';

/// Owner: writes a notice to the gym's members, and sees the ones already sent.
class SendNotificationPage extends StatefulWidget {
  const SendNotificationPage({super.key});

  @override
  State<SendNotificationPage> createState() => _SendNotificationPageState();
}

class _SendNotificationPageState extends State<SendNotificationPage>
    with SingleTickerProviderStateMixin {
  /// The server's name for each group, and ours.
  static const _audiences = [
    ('all', 'All members'),
    ('active', 'Active members'),
    ('expiringSoon', 'Ending in 7 days'),
    ('expired', 'Expired members'),
  ];

  static const _templates = [
    (
      'Expiry alert',
      'Membership Expiring Soon',
      'Your gym membership will expire in a few days. Renew now to enjoy uninterrupted gym access!',
    ),
    (
      'Renewal reminder',
      'Gym Renewal Reminder',
      'Gentle reminder to renew your gym membership. Reach out to the front desk for current offers.',
    ),
    (
      'Gym closed',
      'Gym Closed Notice',
      'Please note that the gym will remain closed today due to scheduled maintenance.',
    ),
    (
      'Special offer',
      'Exclusive Renewal Discount',
      'Renew your plan this week and get exclusive discount perks! Limited time only.',
    ),
  ];

  static const _historyLimit = 100;

  late final _tabs = TabController(length: 2, vsync: this)
    ..addListener(() => setState(() {})); // the button belongs to the first tab
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _message = TextEditingController();
  String _audience = 'all';
  bool _asking = false;

  List<OwnerNotificationHistoryItem>? _history;
  String? _historyError;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _title.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    try {
      final items = await SendNotificationApiService.getHistory(limit: _historyLimit);
      if (mounted) {
        setState(() {
          _history = items;
          _historyError = null;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _historyError = errorText(e));
      if (_history != null) showAppMessage(context, _historyError!, failed: true);
    }
  }

  static String _audienceName(String type) => switch (type) {
        'inactive' => 'Inactive members',
        'custom' => 'Selected members',
        _ => _audiences.firstWhere((a) => a.$1 == type, orElse: () => _audiences.first).$2,
      };

  String? get _gymName {
    final gym = context.read<GymProfileCubit>().state;
    if (gym is GymProfileDataSuccess) return gym.profile.data?.gymName;
    final home = context.read<OwnerDashboardCubit>().state;
    return home is OwnerDashboardLoaded ? home.dashboardData.data?.gym?.gymName : null;
  }

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    if (_asking || !validateAndShow(_formKey)) return;

    final title = _title.text.trim();
    final message = _message.text.trim();
    final audience = _audience;

    _asking = true;
    final yes = await confirmDialog(
      context,
      title: 'Send this notice?',
      text: 'To: ${_audienceName(audience)} of ${_gymName ?? 'your gym'}\n\n'
          '$title\n$message\n\n'
          'It goes out at once and can\'t be taken back.',
      yes: 'Send',
      no: 'Go back',
    );
    _asking = false;
    if (!yes || !mounted) return;

    context.read<SendNotificationCubit>().sendNotification(
          title: title,
          message: message,
          targetType: audience,
        );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<SendNotificationCubit, SendNotificationState>(
      listener: (context, state) {
        if (state is SendNotificationSuccess) {
          showAppMessage(context, 'Notice sent');
          _formKey.currentState?.reset();
          _title.clear();
          _message.clear();
          _loadHistory();
        }
        if (state is SendNotificationError) {
          showAppMessage(context, state.message, failed: true);
        }
      },
      builder: (context, state) => Scaffold(
        appBar: AppBar(
          title: const Text('Send notice'),
          bottom: TabBar(
            controller: _tabs,
            labelStyle: AppText.bodyBold.copyWith(fontFamily: AppText.family),
            unselectedLabelStyle: AppText.body.copyWith(fontFamily: AppText.family),
            tabs: const [Tab(text: 'New notice'), Tab(text: 'Sent')],
          ),
        ),
        bottomNavigationBar: _tabs.index == 0
            ? BottomAction(
                child: AppButton(
                  'Send notice',
                  icon: Icons.send_rounded,
                  busy: state is SendNotificationLoading,
                  // Not the Future: the button waits for the server, not for the question.
                  onPressed: () {
                    _send();
                  },
                ),
              )
            : null,
        body: TabBarView(
          controller: _tabs,
          children: [_KeepAlive(child: _form()), _sent()],
        ),
      ),
    );
  }

  Widget _form() {
    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(AppGap.page, AppGap.l, AppGap.page, AppGap.xl),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FieldLabel(
                  'Who gets it',
                  child: AppChips<String>(
                    options: _audiences,
                    selected: _audience,
                    onChanged: (v) => setState(() => _audience = v),
                  ),
                ),
                const SizedBox(height: AppGap.l),
                FieldLabel(
                  'Start from a ready text (optional)',
                  child: Wrap(
                    spacing: AppGap.s,
                    children: [
                      for (final (name, title, message) in _templates)
                        ActionChip(
                          label: Text(name),
                          labelStyle: AppText.detail.copyWith(
                              fontFamily: AppText.family,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDark),
                          backgroundColor: AppColors.primaryLight,
                          side: BorderSide.none,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppRadius.field)),
                          onPressed: () {
                            _title.text = title;
                            _message.text = message;
                          },
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppGap.l),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppTextField(
                        label: 'Title',
                        hint: 'e.g. Gym closed on Monday',
                        controller: _title,
                        capitalization: TextCapitalization.sentences,
                        validator: (v) => (v ?? '').trim().isEmpty ? 'Enter a title' : null,
                      ),
                      const SizedBox(height: AppGap.l),
                      AppTextField(
                        label: 'Message',
                        hint: 'Write your message to the members',
                        controller: _message,
                        capitalization: TextCapitalization.sentences,
                        maxLines: 4,
                        validator: (v) => (v ?? '').trim().isEmpty ? 'Enter a message' : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppGap.m),
                const AppNote(
                    'Members get it as a notification on the phone, and can read it later in the app.'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sent() {
    final history = _history;
    if (history == null) {
      return _historyError == null
          ? const LoadingList(rowHeight: 120, top: AppGap.l)
          : ErrorView(_historyError!, onRetry: _loadHistory);
    }
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _loadHistory,
      child: history.isEmpty
          ? const EmptyView(
              icon: Icons.campaign_outlined,
              title: 'Nothing sent yet',
              text: 'Your notices show here, with the number of phones they were sent to.',
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(AppGap.page, AppGap.l, AppGap.page, AppGap.xl),
              itemCount: history.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: AppGap.m),
              itemBuilder: (_, i) => i < history.length
                  ? _notice(history[i])
                  : history.length >= _historyLimit
                      ? const Text('Only the latest $_historyLimit are shown.',
                          textAlign: TextAlign.center, style: AppText.detail)
                      : const SizedBox.shrink(),
            ),
    );
  }

  Widget _notice(OwnerNotificationHistoryItem n) {
    final at = n.createdAt;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(n.title, style: AppText.bodyBold),
          const SizedBox(height: AppGap.xs),
          Text(n.message, style: AppText.body.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: AppGap.m),
          Wrap(
            spacing: AppGap.s,
            runSpacing: AppGap.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusLabel(_audienceName(n.targetType), Status.neutral),
              Text(
                [
                  'Sent to ${n.sentCount} ${n.sentCount == 1 ? 'phone' : 'phones'}',
                  // The server's time is UTC
                  if (at != null) DateFormat('d MMM yyyy, h:mm a').format(at.toLocal()),
                ].join(' \u00B7 '),
                style: AppText.detail,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Keeps what was typed (and the form's mistakes) while the other tab is open.
class _KeepAlive extends StatefulWidget {
  final Widget child;
  const _KeepAlive({required this.child});

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../network/app_error.dart';
import '../../../widgets/ui.dart';
import '../../api_service/my_gyms_api_service.dart';
import '../../model/my_gym.dart';
import 'member_screens.dart';

/// For a member of several gyms: after the login, and from Profile.
class ChooseGymPage extends StatefulWidget {
  const ChooseGymPage({super.key});

  @override
  State<ChooseGymPage> createState() => _ChooseGymPageState();
}

class _ChooseGymPageState extends State<ChooseGymPage> {
  List<MyGym>? _gyms;
  String? _error;
  String? _opening;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_error != null) setState(() => _error = null);
    try {
      final gyms = await MyGymsApiService.list();
      if (mounted) setState(() => _gyms = gyms);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  // An ended plan can be opened only when no other one runs
  bool _canOpen(MyGym g) => g.running || (g.status != 'paused' && !_gyms!.any((x) => x.running));

  Future<void> _open(MyGym g) async {
    setState(() => _opening = g.memberId);
    try {
      await MyGymsApiService.choose(g.memberId);
      if (!mounted) return;
      await forgetGym(context);
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, '/dashboardContainer', (_) => false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _opening = null);
      showAppMessage(context, errorText(e), failed: true);
    }
  }

  static String _status(MyGym g) {
    final day = g.expiry == null ? '' : DateFormat('d MMM yyyy').format(g.expiry!);
    if (g.running) return day.isEmpty ? 'Active' : 'Active till $day';
    if (g.status == 'paused') return 'Not available now. Please contact the gym.';
    return day.isEmpty ? 'Plan ended' : 'Plan ended on $day';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Choose your gym')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: _body()),
          ),
        ),
      );

  Widget _body() {
    final gyms = _gyms;
    if (_error != null) {
      return ErrorView(_error!, title: "Couldn't load your gyms", onRetry: _load);
    }
    if (gyms == null) return const LoadingList(rows: 3, rowHeight: 90, top: AppGap.s);
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppGap.page, AppGap.s, AppGap.page, AppGap.xl),
      children: [
        const Text('You are a member of more than one gym. You can change this later in Profile.',
            style: AppText.detail),
        const SizedBox(height: AppGap.l),
        for (final g in gyms)
          Padding(padding: const EdgeInsets.only(bottom: AppGap.m), child: _card(g)),
      ],
    );
  }

  Widget _card(MyGym g) {
    final can = _canOpen(g);
    return AppCard(
      padding: EdgeInsets.zero,
      onTap: can && _opening == null ? () => _open(g) : null,
      child: AppListRow(
        leading: Icon(Icons.storefront_outlined,
            size: 24, color: can ? AppColors.primary : AppColors.hint),
        title: g.name,
        detail: g.address.isEmpty ? null : g.address,
        below: Text(_status(g),
            style: AppText.detail
                .copyWith(color: g.running ? AppColors.success : AppColors.textSecondary)),
        trailing: _opening == g.memberId
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
            : g.current
                ? const StatusLabel('Open now', Status.neutral)
                : can
                    ? const Icon(Icons.chevron_right_rounded, color: AppColors.hint)
                    : null,
      ),
    );
  }
}

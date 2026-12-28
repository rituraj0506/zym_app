import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../network/app_error.dart';
import '../../../theme/app_colors.dart';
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorText(e))));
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
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Choose your gym')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: _body()),
          ),
        ),
      );

  Widget _body() {
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                setState(() => _error = null);
                _load();
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    final gyms = _gyms;
    if (gyms == null) return const Center(child: CircularProgressIndicator());
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Text(
          'You are a member of more than one gym. You can change this later in Profile.',
          style: TextStyle(fontSize: 14, height: 1.4, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 16),
        for (final g in gyms) _tile(g),
      ],
    );
  }

  Widget _tile(MyGym g) {
    final can = _canOpen(g);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: can ? AppColors.card : AppColors.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: g.current ? AppColors.primary : AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          enabled: can && _opening == null,
          onTap: () => _open(g),
          leading: Icon(Icons.fitness_center_rounded, color: can ? AppColors.primary : AppColors.hint),
          title: Text(
            g.name,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: can ? AppColors.textPrimary : AppColors.textSecondary,
            ),
          ),
          subtitle: Text(
            [if (g.address.isNotEmpty) g.address, _status(g)].join('\n'),
            style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.textSecondary),
          ),
          trailing: _opening == g.memberId
              ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : g.current
                  ? const Text('Open now',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.primaryDark))
                  : can
                      ? const Icon(Icons.chevron_right_rounded, color: AppColors.hint)
                      : null,
        ),
      ),
    );
  }
}

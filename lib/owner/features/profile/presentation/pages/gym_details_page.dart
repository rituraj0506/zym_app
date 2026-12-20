import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:zymmanagement/owner/features/profile/presentation/pages/create_gym_profile_page.dart';
import 'package:zymmanagement/owner/features/profile/presentation/pages/update_gym_profile_page.dart';
import 'package:zymmanagement/theme/app_colors.dart';

import '../../../../models/gym_profile_response.dart';
import '../cubit/gym_profile_cubit.dart';
import '../cubit/gym_profile_state.dart';

/// The owner's gym: name, address, hours, description and owner contact,
/// with Edit. Loads the gym itself and keeps showing the last loaded gym
/// while the profile is being saved or reloaded.
class GymDetailsPage extends StatefulWidget {
  const GymDetailsPage({super.key});

  @override
  State<GymDetailsPage> createState() => _GymDetailsPageState();
}

class _GymDetailsPageState extends State<GymDetailsPage> {
  GymData? _gym;

  @override
  void initState() {
    super.initState();
    final s = context.read<GymProfileCubit>().state;
    if (s is GymProfileDataSuccess) {
      _gym = s.profile.data;
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
    }
  }

  Future<void> _reload() => context.read<GymProfileCubit>().getGymProfile();

  Future<void> _edit() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const UpdateGymProfilePage()),
    );
    if (mounted) _reload();
  }

  Future<void> _setUp() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CreateGymProfilePage()),
    );
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<GymProfileCubit, GymProfileState>(
      listener: (context, state) {
        if (state is GymProfileDataSuccess)
          setState(() => _gym = state.profile.data);
      },
      builder: (context, state) {
        final gym = _gym;
        final hasGym = (gym?.gymName ?? '').trim().isNotEmpty;

        Widget body;
        if (hasGym) {
          body = _details(gym!);
        } else if (state is GymProfileError &&
            !state.message.toLowerCase().contains('not found')) {
          body = _message(
            icon: Icons.cloud_off_rounded,
            title: 'Could not load gym details',
            text: 'Check your internet and try again.',
            action: 'Retry',
            onAction: _reload,
          );
        } else if (state is GymProfileDataSuccess ||
            (state is GymProfileError &&
                state.message.toLowerCase().contains('not found'))) {
          body = _message(
            icon: Icons.storefront_rounded,
            title: 'Set up your gym',
            text:
                'Add your gym name, address and hours to start adding members and plans.',
            action: 'Set up gym',
            onAction: _setUp,
          );
        } else {
          body = _loading();
        }

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.background,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            titleSpacing: Navigator.of(context).canPop() ? 0 : 18,
            title: const Text(
              'Gym details',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            actions: [
              if (hasGym)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: TextButton.icon(
                    onPressed: _edit,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text(
                      'Edit',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.primary,
                    ),
                  ),
                ),
            ],
          ),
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

  // ---------------------------------------------------------------- details

  Widget _details(GymData gym) {
    String clean(String? v) => (v ?? '').trim();
    final addressLine = [
      clean(gym.address),
      clean(gym.city),
    ].where((p) => p.isNotEmpty).join(', ');
    final open = clean(gym.openingTime);
    final close = clean(gym.closingTime);
    final hours = open.isNotEmpty && close.isNotEmpty
        ? '$open \u2013 $close'
        : (open.isNotEmpty
              ? 'Opens $open'
              : (close.isNotEmpty ? 'Closes $close' : ''));
    final description = clean(gym.description);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 32),
      children: [
        _Panel(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  height: 56,
                  width: 56,
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Center(
                    child: Text(
                      _initials(gym.gymName ?? ''),
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 19,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        clean(gym.gymName),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (addressLine.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          addressLine,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                      if (hours.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.schedule_rounded,
                              size: 15,
                              color: Color(0xFF16A34A),
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                hours,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (description.isNotEmpty) ...[
          _sectionLabel('About'),
          _Panel(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                description,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
        ],
        _sectionLabel('Address'),
        _Panel(
          child: Column(
            children: _rows([
              ('Street', clean(gym.address)),
              ('City', clean(gym.city)),
              ('State', clean(gym.state)),
              ('Pincode', clean(gym.pincode)),
            ]),
          ),
        ),
        _sectionLabel('Opening hours'),
        _Panel(
          child: Column(children: _rows([('Opens', open), ('Closes', close)])),
        ),
        _sectionLabel('Owner'),
        _Panel(
          child: Column(
            children: _rows([
              ('Name', clean(gym.owner?.name)),
              ('Email', clean(gym.owner?.email)),
              ('Mobile', clean(gym.owner?.mobNo)),
            ]),
          ),
        ),
        if (gym.createdAt != null)
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Text(
              'On GymFlow since ${DateFormat('d MMMM yyyy').format(gym.createdAt!.toLocal())}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
          ),
      ],
    );
  }

  /// Label / value rows; an empty value says "Not added".
  List<Widget> _rows(List<(String, String)> rows) {
    return [
      for (var i = 0; i < rows.length; i++) ...[
        if (i > 0)
          const Divider(height: 1, indent: 16, color: AppColors.divider),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 92,
                child: Text(
                  rows[i].$1,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  rows[i].$2.isEmpty ? 'Not added' : rows[i].$2,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: rows[i].$2.isEmpty
                        ? FontWeight.w400
                        : FontWeight.w500,
                    color: rows[i].$2.isEmpty
                        ? AppColors.hint
                        : AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ];
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          letterSpacing: .6,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- states

  Widget _loading() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 32),
      children: [
        for (final h in [88.0, 150.0, 100.0, 140.0])
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Shimmer.fromColors(
              baseColor: const Color(0xFFE9EAF0),
              highlightColor: const Color(0xFFF6F7FA),
              child: Container(
                height: h,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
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
    required String action,
    required VoidCallback onAction,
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
                    onPressed: onAction,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      action,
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

class _Panel extends StatelessWidget {
  final Widget child;
  const _Panel({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border.withValues(alpha: .7)),
      ),
      child: child,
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

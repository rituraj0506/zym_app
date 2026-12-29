import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:zymmanagement/owner/features/profile/presentation/pages/create_gym_profile_page.dart';
import 'package:zymmanagement/owner/features/profile/presentation/pages/update_gym_profile_page.dart';

import '../../../../../widgets/ui.dart';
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
        if (state is GymProfileDataSuccess) {
          setState(() => _gym = state.profile.data);
        }
      },
      builder: (context, state) {
        final gym = _gym;
        final hasGym = (gym?.gymName ?? '').trim().isNotEmpty;

        Widget body;
        if (hasGym) {
          body = _details(gym!);
        } else if (state is GymProfileError &&
            !state.message.toLowerCase().contains('not found')) {
          body = ErrorView('Check your internet and try again.',
              title: 'Could not load gym details', onRetry: _reload);
        } else if (state is GymProfileDataSuccess ||
            (state is GymProfileError &&
                state.message.toLowerCase().contains('not found'))) {
          body = EmptyView(
            icon: Icons.storefront_rounded,
            title: 'Set up your gym',
            text: 'Add your gym name, address and hours to start adding members and plans.',
            action: 'Set up gym',
            onAction: () {
              _setUp();
            },
          );
        } else {
          body = const LoadingList(first: 100, rows: 3, rowHeight: 150, top: AppGap.s);
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text('Gym details'),
            actions: [
              if (hasGym)
                Padding(
                  padding: const EdgeInsets.only(right: AppGap.s),
                  child: TextButton.icon(
                    onPressed: _edit,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Edit'),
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
      padding: const EdgeInsets.fromLTRB(AppGap.page, AppGap.s, AppGap.page, 32),
      children: [
        AppCard(
          child: Row(
            children: [
              InitialsAvatar(gym.gymName ?? '', size: 64),
              const SizedBox(width: AppGap.l),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                        header: true, child: Text(clean(gym.gymName), style: AppText.title)),
                    if (addressLine.isNotEmpty)
                      Text(addressLine,
                          maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.detail),
                    if (hours.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      StatusLabel(hours, Status.neutral, icon: Icons.schedule_rounded),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (description.isNotEmpty) ...[
          const SizedBox(height: AppGap.s),
          const SectionTitle('About'),
          AppCard(child: Text(description, style: AppText.body)),
        ],
        const SizedBox(height: AppGap.s),
        const SectionTitle('Address'),
        _rows([
          ('Street', clean(gym.address)),
          ('City', clean(gym.city)),
          ('State', clean(gym.state)),
          ('Pincode', clean(gym.pincode)),
        ]),
        const SizedBox(height: AppGap.s),
        const SectionTitle('Opening hours'),
        _rows([('Opens', open), ('Closes', close)]),
        const SizedBox(height: AppGap.s),
        const SectionTitle('Owner'),
        _rows([
          ('Name', clean(gym.owner?.name)),
          ('Email', clean(gym.owner?.email)),
          ('Mobile', clean(gym.owner?.mobNo)),
        ]),
        if (gym.createdAt != null)
          Padding(
            padding: const EdgeInsets.only(top: AppGap.page),
            child: Text(
              'On GymFlow since ${DateFormat('d MMMM yyyy').format(gym.createdAt!.toLocal())}',
              textAlign: TextAlign.center,
              style: AppText.detail,
            ),
          ),
      ],
    );
  }

  /// An empty value says "Not added".
  Widget _rows(List<(String, String)> rows) => DetailCard([
        for (final (label, value) in rows)
          value.isEmpty
              ? DetailRow(label, 'Not added', color: AppColors.hint)
              : DetailRow(label, value),
      ]);
}

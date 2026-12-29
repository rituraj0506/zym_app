import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

// PHOTO (disabled, see PHOTOS.md): the photo picker is in update_gym_profile_page.dart.
import '../../../../../widgets/ui.dart';
import '../../../home/presentation/cubit/owner_dashboard_cubit.dart';
import '../../../home/presentation/cubit/owner_dashboard_state.dart';
import '../cubit/gym_profile_cubit.dart';
import '../cubit/gym_profile_state.dart';
import '../widgets/gym_form.dart';

/// Sets up the owner's gym. An owner has one gym.
class CreateGymProfilePage extends StatefulWidget {
  const CreateGymProfilePage({super.key});

  @override
  State<CreateGymProfilePage> createState() => _CreateGymProfilePageState();
}

class _CreateGymProfilePageState extends State<CreateGymProfilePage> {
  // PHOTO (disabled, see PHOTOS.md): no photo is picked; always null.
  File? selectedImage;

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkExistingGym());
  }

  /// The name of the gym this owner has already; empty if there is none.
  String get _existingGym {
    final profile = context.read<GymProfileCubit>().state;
    if (profile is GymProfileDataSuccess) {
      final name = profile.profile.data?.gymName ?? '';
      if (name.isNotEmpty) return name;
    }
    final home = context.read<OwnerDashboardCubit>().state;
    return home is OwnerDashboardLoaded ? home.dashboardData.data?.gym?.gymName ?? '' : '';
  }

  Future<void> _checkExistingGym() async {
    final name = _existingGym;
    if (name.isEmpty) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Your gym is already set up'),
        content: Text('"$name" is your gym. You can change it in Gym details.'),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
        ],
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  void _save(GymValues v) {
    // It may have been loaded only after this page opened.
    if (_existingGym.isNotEmpty) {
      _checkExistingGym();
      return;
    }
    setState(() => _saving = true);
    context.read<GymProfileCubit>().createGymProfile(
          gymName: v.gymName,
          address: v.address,
          city: v.city,
          stateName: v.state,
          pincode: v.pincode,
          description: v.description,
          openingTime: v.openingTime,
          closingTime: v.closingTime,
          image: selectedImage,
        );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<GymProfileCubit, GymProfileState>(
      listener: (context, state) {
        if (!_saving) return;
        if (state is GymProfileSuccess) {
          _saving = false;
          context.read<OwnerDashboardCubit>().getDashboardData();
          showAppMessage(context, state.message);
          Navigator.pop(context);
        }
        if (state is GymProfileError) {
          setState(() => _saving = false);
          showAppMessage(context, state.message, failed: true);
        }
      },
      child: GymForm(
        title: 'Set up your gym',
        saveText: 'Create gym',
        start: gymValues(null),
        busy: _saving,
        onSave: _save,
      ),
    );
  }
}

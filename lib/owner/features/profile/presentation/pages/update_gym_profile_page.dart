import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

// PHOTO (disabled, see PHOTOS.md): import '../../../../../utils/image_helper.dart';
import '../../../../../widgets/ui.dart';
import '../cubit/gym_profile_cubit.dart';
import '../cubit/gym_profile_state.dart';
import '../widgets/gym_form.dart';

/// Edit the gym's name, description, address and opening hours.
class UpdateGymProfilePage extends StatefulWidget {
  const UpdateGymProfilePage({super.key});

  @override
  State<UpdateGymProfilePage> createState() => _UpdateGymProfilePageState();
}

class _UpdateGymProfilePageState extends State<UpdateGymProfilePage> {
  // PHOTO (disabled, see PHOTOS.md): no photo is picked; always null.
  File? selectedImage;

  /// The gym as it was first loaded; a later load doesn't touch the form.
  GymValues? _start;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final s = context.read<GymProfileCubit>().state;
    if (s is GymProfileDataSuccess) {
      _start = gymValues(s.profile.data);
    } else {
      // Opened before the gym was loaded: load it, then fill the form.
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
  }

  Future<void> _load() => context.read<GymProfileCubit>().getGymProfile();

  /* PHOTO (disabled, see PHOTOS.md)
  Future<void> pickImage() async {
    final source = await ImageHelper.showImageSourceDialog(
      context,
      maxSizeInKb: 200,
      title: "Select Gym Photo",
    );
    if (source == null || !mounted) return;

    final processed = await ImageHelper.pickCropAndCompressImage(
      context: context,
      source: source,
      maxSizeInKb: 200,
      cropTitle: 'Crop Gym Photo',
    );

    if (processed != null && mounted) {
      final bytes = await processed.length();
      if (!mounted) return;
      if (bytes > 200 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Image size exceeds 200 KB limit. Please select a smaller photo."),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      setState(() {
        selectedImage = processed;
      });
    }
  }
  */

  void _save(GymValues v) {
    setState(() => _saving = true);
    context.read<GymProfileCubit>().updateGymProfile(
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

  String _clean(String m) => m.startsWith('Exception:') ? m.substring(10).trim() : m;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<GymProfileCubit, GymProfileState>(
      listener: (context, state) {
        if (state is GymProfileDataSuccess) {
          if (_saving) {
            // Our own save finished.
            _saving = false;
            showAppMessage(context, 'Gym details saved');
            Navigator.pop(context, true);
          } else if (_start == null) {
            setState(() => _start = gymValues(state.profile.data));
          }
        }
        if (state is GymProfileError && _saving) {
          setState(() => _saving = false);
          showAppMessage(context, _clean(state.message), failed: true);
        }
      },
      builder: (context, state) {
        final start = _start;
        if (start == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Edit gym')),
            body: state is GymProfileError
                ? ErrorView(_clean(state.message),
                    title: 'Could not load your gym', onRetry: _load)
                : const LoadingView(),
          );
        }
        return GymForm(
          title: 'Edit gym',
          saveText: 'Save changes',
          start: start,
          needsChange: true,
          busy: _saving || state is GymProfileUpdateLoading,
          onSave: _save,
        );
      },
    );
  }
}

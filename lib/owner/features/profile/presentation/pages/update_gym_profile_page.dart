import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../theme/app_colors.dart';
// PHOTO (disabled, see PHOTOS.md): import '../../../../../utils/image_helper.dart';
import '../../../../models/gym_profile_response.dart';
import '../cubit/gym_profile_cubit.dart';
import '../cubit/gym_profile_state.dart';

/// "05:30 AM" -> 5:30; null when the text is not a time.
TimeOfDay? parseGymTime(String text) {
  final m = RegExp(
    r'^\s*(\d{1,2}):(\d{2})\s*([AaPp][Mm])\s*$',
  ).firstMatch(text);
  if (m == null) return null;
  var h = int.parse(m.group(1)!);
  final min = int.parse(m.group(2)!);
  if (h < 1 || h > 12 || min > 59) return null;
  final pm = m.group(3)!.toUpperCase() == 'PM';
  if (h == 12) h = 0;
  return TimeOfDay(hour: pm ? h + 12 : h, minute: min);
}

/// 5:30 -> "05:30 AM" (the format already stored for gyms).
String formatGymTime(TimeOfDay t) {
  final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
  final period = t.period == DayPeriod.am ? 'AM' : 'PM';
  return '${h.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')} $period';
}

/// Edit the gym's name, description, address and opening hours.
class UpdateGymProfilePage extends StatefulWidget {
  const UpdateGymProfilePage({super.key});

  @override
  State<UpdateGymProfilePage> createState() => _UpdateGymProfilePageState();
}

class _UpdateGymProfilePageState extends State<UpdateGymProfilePage> {
  final formKey = GlobalKey<FormState>();

  final gymNameController = TextEditingController();
  final descriptionController = TextEditingController();
  final addressController = TextEditingController();
  final cityController = TextEditingController();
  final stateController = TextEditingController();
  final pincodeController = TextEditingController();
  String openingTime = '';
  String closingTime = '';

  // PHOTO (disabled, see PHOTOS.md): no photo is picked; always null.
  File? selectedImage;

  /// The values as loaded, to know whether anything changed.
  Map<String, String> _original = const {};
  bool _filled = false;
  bool _saving = false;

  List<TextEditingController> get _controllers => [
    gymNameController,
    descriptionController,
    addressController,
    cityController,
    stateController,
    pincodeController,
  ];

  @override
  void initState() {
    super.initState();
    for (final c in _controllers) {
      c.addListener(_onEdited);
    }
    final s = context.read<GymProfileCubit>().state;
    if (s is GymProfileDataSuccess) {
      _fill(s.profile.data);
    } else {
      // Opened before the gym was loaded: load it, then fill the form.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => context.read<GymProfileCubit>().getGymProfile(),
      );
    }
  }

  void _onEdited() => setState(() {});

  void _fill(GymData? gym) {
    gymNameController.text = gym?.gymName ?? '';
    descriptionController.text = gym?.description ?? '';
    addressController.text = gym?.address ?? '';
    cityController.text = gym?.city ?? '';
    stateController.text = gym?.state ?? '';
    pincodeController.text = gym?.pincode ?? '';
    openingTime = gym?.openingTime ?? '';
    closingTime = gym?.closingTime ?? '';
    _original = _values();
    _filled = true;
  }

  Map<String, String> _values() => {
    'gymName': gymNameController.text.trim(),
    'description': descriptionController.text.trim(),
    'address': addressController.text.trim(),
    'city': cityController.text.trim(),
    'state': stateController.text.trim(),
    'pincode': pincodeController.text.trim(),
    'openingTime': openingTime.trim(),
    'closingTime': closingTime.trim(),
  };

  bool get _changed {
    final now = _values();
    return _original.entries.any((e) => now[e.key] != e.value);
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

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

  Future<void> _pickTime({required bool opening}) async {
    final current = parseGymTime(opening ? openingTime : closingTime);
    final picked = await showTimePicker(
      context: context,
      initialTime:
          current ??
          (opening
              ? const TimeOfDay(hour: 6, minute: 0)
              : const TimeOfDay(hour: 22, minute: 0)),
      helpText: opening ? 'Gym opens at' : 'Gym closes at',
    );
    if (picked == null) return;
    setState(() {
      if (opening) {
        openingTime = formatGymTime(picked);
      } else {
        closingTime = formatGymTime(picked);
      }
    });
  }

  void _save() {
    FocusScope.of(context).unfocus();
    if (!formKey.currentState!.validate()) return;
    if (openingTime.trim().isEmpty || closingTime.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please set both opening and closing time'),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    final v = _values();
    context.read<GymProfileCubit>().updateGymProfile(
      gymName: v['gymName']!,
      address: v['address']!,
      city: v['city']!,
      stateName: v['state']!,
      pincode: v['pincode']!,
      description: v['description']!,
      openingTime: v['openingTime']!,
      closingTime: v['closingTime']!,
      image: selectedImage,
    );
  }

  Future<bool> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('Your changes to the gym details are not saved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFDC2626),
            ),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return discard == true;
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<GymProfileCubit, GymProfileState>(
      listener: (context, state) {
        if (state is GymProfileDataSuccess) {
          if (_saving) {
            // Our own save finished.
            _saving = false;
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('Gym details saved')));
            Navigator.pop(context, true);
          } else if (!_filled) {
            setState(() => _fill(state.profile.data));
          }
        }
        if (state is GymProfileError && _saving) {
          setState(() => _saving = false);
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(_clean(state.message))));
        }
      },
      builder: (context, state) {
        final busy = _saving || state is GymProfileUpdateLoading;
        return PopScope(
          canPop: !_changed || busy,
          onPopInvokedWithResult: (didPop, _) async {
            if (didPop) return;
            if (await _confirmDiscard() && context.mounted)
              Navigator.pop(context);
          },
          child: GestureDetector(
            onTap: () => FocusScope.of(context).unfocus(),
            child: Scaffold(
              backgroundColor: AppColors.background,
              appBar: AppBar(
                backgroundColor: AppColors.background,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                titleSpacing: Navigator.of(context).canPop() ? 0 : 18,
                title: const Text(
                  'Edit gym',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              body: !_filled
                  ? _notLoaded(state)
                  : Form(
                      key: formKey,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 640),
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                            children: [
                              _section('Gym', [
                                _field(
                                  label: 'Gym name',
                                  controller: gymNameController,
                                  capitalization: TextCapitalization.words,
                                ),
                                _field(
                                  label: 'Description',
                                  controller: descriptionController,
                                  required: false,
                                  hint:
                                      'Facilities, trainers, timings for ladies…',
                                  maxLines: 4,
                                  maxLength: 300,
                                ),
                              ]),
                              _section('Address', [
                                _field(
                                  label: 'Street address',
                                  controller: addressController,
                                  capitalization: TextCapitalization.words,
                                ),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: _field(
                                        label: 'City',
                                        controller: cityController,
                                        capitalization:
                                            TextCapitalization.words,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _field(
                                        label: 'State',
                                        controller: stateController,
                                        capitalization:
                                            TextCapitalization.words,
                                      ),
                                    ),
                                  ],
                                ),
                                _field(
                                  label: 'Pincode',
                                  controller: pincodeController,
                                  keyboardType: TextInputType.number,
                                  formatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(6),
                                  ],
                                  validator: (v) =>
                                      RegExp(r'^\d{6}$').hasMatch(v.trim())
                                      ? null
                                      : 'Enter the 6-digit pincode',
                                ),
                              ]),
                              _section('Opening hours', [
                                Row(
                                  children: [
                                    Expanded(
                                      child: _timeTile(
                                        'Opens',
                                        openingTime,
                                        () => _pickTime(opening: true),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _timeTile(
                                        'Closes',
                                        closingTime,
                                        () => _pickTime(opening: false),
                                      ),
                                    ),
                                  ],
                                ),
                              ]),
                            ],
                          ),
                        ),
                      ),
                    ),
              bottomNavigationBar: !_filled
                  ? null
                  : SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
                        child: SizedBox(
                          height: 50,
                          child: FilledButton(
                            onPressed: busy || !_changed ? null : _save,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              disabledBackgroundColor: AppColors.primary
                                  .withValues(alpha: .4),
                              disabledForegroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: busy
                                ? const SizedBox(
                                    height: 22,
                                    width: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.4,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    _changed
                                        ? 'Save changes'
                                        : 'No changes to save',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }

  String _clean(String m) =>
      m.startsWith('Exception:') ? m.substring(10).trim() : m;

  Widget _notLoaded(GymProfileState state) {
    if (state is GymProfileError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 44,
                color: AppColors.hint,
              ),
              const SizedBox(height: 12),
              const Text(
                'Could not load your gym',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _clean(state.message),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () =>
                    context.read<GymProfileCubit>().getGymProfile(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    return const Center(child: CircularProgressIndicator());
  }

  // ---------------------------------------------------------------- form parts

  Widget _section(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
          child: Text(
            title.toUpperCase(),
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              letterSpacing: .6,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border.withValues(alpha: .7)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        ),
      ],
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    bool required = true,
    String? hint,
    int maxLines = 1,
    int? maxLength,
    TextInputType? keyboardType,
    TextCapitalization capitalization = TextCapitalization.sentences,
    List<TextInputFormatter>? formatters,
    String? Function(String value)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              text: label,
              children: [
                if (!required)
                  const TextSpan(
                    text: '  (optional)',
                    style: TextStyle(
                      fontWeight: FontWeight.w400,
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: controller,
            maxLines: maxLines,
            maxLength: maxLength,
            keyboardType: keyboardType,
            textCapitalization: capitalization,
            inputFormatters: formatters,
            style: const TextStyle(fontSize: 15),
            validator: (value) {
              final v = value ?? '';
              if (required && v.trim().isEmpty) return '$label is required';
              if (v.trim().isEmpty) return null;
              return validator?.call(v);
            },
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(color: AppColors.hint, fontSize: 14),
              isDense: true,
              filled: true,
              fillColor: AppColors.inputFill,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: AppColors.border.withValues(alpha: .9),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: AppColors.primary,
                  width: 1.4,
                ),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFDC2626)),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: Color(0xFFDC2626),
                  width: 1.4,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _timeTile(String label, String value, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Material(
            color: AppColors.inputFill,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.border.withValues(alpha: .9),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.schedule_rounded,
                      size: 19,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        value.isEmpty ? 'Set time' : value,
                        style: TextStyle(
                          fontSize: 15,
                          color: value.isEmpty
                              ? AppColors.hint
                              : AppColors.textPrimary,
                        ),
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
}

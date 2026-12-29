import 'dart:io';
import '../widgets/share_login_sheet.dart';
// PHOTO (disabled, see PHOTOS.md): import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
// PHOTO (disabled, see PHOTOS.md): import '../../../../../utils/image_helper.dart';
import '../../../../../widgets/ui.dart';
import '../../../../models/gym_plan_response.dart';
import '../../../../models/plan_choices.dart';
import '../../../plan/presentation/cubit/plan_cubit.dart';
import '../../../plan/presentation/cubit/plan_state.dart';
import '../../../plan/presentation/pages/add_plan__page.dart';
import '../cubit/member_cubit.dart';
import '../cubit/member_state.dart';
import '../../../../dashboard_screen.dart';
import '../../../../../owner/models/member_response.dart';

/// Adds a member (new, or one who trains here already), or edits [member].
class AddMemberPage extends StatefulWidget {
  final MemberData? member;

  const AddMemberPage({super.key, this.member});

  @override
  State<AddMemberPage> createState() => _AddMemberPageState();
}

class _AddMemberPageState extends State<AddMemberPage> {
  bool get isEdit => widget.member != null;

  final formKey = GlobalKey<FormState>();
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final mobileController = TextEditingController();
  final ageController = TextEditingController();
  final aadhaarController = TextEditingController();

  // PHOTO (disabled, see PHOTOS.md): photo upload is off; always null.
  File? profileImage;

  String selectedPaymentMode = 'cash';
  String? selectedPlanId;
  String? selectedPlanName;
  List<GymPlan> plans = [];

  /// Trains here already: the plan and its end date come from the gym's register.
  bool isExistingMember = false;
  DateTime? customExpiryDate;
  DateTime? joiningDate;

  late bool _moreOpen = isEdit;

  @override
  void initState() {
    super.initState();
    context.read<PlanCubit>().getAllPlans();

    final member = widget.member;
    if (member == null) return;
    nameController.text = member.user?.name ?? '';
    emailController.text = member.user?.email ?? '';
    mobileController.text = member.mobNo;
    ageController.text = member.age > 0 ? '${member.age}' : '';
    aadhaarController.text = member.aadhaarNo;
    selectedPlanId = member.plan?.id;
    selectedPlanName = member.plan?.planName;
    customExpiryDate = member.expiryDate;
    joiningDate = member.joiningDate;
    isExistingMember = member.isExistingMember;
  }

  @override
  void dispose() {
    for (final c in [
      nameController,
      emailController,
      mobileController,
      ageController,
      aadhaarController,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get canEditPlan {
    if (!isEdit) return true;
    // Nothing was paid in the app for them: a wrong plan can be corrected.
    if (widget.member?.isExistingMember == true) return true;
    final createdAt = widget.member?.createdAt;
    return createdAt != null && DateTime.now().difference(createdAt).inHours <= 24;
  }

/* PHOTO (disabled, see PHOTOS.md)
  /// PICK IMAGE (CROP & COMPRESS <= 200KB)
  Future<void> pickImage() async {
    final source = await ImageHelper.showImageSourceDialog(context);
    if (source == null || !mounted) return;

    final processed = await ImageHelper.pickCropAndCompressImage(
      context: context,
      source: source,
      maxSizeInKb: 200,
    );

    if (processed != null && mounted) {
      setState(() {
        profileImage = processed;
      });
    }
  }
*/

  Future<void> _onMemberState(BuildContext context, MemberState state) async {
    if (state is AddMemberSuccess) {
      showAppMessage(context, state.message);
      if (isEdit) {
        Navigator.pop(context, true);
        return;
      }
      if (state.login != null) {
        await ShareLoginSheet.show(context, state.login!);
        if (!context.mounted) return;
      }
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const DashboardScreen(initialIndex: 1)),
        (route) => false,
      );
    }

    if (state is KnownMemberFound) {
      final yes = await confirmDialog(
        context,
        title: 'This number already uses GymFlow',
        text: 'Is ${mobileController.text.trim()} the right number? '
            'If yes, the member is added to your gym and logs in with the password they already have.',
        yes: 'Add to my gym',
        no: 'Check number',
      );
      if (yes) await state.add();
      return;
    }

    if (state is MemberError) showAppMessage(context, state.message, failed: true);
  }

  Future<void> _createPlan() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddPlanPage()));
    if (mounted) context.read<PlanCubit>().getAllPlans();
  }

  void _setExisting(bool existing) {
    if (existing == isExistingMember) return;
    setState(() {
      isExistingMember = existing;
      selectedPlanId = null;
      selectedPlanName = null;
      customExpiryDate = null;
    });
  }

  /// Shows the first field with a mistake; it may be far up, or in the closed part.
  bool _valid() {
    final wrong = formKey.currentState!.validateGranularly();
    if (wrong.isEmpty) return true;
    if (_emailMistake(emailController.text) != null) setState(() => _moreOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      double top(FormFieldState f) =>
          (f.context.findRenderObject()! as RenderBox).localToGlobal(Offset.zero).dy;
      final first = wrong.where((f) => f.mounted).fold<FormFieldState?>(
          null, (a, b) => a == null || top(b) < top(a) ? b : a);
      if (first == null) return;
      Scrollable.ensureVisible(first.context,
          alignment: 0.3, duration: const Duration(milliseconds: 250));
    });
    return false;
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!_valid()) return;
    final cubit = context.read<MemberCubit>();

    if (isEdit) {
      cubit.updateMember(
        memberId: widget.member!.id,
        name: nameController.text.trim(),
        age: ageController.text.trim(),
        mobNo: mobileController.text.trim(),
        aadhaarNo: aadhaarController.text.trim(),
        email: emailController.text.trim(),
        planId: selectedPlanId ?? '',
        profilePhoto: profileImage,
        customExpiryDate: widget.member?.isExistingMember == true
            ? customExpiryDate?.toIso8601String()
            : null,
      );
      return;
    }

    // The plans did not load, or there are none: there is no field to show it at.
    if ((selectedPlanId ?? '').isEmpty) {
      showAppMessage(context, 'Please select a membership plan', failed: true);
      return;
    }
    cubit.addMember(
      name: nameController.text.trim(),
      age: ageController.text.trim(),
      mobNo: mobileController.text.trim(),
      aadhaarNo: aadhaarController.text.trim(),
      email: emailController.text.trim(),
      planId: selectedPlanId ?? '',
      paymentMode: selectedPaymentMode,
      profilePhoto: profileImage,
      isExistingMember: isExistingMember,
      customExpiryDate: customExpiryDate?.toIso8601String(),
      joiningDate: joiningDate?.toIso8601String(),
    );
  }

  static String? _emailMistake(String? value) {
    final email = value?.trim() ?? '';
    return email.isEmpty || email.contains('@') ? null : 'Enter valid email';
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<MemberCubit, MemberState>(listener: _onMemberState),
        BlocListener<PlanCubit, PlanState>(
          listener: (context, state) {
            if (state is PlanDetailsLoaded) setState(() => plans = state.plans.data ?? []);
          },
        ),
      ],
      child: Scaffold(
        appBar: AppBar(title: Text(isEdit ? 'Edit member' : 'Add member')),
        bottomNavigationBar: BottomAction(
          child: BlocBuilder<MemberCubit, MemberState>(
            builder: (context, state) => AppButton(
              isEdit ? 'Save changes' : 'Save member',
              busy: state is AddMemberLoading,
              onPressed: _submit,
            ),
          ),
        ),
        body: Form(
          key: formKey,
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(AppGap.page, AppGap.s, AppGap.page, AppGap.xl),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _who(),
                    const SizedBox(height: AppGap.m),
                    _plan(),
                    const SizedBox(height: AppGap.m),
                    _more(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(String title, List<Widget> children) => AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(header: true, child: Text(title, style: AppText.section)),
            for (final child in children) ...[const SizedBox(height: AppGap.l), child],
          ],
        ),
      );

  // ---------------------------------------------------------------- who

  Widget _who() {
/* PHOTO (disabled, see PHOTOS.md)
    final String? existingPhoto = widget.member?.profilePhoto;
    final bool hasPhoto = existingPhoto != null &&
        existingPhoto.trim().isNotEmpty &&
        existingPhoto.startsWith("http");
*/
    return _card('Member', [
/* PHOTO (disabled, see PHOTOS.md)
                  /// PROFILE IMAGE
                  Center(
                    child: Stack(
                      children: [
                        Container(
                          height: 110,
                          width: 110,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.grey.shade100,
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.2),
                              width: 3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.06),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ClipOval(
                            child: profileImage != null
                                ? Image.file(
                                    profileImage!,
                                    fit: BoxFit.cover,
                                    width: 110,
                                    height: 110,
                                  )
                                : (hasPhoto
                                    ? CachedNetworkImage(
                                        imageUrl: existingPhoto,
                                        fit: BoxFit.cover,
                                        width: 110,
                                        height: 110,
                                        placeholder: (context, url) =>
                                            const Center(
                                          child: SizedBox(
                                            width: 24,
                                            height: 24,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          ),
                                        ),
                                        errorWidget: (context, url, error) =>
                                            Icon(
                                          Icons.person_rounded,
                                          size: 55,
                                          color: Colors.grey.shade400,
                                        ),
                                      )
                                    : Icon(
                                        Icons.person_rounded,
                                        size: 55,
                                        color: Colors.grey.shade400,
                                      )),
                          ),
                        ),

                        Positioned(
                          bottom: 0,
                          right: 0,

                          child: GestureDetector(
                            onTap: pickImage,

                            child: Container(
                              height: 36,
                              width: 36,

                              decoration:
                              const BoxDecoration(
                                color:
                                AppColors
                                    .primary,
                                shape:
                                BoxShape
                                    .circle,
                              ),

                              child: const Icon(
                                Icons.camera_alt,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  SizedBox(height: 30),
*/
        AppTextField(
          label: 'Full name',
          hint: 'Enter full name',
          controller: nameController,
          keyboardType: TextInputType.name,
          capitalization: TextCapitalization.words,
          validator: (value) =>
              value == null || value.trim().isEmpty ? 'Name is required' : null,
        ),
        AppTextField(
          label: 'Mobile number',
          hint: 'Enter 10-digit mobile number',
          help: isEdit
              ? null
              : 'The member logs in with this number. You get a temporary password to share after saving.',
          controller: mobileController,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(10),
          ],
          validator: (value) {
            final number = value?.trim() ?? '';
            if (number.isEmpty) return 'Mobile number is required';
            return number.length == 10 ? null : 'Mobile number must be exactly 10 digits';
          },
        ),
      ]);
  }

  // ---------------------------------------------------------------- plan

  Widget _plan() {
    final now = DateTime.now();
    return _card('Plan', [
      if (!isEdit)
        ChoiceCards<bool>(
          options: const [
            (false, 'New member', 'Joins and pays today'),
            (true, 'Already a member', 'Has a plan running'),
          ],
          selected: isExistingMember,
          onChanged: _setExisting,
        ),
      BlocBuilder<PlanCubit, PlanState>(builder: (context, state) => _planField(state)),
      if (!isEdit && !isExistingMember)
        FieldLabel(
          'Paid by',
          child: ChoiceCards<String>(
            options: const [('cash', 'Cash', null), ('upi', 'UPI', null), ('bank', 'Bank', null)],
            selected: selectedPaymentMode,
            onChanged: (mode) => setState(() => selectedPaymentMode = mode),
          ),
        ),
      if (isExistingMember)
        AppDateField(
          label: 'Plan ends on',
          hint: 'Select end date',
          value: customExpiryDate,
          opensOn: isEdit ? now : now.add(const Duration(days: 30)),
          first: now.subtract(const Duration(days: 365)),
          last: now.add(const Duration(days: 3650)),
          onChanged: (d) => setState(
              () => customExpiryDate = DateTime(d.year, d.month, d.day, 23, 59, 59)),
          validator: isEdit
              ? null
              : (end) {
                  if (end == null) return 'Please select the date the plan ends';
                  return joiningDate != null && end.isBefore(joiningDate!)
                      ? 'The plan can\'t end before the start date'
                      : null;
                },
        ),
      if (!isEdit && isExistingMember)
        AppDateField(
          label: 'Member since (optional)',
          hint: 'Today',
          value: joiningDate,
          opensOn: now,
          first: now.subtract(const Duration(days: 3650)),
          last: now,
          onChanged: (d) => setState(() => joiningDate = DateTime(d.year, d.month, d.day)),
          onClear: () => setState(() => joiningDate = null),
        ),
    ]);
  }

  Widget _planField(PlanState state) {
    final label = isExistingMember ? 'Current plan' : 'Membership plan';
    if (!canEditPlan) {
      return FieldLabel(
        label,
        help: 'The plan can be changed for 24 hours after adding. Use Renew after that.',
        child: InputDecorator(
          decoration: const InputDecoration(
            fillColor: AppColors.divider,
            suffixIcon: Icon(Icons.lock_outline_rounded, size: 20, color: AppColors.textSecondary),
          ),
          child: Text(selectedPlanName ?? 'No plan', style: AppText.body),
        ),
      );
    }
    if (state is PlanDetailsError) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppNote.failed(state.message),
          const SizedBox(height: AppGap.s),
          AppButton.soft('Try again', onPressed: () => context.read<PlanCubit>().getAllPlans()),
        ],
      );
    }
    if (state is! PlanDetailsLoaded) {
      return const Center(
          child: Padding(
              padding: EdgeInsets.all(AppGap.s),
              child: CircularProgressIndicator(color: AppColors.primary)));
    }

    plans = state.plans.data ?? [];
    if (plans.isEmpty) {
      return AppNote(
        'Create a plan first, for example Monthly or 3 Months.',
        title: 'No plans yet',
        status: Status.attention,
        icon: Icons.warning_amber_rounded,
        action: AppButton.soft('Create plan', icon: Icons.add_rounded, onPressed: _createPlan),
      );
    }

    // A plan no longer offered isn't in the list: show its name.
    final offered = plans.any((p) => p.id == selectedPlanId);
    return FieldLabel(
      label,
      child: DropdownButtonFormField<String>(
        key: ValueKey(isExistingMember),
        initialValue: offered ? selectedPlanId : null,
        isExpanded: true,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        borderRadius: BorderRadius.circular(AppRadius.field),
        style: AppText.body.copyWith(fontFamily: AppText.family),
        icon: const Icon(Icons.expand_more_rounded, color: AppColors.primary),
        decoration: const InputDecoration(),
        hint: Text(
          selectedPlanName ?? 'Select plan',
          overflow: TextOverflow.ellipsis,
          style: selectedPlanName == null
              ? AppText.body.copyWith(color: AppColors.hint)
              : AppText.body,
        ),
        items: [
          for (final plan in plans)
            DropdownMenuItem(
              value: plan.id,
              child: Text('${planLabel(plan)} - \u20B9${plan.price ?? 0}',
                  overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (value) {
          final plan = plans.firstWhere((p) => p.id == value);
          setState(() {
            selectedPlanId = plan.id;
            selectedPlanName = plan.planName;
          });
        },
        validator: (value) => (value ?? '').isEmpty && (selectedPlanId ?? '').isEmpty
            ? 'Please select a plan'
            : null,
      ),
    );
  }

  // ---------------------------------------------------------------- more details

  Widget _more() => AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              expanded: _moreOpen,
              child: AppListRow(
                title: 'More details (optional)',
                detail: 'Email, age, Aadhaar',
                trailing: Icon(
                    _moreOpen ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                    color: AppColors.primary),
                onTap: () => setState(() => _moreOpen = !_moreOpen),
              ),
            ),
            // Closed fields keep their text and are still checked, but the
            // keyboard's Next does not go to them.
            ExcludeFocus(
              excluding: !_moreOpen,
              child: Visibility(
                visible: _moreOpen,
                maintainState: true,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(AppGap.l, 0, AppGap.l, AppGap.l),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppTextField(
                        label: 'Email address',
                        hint: 'Enter email address',
                        controller: emailController,
                        keyboardType: TextInputType.emailAddress,
                        validator: _emailMistake,
                      ),
                      const SizedBox(height: AppGap.l),
                      AppTextField(
                        label: 'Age',
                        hint: 'Enter age',
                        controller: ageController,
                        keyboardType: TextInputType.number,
                      ),
                      const SizedBox(height: AppGap.l),
                      AppTextField(
                        label: 'Aadhaar number',
                        hint: 'Enter Aadhaar number',
                        controller: aadhaarController,
                        keyboardType: TextInputType.number,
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

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../../widgets/ui.dart';
import '../../../../models/gym_plan_response.dart';
import '../../../../models/plan_choices.dart';
import '../cubit/plan_cubit.dart';
import '../cubit/plan_state.dart';

final _rupees = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '\u20B9',
  decimalDigits: 0,
);

/// Create a plan, or edit one (opened with [plan]). A new plan is one of the fixed
/// lengths, each once, and is named after it. After saving it goes back; the page
/// that opened it reloads the plans.
class AddPlanPage extends StatefulWidget {
  final GymPlan? plan;

  const AddPlanPage({super.key, this.plan});

  @override
  State<AddPlanPage> createState() => _AddPlanPageState();
}

class _AddPlanPageState extends State<AddPlanPage> {
  bool get isEdit => widget.plan != null;

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final priceController = TextEditingController();
  final descriptionController = TextEditingController();
  bool _saving = false;

  /// The chosen length; null until the gym's plans are known (then the first free one).
  int? months;

  /// Lengths the gym already offers. Null while loading.
  Set<int>? _used;

  @override
  void initState() {
    super.initState();
    if (isEdit) {
      months = widget.plan?.durationInMonths ?? 1;
      priceController.text = widget.plan?.price?.toString() ?? '';
      descriptionController.text = widget.plan?.description ?? '';
    } else {
      // After the first frame: the page must be listening for the answer.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.read<PlanCubit>().getAllPlans();
      });
    }
    priceController.addListener(() => setState(() {}));
  }

  void _plansLoaded(PlanDetailsLoaded state) {
    final used = {
      for (final p in state.plans.data ?? <GymPlan>[])
        if (p.isActive != false) p.durationInMonths ?? 1,
    };
    setState(() {
      _used = used;
      if (months == null || used.contains(months)) {
        months = planChoices.keys.where((m) => !used.contains(m)).firstOrNull;
      }
    });
  }

  bool get _allAdded => !isEdit && _used != null && planChoices.keys.every(_used!.contains);

  @override
  void dispose() {
    priceController.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  int? get _price => int.tryParse(priceController.text.trim());

  /// An older plan keeps its own name.
  String get _name => widget.plan?.planName ?? planChoices[months] ?? '';

  String get _length => months == 1 ? '1 month' : '$months months';

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final months = this.months;
    if (!validateAndShow(_formKey) || months == null) return;

    final name = _name;
    final price = _price!;
    final description = descriptionController.text.trim();

    final ok = await confirmDialog(
      context,
      title: isEdit ? 'Save changes to this plan?' : 'Create this plan?',
      text: '$name: ${_rupees.format(price)} for $_length.\n\n'
          '${isEdit ? 'Members pay this amount from the next time you add or renew them. Past payments stay as they are.' : 'Please check the price and the length: members pay this amount when you add or renew them.'}',
      yes: isEdit ? 'Save' : 'Create',
      no: 'Go back',
    );
    if (!ok || !mounted) return;

    setState(() => _saving = true);
    final cubit = context.read<PlanCubit>();
    if (isEdit) {
      cubit.updatePlan(
        id: widget.plan?.id ?? '',
        planName: name,
        durationInMonths: months,
        price: price,
        description: description,
      );
    } else {
      cubit.createPlan(
        planName: name,
        durationInMonths: months,
        price: price,
        description: description,
      );
    }
  }

  String _clean(String m) =>
      m.startsWith('Exception:') ? m.substring(10).trim() : m;

  @override
  Widget build(BuildContext context) {
    return BlocListener<PlanCubit, PlanState>(
      listener: (context, state) {
        if (!isEdit && !_saving) {
          if (state is PlanDetailsLoaded) _plansLoaded(state);
          // Not known which lengths are free: offer all, the server refuses a double.
          if (state is PlanDetailsError && _used == null) {
            setState(() {
              _used = {};
              months ??= planChoices.keys.first;
            });
          }
        }
        if (!_saving) return;
        if (state is PlanCreateSuccess || state is PlanUpdateSuccess) {
          _saving = false;
          final msg = state is PlanCreateSuccess
              ? state.message
              : (state as PlanUpdateSuccess).message;
          showAppMessage(context, msg);
          Navigator.pop(context, true);
        }
        if (state is PlanCreateError || state is PlanUpdateError) {
          final msg = state is PlanCreateError
              ? state.message
              : (state as PlanUpdateError).message;
          setState(() => _saving = false);
          showAppMessage(context, _clean(msg), failed: true);
        }
      },
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          appBar: AppBar(title: Text(isEdit ? 'Edit plan' : 'New plan')),
          bottomNavigationBar: BottomAction(
            child: AppButton(
              isEdit ? 'Save plan' : 'Create plan',
              busy: _saving,
              // Not the Future: the button waits for the server, not for the question.
              onPressed: months == null
                  ? null
                  : () {
                      _submit();
                    },
            ),
          ),
          body: Form(
            key: _formKey,
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding:
                  const EdgeInsets.fromLTRB(AppGap.page, AppGap.s, AppGap.page, AppGap.xl),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_allAdded) ...[
                        const AppNote('All plans are already added. Go back to edit one.',
                            status: Status.attention),
                        const SizedBox(height: AppGap.m),
                      ],
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (isEdit)
                              LockedField('Length', _length)
                            else
                              FieldLabel('Length',
                                  child: Column(
                                      children: [for (final m in planChoices.keys) _choice(m)])),
                            const SizedBox(height: AppGap.l),
                            AppTextField(
                              label: 'Price',
                              hint: 'e.g. 1500',
                              prefix: '\u20B9 ',
                              controller: priceController,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(7),
                              ],
                              validator: (v) =>
                                  (v ?? '').trim().isEmpty ? 'Enter the price' : null,
                            ),
                            const SizedBox(height: AppGap.l),
                            AppTextField(
                              label: 'Description (optional)',
                              hint: 'e.g. Includes cardio and a diet chart',
                              controller: descriptionController,
                              capitalization: TextCapitalization.sentences,
                              maxLines: 3,
                              maxLength: 200,
                            ),
                          ],
                        ),
                      ),
                      if (isEdit) ...[
                        const SizedBox(height: AppGap.m),
                        const AppNote(
                          'A new price counts from the next time you add or renew a member. '
                          'Past payments stay as they are. The length can\'t be changed.',
                        ),
                      ],
                      const SizedBox(height: AppGap.m),
                      _summary(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _choice(int m) {
    final added = _used?.contains(m) ?? false;
    final selected = months == m;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppGap.s),
      child: Material(
        color: selected
            ? AppColors.primaryLight
            : added
                ? AppColors.inputFill
                : AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          side: BorderSide(
              color: selected ? AppColors.primary : AppColors.border, width: selected ? 1.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          dense: true,
          enabled: _used != null && !added,
          selected: selected,
          onTap: () => setState(() => months = m),
          leading: Icon(
            added
                ? Icons.check_circle_rounded
                : selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
            color: selected ? AppColors.primary : AppColors.hint,
          ),
          title: Text(
            planChoices[m]!,
            style: AppText.bodyBold.copyWith(
                color: selected
                    ? AppColors.primaryDark
                    : added
                        ? AppColors.textSecondary
                        : AppColors.textPrimary),
          ),
          trailing: added ? const Text('Added', style: AppText.detail) : null,
        ),
      ),
    );
  }

  Widget _summary() {
    final price = _price;
    final months = this.months;
    if (months == null) return const SizedBox.shrink();
    final perMonth = (price != null && months > 1 && price > 0)
        ? ' \u00B7 ${_rupees.format((price / months).round())} / month'
        : '';
    return AppNote(
      price == null
          ? 'Enter a price \u00B7 $_length'
          : '${_rupees.format(price)} for $_length$perMonth',
      title: _name,
      status: price == null ? Status.neutral : Status.good,
      icon: Icons.card_membership_rounded,
    );
  }
}

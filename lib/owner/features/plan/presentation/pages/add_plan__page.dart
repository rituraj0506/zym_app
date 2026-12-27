import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import 'package:zymmanagement/theme/app_colors.dart';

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
    if (!_formKey.currentState!.validate() || months == null) return;

    final name = _name;
    final price = _price!;
    final description = descriptionController.text.trim();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isEdit ? 'Save changes to this plan?' : 'Create this plan?',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              '${_rupees.format(price)} for $_length',
              style: const TextStyle(fontSize: 15),
            ),
            const SizedBox(height: 12),
            Text(
              isEdit
                  ? 'Members pay this amount from the next time you add or renew them. Past payments stay as they are.'
                  : 'Please check the price and the length: members pay this amount when you add or renew them.',
              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Go back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: Text(isEdit ? 'Save' : 'Create'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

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
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(msg)));
          Navigator.pop(context, true);
        }
        if (state is PlanCreateError || state is PlanUpdateError) {
          final msg = state is PlanCreateError
              ? state.message
              : (state as PlanUpdateError).message;
          setState(() => _saving = false);
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(_clean(msg))));
        }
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
            title: Text(
              isEdit ? 'Edit plan' : 'New plan',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          body: Form(
            key: _formKey,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                  children: [
                    if (isEdit)
                      _note(
                        'A new price counts from the next time you add or renew a member. '
                        'Past payments stay as they are. The length can\'t be changed.',
                      ),
                    if (_allAdded)
                      _note(
                        'All plans are already added. Go back to edit one.',
                      ),
                    _card([
                      _label('Length'),
                      if (isEdit)
                        Text(
                          _length,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        )
                      else
                        for (final m in planChoices.keys) _choice(m),
                      const SizedBox(height: 18),
                      _label('Price'),
                      TextFormField(
                        controller: priceController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(7),
                        ],
                        style: const TextStyle(fontSize: 15),
                        validator: (v) {
                          if ((v ?? '').trim().isEmpty)
                            return 'Enter the price';
                          if (int.tryParse(v!.trim()) == null)
                            return 'Enter a number';
                          return null;
                        },
                        decoration: _decoration(
                          hint: 'e.g. 1500',
                          prefix: '\u20B9 ',
                        ),
                      ),
                      const SizedBox(height: 18),
                      _label('Description', optional: true),
                      TextFormField(
                        controller: descriptionController,
                        maxLines: 3,
                        maxLength: 200,
                        textCapitalization: TextCapitalization.sentences,
                        style: const TextStyle(fontSize: 15),
                        decoration: _decoration(
                          hint: 'e.g. Includes cardio and a diet chart',
                        ),
                      ),
                    ]),
                    const SizedBox(height: 14),
                    _summary(),
                  ],
                ),
              ),
            ),
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
              child: SizedBox(
                height: 50,
                child: FilledButton(
                  onPressed: _saving || months == null ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    disabledBackgroundColor: AppColors.primary.withValues(
                      alpha: .5,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _saving
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          isEdit ? 'Save plan' : 'Create plan',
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
  }

  Widget _choice(int m) {
    final added = _used?.contains(m) ?? false;
    final selected = months == m;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected
            ? AppColors.primaryLight
            : added
            ? AppColors.inputFill
            : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          dense: true,
          enabled: _used != null && !added,
          selected: selected,
          selectedColor: AppColors.primary,
          onTap: () => setState(() => months = m),
          leading: Icon(
            added
                ? Icons.check_circle_rounded
                : selected
                ? Icons.radio_button_checked_rounded
                : Icons.radio_button_off_rounded,
            size: 22,
          ),
          title: Text(
            planChoices[m]!,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          trailing: added
              ? const Text('Added', style: TextStyle(fontSize: 13))
              : null,
        ),
      ),
    );
  }

  Widget _summary() {
    final price = _price;
    final months = this.months;
    if (months == null) return const SizedBox.shrink();
    final perMonth = (price != null && months > 1 && price > 0)
        ? '  \u00B7  ${_rupees.format((price / months).round())} / month'
        : '';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.card_membership_rounded, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _name,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  price == null
                      ? 'Enter a price  \u00B7  $_length'
                      : '${_rupees.format(price)} for $_length$perMonth',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _note(String text) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFFFFBEB),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFFDE68A)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.info_outline_rounded,
          color: Color(0xFFD97706),
          size: 19,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 12.5, color: Color(0xFF92400E)),
          ),
        ),
      ],
    ),
  );

  Widget _card(List<Widget> children) => Container(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.border.withValues(alpha: .7)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );

  Widget _label(String text, {bool optional = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text.rich(
      TextSpan(
        text: text,
        children: [
          if (optional)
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
  );

  InputDecoration _decoration({required String hint, String? prefix}) =>
      InputDecoration(
        hintText: hint,
        prefixText: prefix,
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
          borderSide: BorderSide(color: AppColors.border.withValues(alpha: .9)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFDC2626)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFDC2626), width: 1.4),
        ),
      );
}

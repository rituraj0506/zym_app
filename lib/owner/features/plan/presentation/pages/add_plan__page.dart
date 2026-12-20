import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import 'package:zymmanagement/theme/app_colors.dart';

import '../../../../models/gym_plan_response.dart';
import '../cubit/plan_cubit.dart';
import '../cubit/plan_state.dart';

final _rupees = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '\u20B9',
  decimalDigits: 0,
);

/// Create a plan, or edit one (opened with [plan]). After saving it goes
/// back; the page that opened it reloads the plans.
class AddPlanPage extends StatefulWidget {
  final GymPlan? plan;

  const AddPlanPage({super.key, this.plan});

  @override
  State<AddPlanPage> createState() => _AddPlanPageState();
}

class _AddPlanPageState extends State<AddPlanPage> {
  bool get isEdit => widget.plan != null;

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final planNameController = TextEditingController();
  final priceController = TextEditingController();
  final descriptionController = TextEditingController();
  int months = 1;
  bool _saving = false;

  static const _quickMonths = [1, 3, 6, 12];

  @override
  void initState() {
    super.initState();
    if (isEdit) {
      planNameController.text = widget.plan?.planName ?? '';
      months = (widget.plan?.durationInMonths ?? 1).clamp(1, 12);
      priceController.text = widget.plan?.price?.toString() ?? '';
      descriptionController.text = widget.plan?.description ?? '';
    }
    for (final c in [planNameController, priceController]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    planNameController.dispose();
    priceController.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  int? get _price => int.tryParse(priceController.text.trim());

  /// Suggest a name from the length while the owner has not typed one.
  String get _suggestedName => switch (months) {
    1 => '1 Month',
    3 => 'Quarterly',
    6 => 'Half Yearly',
    12 => 'Annual',
    _ => '$months Months',
  };

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (planNameController.text.trim().isEmpty) {
      planNameController.text = _suggestedName;
    }
    if (!_formKey.currentState!.validate()) return;

    final name = planNameController.text.trim();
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
              '${_rupees.format(price)} for ${months == 1 ? '1 month' : '$months months'}',
              style: const TextStyle(fontSize: 15),
            ),
            const SizedBox(height: 12),
            const Text(
              'Please check the price and the length: members pay this amount when you add or renew them.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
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
                        'If members are already on this plan, its price and length can\'t be '
                        'changed (their records would no longer match). Create a new plan instead; '
                        'you can still change the name and description.',
                      ),
                    _card([
                      _label('Length'),
                      Row(
                        children: [
                          for (final m in _quickMonths) ...[
                            if (m != _quickMonths.first)
                              const SizedBox(width: 8),
                            Expanded(
                              child: ChoiceChip(
                                label: SizedBox(
                                  width: double.infinity,
                                  child: Text(
                                    m == 1 ? '1 mo' : '$m mo',
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                selected: months == m,
                                showCheckmark: false,
                                labelPadding: EdgeInsets.zero,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                onSelected: (_) => setState(() => months = m),
                                selectedColor: AppColors.primaryLight,
                                backgroundColor: Colors.white,
                                labelStyle: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: months == m
                                      ? AppColors.primary
                                      : AppColors.textPrimary,
                                ),
                                side: BorderSide(
                                  color: months == m
                                      ? AppColors.primary
                                      : AppColors.border,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 12),
                      _monthsStepper(),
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
                      _label('Plan name'),
                      TextFormField(
                        controller: planNameController,
                        textCapitalization: TextCapitalization.words,
                        maxLength: 40,
                        style: const TextStyle(fontSize: 15),
                        validator: (v) => (v ?? '').trim().isEmpty
                            ? 'Enter a plan name'
                            : null,
                        decoration: _decoration(hint: _suggestedName),
                      ),
                      const SizedBox(height: 6),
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
                  onPressed: _saving ? null : _submit,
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

  Widget _monthsStepper() {
    Widget btn(IconData icon, VoidCallback? onTap, String tip) =>
        IconButton.outlined(
          tooltip: tip,
          onPressed: onTap,
          icon: Icon(icon, size: 18),
          style: IconButton.styleFrom(
            side: const BorderSide(color: AppColors.border),
          ),
        );
    return Row(
      children: [
        btn(
          Icons.remove_rounded,
          months > 1 ? () => setState(() => months--) : null,
          'One month less',
        ),
        Expanded(
          child: Text(
            months == 1 ? '1 month' : '$months months',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        btn(
          Icons.add_rounded,
          months < 12 ? () => setState(() => months++) : null,
          'One month more',
        ),
      ],
    );
  }

  Widget _summary() {
    final price = _price;
    final name = planNameController.text.trim().isEmpty
        ? _suggestedName
        : planNameController.text.trim();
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
                  name,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  price == null
                      ? 'Enter a price  \u00B7  ${months == 1 ? '1 month' : '$months months'}'
                      : '${_rupees.format(price)} for ${months == 1 ? '1 month' : '$months months'}$perMonth',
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

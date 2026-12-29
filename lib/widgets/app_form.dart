import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';

/// The name above a field, and a help text under it.
class FieldLabel extends StatelessWidget {
  final String label;
  final String? help;
  final Widget child;

  const FieldLabel(this.label, {super.key, this.help, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: AppText.detail.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        child,
        if (help != null) ...[
          const SizedBox(height: 6),
          Text(help!, style: AppText.detail),
        ],
      ],
    );
  }
}

/// A text field of a form, with its name above it.
class AppTextField extends StatelessWidget {
  final String label;
  final String hint;
  final String? help;
  final TextEditingController controller;
  final TextInputType? keyboardType;
  final TextCapitalization capitalization;
  final List<TextInputFormatter>? inputFormatters;
  final int maxLines;
  final String? Function(String?)? validator;

  const AppTextField(
      {super.key,
      required this.label,
      required this.hint,
      required this.controller,
      this.help,
      this.keyboardType,
      this.capitalization = TextCapitalization.none,
      this.inputFormatters,
      this.maxLines = 1,
      this.validator});

  @override
  Widget build(BuildContext context) {
    return FieldLabel(
      label,
      help: help,
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        textCapitalization: capitalization,
        textInputAction: maxLines == 1 ? TextInputAction.next : null,
        inputFormatters: inputFormatters,
        maxLines: maxLines,
        validator: validator,
        // Not while typing: a number isn't wrong before it is finished.
        autovalidateMode: AutovalidateMode.onUnfocus,
        style: AppText.body,
        decoration: InputDecoration(hintText: hint, errorMaxLines: 2),
      ),
    );
  }
}

/// A date of a form: a tap opens the calendar. With [onClear] it can be emptied.
class AppDateField extends StatelessWidget {
  final String label;
  final String hint;
  final DateTime? value;

  /// The day the calendar opens on while there is no [value].
  final DateTime opensOn;
  final DateTime first;
  final DateTime last;
  final ValueChanged<DateTime> onChanged;
  final VoidCallback? onClear;
  final String? Function(DateTime?)? validator;

  const AppDateField(
      {super.key,
      required this.label,
      required this.hint,
      required this.value,
      required this.opensOn,
      required this.first,
      required this.last,
      required this.onChanged,
      this.onClear,
      this.validator});

  Future<void> _pick(BuildContext context, FormFieldState<DateTime> field) async {
    FocusScope.of(context).unfocus();
    // The calendar refuses to open on a day outside its range.
    var start = value ?? opensOn;
    if (start.isBefore(first)) start = first;
    if (start.isAfter(last)) start = last;
    final picked = await showDatePicker(
        context: context, initialDate: start, firstDate: first, lastDate: last);
    if (picked == null || !context.mounted) return;
    onChanged(picked);
    field.didChange(picked);
  }

  @override
  Widget build(BuildContext context) {
    return FieldLabel(
      label,
      child: FormField<DateTime>(
        initialValue: value,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        validator: validator == null ? null : (_) => validator!(value),
        builder: (field) => Semantics(
          button: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.field),
            onTap: () => _pick(context, field),
            child: InputDecorator(
              decoration: InputDecoration(
                errorText: field.errorText,
                errorMaxLines: 2,
                suffixIcon: value != null && onClear != null
                    ? IconButton(
                        tooltip: 'Clear',
                        onPressed: onClear,
                        icon: const Icon(Icons.close_rounded, size: 20),
                      )
                    : const Icon(Icons.calendar_today_rounded,
                        size: 20, color: AppColors.primary),
              ),
              child: Text(
                value == null ? hint : DateFormat('d MMM yyyy').format(value!.toLocal()),
                style: value == null
                    ? AppText.body.copyWith(color: AppColors.hint)
                    : AppText.body,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One of two or three, side by side: "New member" or "Already a member".
class ChoiceCards<T> extends StatelessWidget {
  /// The value, its name, and what it means if that isn't clear.
  final List<(T, String, String?)> options;
  final T selected;
  final ValueChanged<T> onChanged;

  const ChoiceCards(
      {super.key, required this.options, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, option) in options.indexed) ...[
            if (i > 0) const SizedBox(width: AppGap.s),
            Expanded(child: _card(option)),
          ],
        ],
      ),
    );
  }

  Widget _card((T, String, String?) option) {
    final (value, title, text) = option;
    final on = value == selected;
    return Semantics(
      button: true,
      selected: on,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: on ? AppColors.primaryLight : AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          side: BorderSide(
              color: on ? AppColors.primary : AppColors.border, width: on ? 1.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onChanged(value),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: EdgeInsets.all(text == null ? AppGap.s : AppGap.m),
              child: Column(
                mainAxisAlignment:
                    text == null ? MainAxisAlignment.center : MainAxisAlignment.start,
                crossAxisAlignment:
                    text == null ? CrossAxisAlignment.center : CrossAxisAlignment.start,
                children: [
                  Text(title,
                      textAlign: text == null ? TextAlign.center : null,
                      style: AppText.bodyBold.copyWith(
                          color: on ? AppColors.primaryDark : AppColors.textPrimary)),
                  if (text != null) Text(text, style: AppText.detail),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

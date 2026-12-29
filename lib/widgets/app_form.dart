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

/// Checks every field, and brings the first one with a mistake into view: it may
/// be far up. True when all are right.
bool validateAndShow(GlobalKey<FormState> form) {
  final wrong = form.currentState!.validateGranularly();
  if (wrong.isEmpty) return true;
  WidgetsBinding.instance.addPostFrameCallback((_) {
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

/// A value that can't be changed here; [help] says why.
class LockedField extends StatelessWidget {
  final String label;
  final String value;
  final String? help;

  const LockedField(this.label, this.value, {super.key, this.help});

  @override
  Widget build(BuildContext context) {
    return FieldLabel(
      label,
      help: help,
      child: InputDecorator(
        decoration: const InputDecoration(
          fillColor: AppColors.divider,
          suffixIcon: Icon(Icons.lock_outline_rounded, size: 20, color: AppColors.textSecondary),
        ),
        child: Text(value, style: AppText.body),
      ),
    );
  }
}

/// A text field of a form, with its name above it.
class AppTextField extends StatelessWidget {
  final String label;
  final String? hint;
  final String? help;

  /// Stands before the text, such as "\u20B9 ".
  final String? prefix;
  final TextEditingController controller;
  final TextInputType? keyboardType;
  final TextCapitalization capitalization;
  final List<TextInputFormatter>? inputFormatters;
  final int maxLines;
  final int? maxLength;
  final String? Function(String?)? validator;

  const AppTextField(
      {super.key,
      required this.label,
      required this.controller,
      this.hint,
      this.help,
      this.prefix,
      this.keyboardType,
      this.capitalization = TextCapitalization.none,
      this.inputFormatters,
      this.maxLines = 1,
      this.maxLength,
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
        maxLength: maxLength,
        validator: validator,
        // Not while typing: a number isn't wrong before it is finished.
        autovalidateMode: AutovalidateMode.onUnfocus,
        style: AppText.body,
        decoration: InputDecoration(hintText: hint, prefixText: prefix, errorMaxLines: 2),
      ),
    );
  }
}

/// A password, hidden until the eye is pressed. The [last] one of a form sends it.
class AppPasswordField extends StatefulWidget {
  final String label;
  final String? hint;
  final TextEditingController controller;
  final String? Function(String?)? validator;
  final bool last;
  final VoidCallback? onSubmitted;

  const AppPasswordField(
      {super.key,
      required this.label,
      required this.controller,
      this.hint,
      this.validator,
      this.last = false,
      this.onSubmitted});

  @override
  State<AppPasswordField> createState() => _AppPasswordFieldState();
}

class _AppPasswordFieldState extends State<AppPasswordField> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    return FieldLabel(
      widget.label,
      child: TextFormField(
        controller: widget.controller,
        obscureText: !_shown,
        enableSuggestions: false,
        autocorrect: false,
        textInputAction: widget.last ? TextInputAction.done : TextInputAction.next,
        onFieldSubmitted: (_) => widget.onSubmitted?.call(),
        validator: widget.validator,
        autovalidateMode: AutovalidateMode.onUnfocus,
        style: AppText.body,
        decoration: InputDecoration(
          hintText: widget.hint,
          errorMaxLines: 2,
          suffixIcon: IconButton(
            tooltip: _shown ? 'Hide password' : 'Show password',
            onPressed: () => setState(() => _shown = !_shown),
            icon: Icon(_shown ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                size: 20, color: AppColors.textSecondary),
          ),
        ),
      ),
    );
  }
}

/// One of several short choices, in as many lines as they need.
class AppChips<T> extends StatelessWidget {
  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onChanged;

  const AppChips(
      {super.key, required this.options, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: AppGap.s,
        children: [
          for (final (value, name) in options)
            ChoiceChip(
              label: Text(name),
              selected: value == selected,
              onSelected: (_) {
                if (value != selected) onChanged(value);
              },
              showCheckmark: false,
              labelStyle: AppText.detail.copyWith(
                  fontFamily: AppText.family,
                  fontWeight: FontWeight.w700,
                  color: value == selected ? Colors.white : AppColors.textPrimary),
              backgroundColor: AppColors.card,
              selectedColor: AppColors.primary,
              side: BorderSide(
                  color: value == selected ? AppColors.primary : AppColors.border),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.field)),
              materialTapTargetSize: MaterialTapTargetSize.padded,
            ),
        ],
      );
}

/// A field that opens something to choose from (a calendar, a clock) instead of
/// the keyboard. With [onClear] it can be emptied.
class AppPickField extends StatelessWidget {
  final String label;
  final String hint;

  /// What was chosen; null while nothing is.
  final String? text;
  final IconData icon;

  /// Opens the choice; true when something was chosen.
  final Future<bool> Function(BuildContext context) onPick;
  final VoidCallback? onClear;
  final String? Function()? validator;

  const AppPickField(
      {super.key,
      required this.label,
      required this.hint,
      required this.text,
      required this.icon,
      required this.onPick,
      this.onClear,
      this.validator});

  @override
  Widget build(BuildContext context) {
    return FieldLabel(
      label,
      child: FormField<void>(
        autovalidateMode: AutovalidateMode.onUserInteraction,
        validator: (_) => validator?.call(),
        builder: (field) => Semantics(
          button: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.field),
            onTap: () async {
              FocusScope.of(context).unfocus();
              if (await onPick(context) && field.mounted) field.didChange(null);
            },
            child: InputDecorator(
              decoration: InputDecoration(
                errorText: field.errorText,
                errorMaxLines: 2,
                suffixIcon: text != null && onClear != null
                    ? IconButton(
                        tooltip: 'Clear',
                        onPressed: onClear,
                        icon: const Icon(Icons.close_rounded, size: 20),
                      )
                    : Icon(icon, size: 20, color: AppColors.primary),
              ),
              child: Text(
                text ?? hint,
                style: text == null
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

/// A date of a form: a tap opens the calendar.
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

  Future<bool> _pick(BuildContext context) async {
    // The calendar refuses to open on a day outside its range.
    var start = value ?? opensOn;
    if (start.isBefore(first)) start = first;
    if (start.isAfter(last)) start = last;
    final picked = await showDatePicker(
        context: context, initialDate: start, firstDate: first, lastDate: last);
    if (picked == null || !context.mounted) return false;
    onChanged(picked);
    return true;
  }

  @override
  Widget build(BuildContext context) => AppPickField(
        label: label,
        hint: hint,
        text: value == null ? null : DateFormat('d MMM yyyy').format(value!.toLocal()),
        icon: Icons.calendar_today_rounded,
        onPick: _pick,
        onClear: onClear,
        validator: () => validator?.call(value),
      );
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

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';

/// Title of a bottom bar tab, a detail under it, and actions at the end.
class PageHeader extends StatelessWidget {
  final String title;
  final String detail;
  final List<Widget> actions;

  const PageHeader(this.title, {super.key, required this.detail, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Semantics(
                    header: true, child: Text(title, maxLines: 1, style: AppText.title)),
              ),
              Text(detail, style: AppText.detail),
            ],
          ),
        ),
        for (final action in actions) ...[const SizedBox(width: AppGap.s), action],
      ],
    );
  }
}

/// Search box with a clear button while there is text in it.
class AppSearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  /// Called after the text is cleared; without it [onChanged] gets ''.
  final VoidCallback? onClear;

  const AppSearchField(
      {super.key,
      required this.controller,
      required this.hint,
      required this.onChanged,
      this.onClear});

  void _clear(BuildContext context) {
    controller.clear();
    FocusScope.of(context).unfocus();
    onClear == null ? onChanged('') : onClear!();
  }

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: BorderSide(color: color, width: width),
        );
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: AppText.body,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: AppText.body.copyWith(color: AppColors.hint),
          prefixIcon: const Icon(Icons.search_rounded, color: AppColors.hint),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear',
                  onPressed: () => _clear(context),
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
          filled: true,
          fillColor: AppColors.card,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          enabledBorder: border(AppColors.border, 1),
          focusedBorder: border(AppColors.primary, 1.5),
        ),
      ),
    );
  }
}

/// Small outlined button in a header or on a card, with an icon.
class SmallButton extends StatelessWidget {
  final String label;
  final Widget icon;
  final VoidCallback? onPressed;

  const SmallButton(this.label, {super.key, required this.icon, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: icon,
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.textPrimary,
        backgroundColor: AppColors.card,
        side: const BorderSide(color: AppColors.border),
        minimumSize: const Size(64, 44),
        padding: const EdgeInsets.symmetric(horizontal: AppGap.m),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.field)),
      ),
    );
  }
}

/// The main button of a form, always in view. As a Scaffold's bottomNavigationBar
/// it moves up with the keyboard, and messages show above it instead of over it.
class BottomAction extends StatelessWidget {
  final Widget child;
  const BottomAction({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(AppGap.page, AppGap.s, AppGap.page, AppGap.m),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: child),
        ),
      ),
    );
  }
}

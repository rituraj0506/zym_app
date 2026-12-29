import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';

enum _Kind { main, soft, danger }

/// The app's button. While [busy], or while the Future returned by [onPressed]
/// runs, it shows a spinner and can't be pressed again.
class AppButton extends StatefulWidget {
  final String label;
  final IconData? icon;

  /// In the place of [icon], for one that isn't an [IconData] (WhatsApp).
  final Widget? iconWidget;
  final FutureOr<void> Function()? onPressed;
  final bool busy;

  /// As wide as its place; otherwise as wide as its text.
  final bool wide;
  final _Kind _kind;

  /// The one main action of a screen.
  const AppButton(this.label,
      {super.key, required this.onPressed, this.icon, this.iconWidget, this.busy = false, this.wide = true})
      : _kind = _Kind.main;

  /// Any other action.
  const AppButton.soft(this.label,
      {super.key, required this.onPressed, this.icon, this.iconWidget, this.busy = false, this.wide = false})
      : _kind = _Kind.soft;

  /// Something that removes or stops.
  const AppButton.danger(this.label,
      {super.key, required this.onPressed, this.icon, this.iconWidget, this.busy = false, this.wide = true})
      : _kind = _Kind.danger;

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  bool _running = false;

  Future<void> _press() async {
    // Two quick taps can both arrive before the button is drawn as disabled.
    if (_running) return;
    final result = widget.onPressed!();
    if (result is! Future) return;
    setState(() => _running = true);
    try {
      await result;
    } finally {
      _running = false;
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final (ground, text) = switch (widget._kind) {
      _Kind.main => (AppColors.primary, Colors.white),
      _Kind.soft => (AppColors.primaryLight, AppColors.primaryDark),
      _Kind.danger => (AppColors.error, Colors.white),
    };
    final waiting = widget.busy || _running;
    final off = widget.onPressed == null && !waiting;
    final label = Text(widget.label, textAlign: TextAlign.center);

    return Semantics(
      label: waiting ? 'Please wait' : null,
      child: FilledButton(
        onPressed: waiting || off ? null : _press,
        style: FilledButton.styleFrom(
          backgroundColor: ground,
          foregroundColor: text,
          // Waiting keeps its colour; only a button that can't be used turns grey.
          disabledBackgroundColor: off ? AppColors.border : ground,
          disabledForegroundColor: off ? AppColors.textSecondary : text,
          minimumSize: Size(widget.wide ? double.infinity : 64, widget.wide ? 52 : 44),
          padding: const EdgeInsets.symmetric(horizontal: AppGap.l, vertical: 10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (waiting) ...[
              SizedBox(
                height: 18,
                width: 18,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: text),
              ),
              const SizedBox(width: AppGap.s),
            ] else if (widget.icon != null || widget.iconWidget != null) ...[
              widget.iconWidget ?? Icon(widget.icon, size: 20),
              const SizedBox(width: AppGap.s),
            ],
            Flexible(child: label),
          ],
        ),
      ),
    );
  }
}

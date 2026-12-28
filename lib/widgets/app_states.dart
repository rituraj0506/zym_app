import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import 'app_button.dart';

/// What a screen shows while its data is on the way.
class LoadingView extends StatelessWidget {
  final String? text;
  const LoadingView({super.key, this.text});

  @override
  Widget build(BuildContext context) => _Centered(children: [
        const CircularProgressIndicator(color: AppColors.primary),
        if (text != null) ...[
          const SizedBox(height: AppGap.l),
          Text(text!, textAlign: TextAlign.center, style: AppText.detail),
        ],
      ]);
}

/// Nothing here yet: says so, and offers the next step.
class EmptyView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? text;
  final String? action;
  final FutureOr<void> Function()? onAction;

  const EmptyView(
      {super.key, required this.icon, required this.title, this.text, this.action, this.onAction});

  @override
  Widget build(BuildContext context) => _Centered(children: [
        _RoundIcon(icon, AppColors.primary, AppColors.primaryLight),
        const SizedBox(height: AppGap.l),
        Text(title, textAlign: TextAlign.center, style: AppText.section),
        if (text != null) ...[
          const SizedBox(height: AppGap.xs),
          Text(text!, textAlign: TextAlign.center, style: AppText.detail),
        ],
        if (action != null) ...[
          const SizedBox(height: AppGap.page),
          AppButton.soft(action!, onPressed: onAction),
        ],
      ]);
}

/// Loading failed: a plain text (from app_error.dart) and "Try again".
class ErrorView extends StatelessWidget {
  final String text;
  final FutureOr<void> Function() onRetry;

  const ErrorView(this.text, {super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) => _Centered(children: [
        const _RoundIcon(Icons.cloud_off_rounded, AppColors.error, AppColors.errorBg),
        const SizedBox(height: AppGap.l),
        Text(text, textAlign: TextAlign.center, style: AppText.body),
        const SizedBox(height: AppGap.page),
        AppButton.soft('Try again', icon: Icons.refresh_rounded, onPressed: onRetry),
      ]);
}

class _RoundIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color ground;
  const _RoundIcon(this.icon, this.color, this.ground);

  @override
  Widget build(BuildContext context) => Container(
        height: 64,
        width: 64,
        decoration: BoxDecoration(color: ground, shape: BoxShape.circle),
        child: Icon(icon, size: 30, color: color),
      );
}

/// Centred, and scrolls when a small phone with large text has no room for it.
class _Centered extends StatelessWidget {
  final List<Widget> children;
  const _Centered({required this.children});

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppGap.xl),
          child: Column(mainAxisSize: MainAxisSize.min, children: children),
        ),
      );
}

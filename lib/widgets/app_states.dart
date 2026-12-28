import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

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

/// Grey cards in the place of a list that is on the way. [first] is the height
/// of a larger card on top, if the screen has one.
class LoadingList extends StatelessWidget {
  final int rows;
  final double rowHeight;
  final double? first;
  final double top;

  const LoadingList({super.key, this.rows = 7, this.rowHeight = 72, this.first, this.top = 0});

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Loading',
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(AppGap.page, top, AppGap.page, AppGap.xl),
          children: [
            for (final height in [?first, for (var i = 0; i < rows; i++) rowHeight])
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Shimmer.fromColors(
                  baseColor: AppColors.border,
                  highlightColor: AppColors.background,
                  child: Container(
                    height: height,
                    decoration: BoxDecoration(
                        color: Colors.white, borderRadius: BorderRadius.circular(AppRadius.card)),
                  ),
                ),
              ),
          ],
        ),
      );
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

/// Loading failed: what failed, a plain text why (from app_error.dart), and
/// "Try again".
class ErrorView extends StatelessWidget {
  final String? title;
  final String text;
  final FutureOr<void> Function() onRetry;

  const ErrorView(this.text, {super.key, this.title, required this.onRetry});

  @override
  Widget build(BuildContext context) => _Centered(children: [
        const _RoundIcon(Icons.cloud_off_rounded, AppColors.error, AppColors.errorBg),
        const SizedBox(height: AppGap.l),
        if (title != null) ...[
          Text(title!, textAlign: TextAlign.center, style: AppText.section),
          const SizedBox(height: AppGap.xs),
        ],
        Text(text,
            textAlign: TextAlign.center, style: title == null ? AppText.body : AppText.detail),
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

/// Centred in its place, and scrolls when there is no room for it. It can always
/// be pulled, so pull-to-refresh works on it too.
class _Centered extends StatelessWidget {
  final List<Widget> children;
  const _Centered({required this.children});

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.all(AppGap.xl),
      child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: children)),
    );
    return LayoutBuilder(
      builder: (_, place) => place.hasBoundedHeight
          ? SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: place.maxHeight),
                child: content,
              ),
            )
          : content, // inside a list, which scrolls itself
    );
  }
}

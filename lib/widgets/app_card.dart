import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';

/// White card with a thin line. With [onTap] the whole card can be pressed.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const AppCard(
      {super.key, required this.child, this.padding = const EdgeInsets.all(AppGap.l), this.onTap});

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.card);
    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
          borderRadius: radius, side: const BorderSide(color: AppColors.border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// A number with its meaning under it, for example "187 / Active members".
class NumberTile extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  const NumberTile(
      {super.key,
      required this.value,
      required this.label,
      this.color = AppColors.textPrimary,
      this.onTap});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, maxLines: 1, style: AppText.title.copyWith(color: color)),
            ),
            const SizedBox(height: 2),
            Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.detail),
          ],
        ),
      ),
    );
  }
}

/// The title above a group, with an optional action such as "See all".
class SectionTitle extends StatelessWidget {
  final String text;
  final String? action;
  final VoidCallback? onAction;

  const SectionTitle(this.text, {super.key, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Semantics(header: true, child: Text(text, style: AppText.section))),
        if (action != null)
          TextButton(
            // Little padding, so the text ends where the cards end.
            style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: AppGap.xs)),
            onPressed: onAction,
            child: Text(action!),
          ),
      ],
    );
  }
}

/// The meaning of a colour: good, attention, bad, or nothing special.
enum Status {
  good(AppColors.success, AppColors.successBg),
  attention(AppColors.warning, AppColors.warningBg),
  bad(AppColors.error, AppColors.errorBg),
  neutral(AppColors.textSecondary, AppColors.divider);

  final Color color;
  final Color ground;
  const Status(this.color, this.ground);
}

/// A small coloured label such as "Active" or "Expired".
class StatusLabel extends StatelessWidget {
  final String text;
  final Status status;

  const StatusLabel(this.text, this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: AppGap.xs),
      decoration: BoxDecoration(
          color: status.ground, borderRadius: BorderRadius.circular(AppRadius.field)),
      child: Text(text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.small.copyWith(color: status.color)),
    );
  }
}

/// A person's initials in a circle.
class InitialsAvatar extends StatelessWidget {
  final String name;
  final double size;

  const InitialsAvatar(this.name, {super.key, this.size = 44});

  /// "Priya Sharma" is PS, "Priya" is P, no name is "?".
  static String of(String name) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2);
    if (words.isEmpty) return '?';
    // characters, not [0]: a letter of an Indian script or an emoji can be several units.
    return words.map((w) => w.characters.first).join().toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        height: size,
        width: size,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(AppGap.s),
        decoration:
            const BoxDecoration(color: AppColors.primaryLight, shape: BoxShape.circle),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(of(name), style: AppText.bodyBold.copyWith(color: AppColors.primaryDark)),
        ),
      ),
    );
  }
}

/// One line of a list: something in front, a title, a detail, something behind.
class AppListRow extends StatelessWidget {
  final String title;
  final String? detail;
  final Color detailColor;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  const AppListRow(
      {super.key,
      required this.title,
      this.detail,
      this.detailColor = AppColors.textSecondary,
      this.leading,
      this.trailing,
      this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppGap.l, vertical: AppGap.m),
          child: Row(
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: AppGap.m)],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.bodyBold),
                    if (detail != null)
                      Text(detail!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.detail.copyWith(color: detailColor)),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: AppGap.m), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}

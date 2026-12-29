import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../utils/photo_config.dart';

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

/// [rows] in one card, with thin lines between them.
class RowsCard extends StatelessWidget {
  final List<Widget> rows;
  const RowsCard(this.rows, {super.key});

  @override
  Widget build(BuildContext context) => AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final (i, row) in rows.indexed) ...[
              if (i > 0) const Divider(height: 1, color: AppColors.border),
              row,
            ],
          ],
        ),
      );
}

/// The violet card with the most important numbers of a screen; its texts are white.
class MainCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;

  const MainCard({super.key, required this.child, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary,
      borderRadius: BorderRadius.circular(AppRadius.main),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(AppGap.page), child: child),
      ),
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

/// Tiles side by side, all as tall as the tallest. [perRow] in each row.
class TileGrid extends StatelessWidget {
  final int perRow;
  final List<Widget> children;

  const TileGrid({super.key, required this.perRow, required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var row = 0; row < children.length; row += perRow) ...[
          if (row > 0) const SizedBox(height: AppGap.m),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = row; i < row + perRow; i++) ...[
                  if (i > row) const SizedBox(width: AppGap.m),
                  Expanded(child: i < children.length ? children[i] : const SizedBox()),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// The title above a group, with an optional [detail] next to it and an
/// optional action such as "See all". As tall with an action as without, so it
/// needs no gap under it.
class SectionTitle extends StatelessWidget {
  final String text;
  final String? detail;
  final String? action;
  final VoidCallback? onAction;

  const SectionTitle(this.text, {super.key, this.detail, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    final title = Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Wrap(
              spacing: AppGap.s,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(text, style: AppText.section),
                if (detail != null) Text(detail!, style: AppText.detail),
              ],
            ),
          ),
        ),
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
    return ConstrainedBox(constraints: const BoxConstraints(minHeight: 48), child: title);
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
  final IconData? icon;

  const StatusLabel(this.text, this.status, {super.key, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: AppGap.xs),
      decoration: BoxDecoration(
          color: status.ground, borderRadius: BorderRadius.circular(AppRadius.field)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: status.color),
            const SizedBox(width: AppGap.xs),
          ],
          Flexible(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.small.copyWith(color: status.color)),
          ),
        ],
      ),
    );
  }
}

/// A person's (or gym's) initials in a circle. A [photo] link is shown only
/// while photos are on (photo_config.dart), with the initials until it loads.
class InitialsAvatar extends StatelessWidget {
  final String name;
  final String? photo;
  final double size;

  const InitialsAvatar(this.name, {super.key, this.photo, this.size = 44});

  /// "Priya Sharma" is PS, "Priya" is PR, no name is "?".
  static String of(String name) {
    final words =
        name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2).toList();
    if (words.isEmpty) return '?';
    // characters, not [0]: a letter of an Indian script or an emoji can be several units.
    return (words.length == 1
            ? words.single.characters.take(2).join()
            : words.map((w) => w.characters.first).join())
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final initials = Container(
      height: size,
      width: size,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(AppGap.s),
      decoration: const BoxDecoration(color: AppColors.primaryLight, shape: BoxShape.circle),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(of(name), style: AppText.bodyBold.copyWith(color: AppColors.primaryDark)),
      ),
    );
    return ExcludeSemantics(
      child: showPhoto(photo)
          ? CircleAvatar(
              radius: size / 2,
              backgroundColor: AppColors.primaryLight,
              foregroundImage:
                  CachedNetworkImageProvider(photo!.replaceAll('127.0.0.1', '10.0.2.2')),
              onForegroundImageError: (_, _) {},
              child: initials,
            )
          : initials,
    );
  }
}

/// One line of a list: something in front, a title, a detail, something [below]
/// it such as labels, something behind.
class AppListRow extends StatelessWidget {
  final String title;
  final String? detail;
  final Color detailColor;
  final Widget? below;
  final EdgeInsetsGeometry padding;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  const AppListRow(
      {super.key,
      required this.title,
      this.detail,
      this.detailColor = AppColors.textSecondary,
      this.below,
      this.padding = const EdgeInsets.symmetric(horizontal: AppGap.l, vertical: AppGap.m),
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
          padding: padding,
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
                    if (below != null)
                      Padding(padding: const EdgeInsets.only(top: 6), child: below),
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

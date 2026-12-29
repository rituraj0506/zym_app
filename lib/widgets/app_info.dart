import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import 'app_card.dart';

/// A coloured box with something to know, and optionally what to do about it.
class AppNote extends StatelessWidget {
  final String text;
  final String? title;
  final Status status;
  final IconData icon;
  final Widget? action;

  const AppNote(this.text,
      {super.key,
      this.title,
      this.status = Status.neutral,
      this.icon = Icons.info_outline_rounded,
      this.action});

  /// Something went wrong; read out at once by a screen reader.
  const AppNote.failed(this.text, {super.key})
      : title = null,
        status = Status.bad,
        icon = Icons.error_outline_rounded,
        action = null;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: status == Status.bad,
      child: Container(
        padding: const EdgeInsets.all(AppGap.m),
        decoration: BoxDecoration(
            color: status.ground, borderRadius: BorderRadius.circular(AppRadius.field)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: status.color),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null)
                    Text(title!, style: AppText.bodyBold.copyWith(color: status.color)),
                  Text(text, style: AppText.detail.copyWith(color: status.color)),
                  if (action != null) ...[const SizedBox(height: AppGap.m), action!],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A name and its value on one line, or under each other when they don't fit.
class DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const DetailRow(this.label, this.value, {super.key, this.color = AppColors.textPrimary});

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppGap.l,
          children: [
            Text(label, style: AppText.detail),
            Text(value, style: AppText.bodyBold.copyWith(color: color)),
          ],
        ),
      ),
    );
  }
}

/// [DetailRow]s in a card, with thin lines between them.
class DetailCard extends StatelessWidget {
  final List<DetailRow> rows;
  const DetailCard(this.rows, {super.key});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: AppGap.l, vertical: AppGap.xs),
      child: Column(
        children: [
          for (final (i, row) in rows.indexed) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.divider),
            row,
          ],
        ],
      ),
    );
  }
}

/// A square button with its name under the icon, for "Call", "WhatsApp", "Edit".
class ActionTile extends StatelessWidget {
  final Widget icon;
  final String label;
  final VoidCallback? onPressed;

  const ActionTile(this.label, {super.key, required this.icon, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final color = onPressed == null ? AppColors.textSecondary : AppColors.primaryDark;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: Material(
        color: onPressed == null ? AppColors.divider : AppColors.primaryLight,
        borderRadius: BorderRadius.circular(AppRadius.field),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppGap.xs, vertical: AppGap.m),
            child: Column(
              children: [
                SizedBox(
                  height: 24,
                  child: Center(
                    child: IconTheme(data: IconThemeData(size: 22, color: color), child: icon),
                  ),
                ),
                const SizedBox(height: AppGap.xs),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label, maxLines: 1, style: AppText.small.copyWith(color: color)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

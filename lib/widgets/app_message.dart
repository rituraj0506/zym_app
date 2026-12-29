import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import 'app_card.dart';
import 'app_info.dart';

/// Short message at the bottom: something was done, it [failed], or it is being
/// done now ([working]).
/// It takes the place of a message that is still showing.
void showAppMessage(BuildContext context, String text,
    {bool failed = false, bool working = false}) {
  final (ground, icon) = failed
      ? (AppColors.error, Icons.error_outline_rounded)
      : working
          ? (AppColors.textPrimary, Icons.hourglass_empty_rounded)
          : (AppColors.success, Icons.check_circle_outline_rounded);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ground,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.field)),
      content: Row(
        children: [
          Icon(icon, color: Colors.white),
          const SizedBox(width: AppGap.m),
          Expanded(child: Text(text)),
        ],
      ),
    ));
}

/// Asks before doing something. True only when [yes] is pressed; closing the
/// dialog in any other way is a no. [warning] stands out above the text.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String text,
  required String yes,
  String? warning,
  String no = 'Cancel',
  bool danger = false,
}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      title: Text(title),
      content: warning == null
          ? Text(text)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppNote(warning, status: Status.bad, icon: Icons.warning_amber_rounded),
                const SizedBox(height: AppGap.m),
                Text(text),
              ],
            ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(no)),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: AppColors.error) : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(yes),
        ),
      ],
    ),
  );
  return answer ?? false;
}

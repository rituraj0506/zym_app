import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';

/// Short message at the bottom: something was done, or it [failed].
/// It takes the place of a message that is still showing.
void showAppMessage(BuildContext context, String text, {bool failed = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: failed ? AppColors.error : AppColors.success,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.field)),
      content: Row(
        children: [
          Icon(failed ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
              color: Colors.white),
          const SizedBox(width: AppGap.m),
          Expanded(child: Text(text)),
        ],
      ),
    ));
}

/// Asks before doing something. True only when [yes] is pressed; closing the
/// dialog in any other way is a no.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String text,
  required String yes,
  String no = 'Cancel',
  bool danger = false,
}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      title: Text(title),
      content: Text(text),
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

import 'package:flutter/material.dart';

import '../theme/app_text.dart';

/// Opens a sheet from the bottom, at most nine tenths of the screen high. With
/// [mustAnswer] only a button in it closes it.
Future<T?> showAppSheet<T>(BuildContext context,
        {required WidgetBuilder builder, bool mustAnswer = false}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      isDismissible: !mustAnswer,
      enableDrag: !mustAnswer,
      showDragHandle: !mustAnswer,
      constraints: BoxConstraints(
          maxWidth: 640, maxHeight: MediaQuery.sizeOf(context).height * 0.9),
      // The drag handle brings its own space.
      builder: (context) => mustAnswer
          ? Padding(padding: const EdgeInsets.only(top: AppGap.l), child: builder(context))
          : builder(context),
    );

/// What is in a sheet: a title, content that scrolls when there is no room, and
/// [bottom] (its button), which stays in view.
class AppSheet extends StatelessWidget {
  final String? title;
  final String? detail;
  final List<Widget> children;
  final Widget? bottom;

  const AppSheet({super.key, this.title, this.detail, required this.children, this.bottom});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      // Above the keyboard
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding:
                    const EdgeInsets.fromLTRB(AppGap.page, AppGap.xs, AppGap.page, AppGap.l),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (title != null)
                      Semantics(header: true, child: Text(title!, style: AppText.title)),
                    if (detail != null) ...[
                      const SizedBox(height: AppGap.xs),
                      Text(detail!, style: AppText.detail),
                    ],
                    if (title != null) const SizedBox(height: AppGap.l),
                    ...children,
                  ],
                ),
              ),
            ),
            if (bottom != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppGap.page, AppGap.s, AppGap.page, AppGap.l),
                child: bottom,
              ),
          ],
        ),
      ),
    );
  }
}

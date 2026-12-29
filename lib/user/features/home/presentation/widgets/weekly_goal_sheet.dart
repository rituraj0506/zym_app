import 'package:flutter/material.dart';

import '../../../../../network/app_error.dart';
import '../../../../../widgets/ui.dart';
import '../../../../api_service/visits_api_service.dart';

/// How many days a week the member wants to come. True after it was saved.
Future<bool> showWeeklyGoalSheet(BuildContext context, int current) async =>
    await showAppSheet<bool>(context, builder: (_) => _WeeklyGoalSheet(current)) ?? false;

class _WeeklyGoalSheet extends StatefulWidget {
  final int current;
  const _WeeklyGoalSheet(this.current);

  @override
  State<_WeeklyGoalSheet> createState() => _WeeklyGoalSheetState();
}

class _WeeklyGoalSheetState extends State<_WeeklyGoalSheet> {
  late int _goal = widget.current;
  String? _failed;

  Future<void> _save() async {
    setState(() => _failed = null);
    try {
      await VisitsApiService.saveWeeklyGoal(_goal);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _failed = errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppSheet(
      title: 'Weekly goal',
      detail: 'How many days a week do you want to come? It counts from this week on.',
      bottom: AppButton('Save goal', onPressed: _save),
      children: [
        AppChips<int>(
          options: [for (var n = 1; n <= 7; n++) (n, n == 1 ? '1 day' : '$n days')],
          selected: _goal,
          onChanged: (n) => setState(() => _goal = n),
        ),
        if (_failed != null) ...[
          const SizedBox(height: AppGap.m),
          AppNote.failed(_failed!),
        ],
      ],
    );
  }
}

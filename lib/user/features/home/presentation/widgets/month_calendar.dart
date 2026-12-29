import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../widgets/ui.dart';

/// One month, weeks from Monday, with the days of a visit filled and today outlined.
class MonthCalendar extends StatelessWidget {
  /// Any day of the month.
  final DateTime month;
  final Set<int> visited;
  final DateTime today;

  const MonthCalendar(
      {super.key, required this.month, required this.visited, required this.today});

  @override
  Widget build(BuildContext context) {
    final before = DateTime(month.year, month.month).weekday - 1;
    final days = DateTime(month.year, month.month + 1, 0).day;
    final thisMonth = today.year == month.year && today.month == month.month;
    final sorted = visited.toList()..sort();

    return Semantics(
      label: '${DateFormat('MMMM yyyy').format(month)}: '
          '${sorted.isEmpty ? 'no visits' : 'visits on ${sorted.join(', ')}'}',
      child: ExcludeSemantics(
        child: Column(
          children: [
            Row(children: [
              for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                Expanded(child: Text(d, textAlign: TextAlign.center, style: AppText.small)),
            ]),
            const SizedBox(height: AppGap.xs),
            for (var first = 1 - before; first <= days; first += 7)
              Row(children: [
                for (var day = first; day < first + 7; day++)
                  Expanded(
                    child: day < 1 || day > days
                        ? const SizedBox()
                        : _Day(day,
                            visited: visited.contains(day),
                            isToday: thisMonth && day == today.day,
                            later: thisMonth && day > today.day),
                  ),
              ]),
          ],
        ),
      ),
    );
  }
}

class _Day extends StatelessWidget {
  final int day;
  final bool visited;
  final bool isToday;
  final bool later;
  const _Day(this.day, {required this.visited, required this.isToday, required this.later});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Center(
        child: Container(
          height: 34,
          width: 34,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: visited ? AppColors.primary : null,
            border: isToday && !visited ? Border.all(color: AppColors.primary, width: 1.5) : null,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('$day',
                style: AppText.detail.copyWith(
                    fontWeight: visited || isToday ? FontWeight.w800 : null,
                    color: visited
                        ? Colors.white
                        : isToday
                            ? AppColors.primaryDark
                            : later
                                ? AppColors.hint
                                : AppColors.textPrimary)),
          ),
        ),
      ),
    );
  }
}

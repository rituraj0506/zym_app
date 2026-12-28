import 'package:flutter/material.dart';

import '../../widgets/ui.dart';

/// One tab of [SegmentedTabs]: a label and an optional count.
class SegmentItem {
  final String label;
  final int? count;
  const SegmentItem(this.label, [this.count]);
}

/// The owner app's tab switch (Members, Attendance): a grey track with the
/// selected tab as a white pill, each with an optional count.
class SegmentedTabs extends StatelessWidget {
  final List<SegmentItem> items;
  final int selected;
  final ValueChanged<int> onChanged;

  const SegmentedTabs({
    super.key,
    required this.items,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.border,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(child: _segment(items[i], i == selected, () => onChanged(i))),
        ],
      ),
    );
  }

  Widget _segment(SegmentItem item, bool isSelected, VoidCallback onTap) {
    return Semantics(
      selected: isSelected,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 42,
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .06),
                      blurRadius: 6,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.center,
          // On a narrow phone the label gets smaller instead of being cut.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                Text(
                  item.label,
                  maxLines: 1,
                  style: AppText.detail.copyWith(
                    fontWeight: isSelected ? FontWeight.w700 : null,
                    color: isSelected ? AppColors.textPrimary : null,
                  ),
                ),
                if (item.count != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.primaryLight : AppColors.background,
                      borderRadius: BorderRadius.circular(AppRadius.field),
                    ),
                    child: Text(
                      '${item.count}',
                      style: AppText.small
                          .copyWith(color: isSelected ? AppColors.primaryDark : null),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

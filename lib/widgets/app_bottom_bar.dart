import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';

/// The bottom bar: an even number of tabs, with room in the middle for the round
/// button ([BarButton]).
class AppBottomBar extends StatelessWidget {
  final List<(String, IconData)> tabs;
  final int selected;
  final ValueChanged<int> onTap;

  const AppBottomBar(
      {super.key, required this.tabs, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < tabs.length; i++) ...[
                if (i == tabs.length ~/ 2) const SizedBox(width: 72),
                _item(i),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _item(int index) {
    final (label, icon) = tabs[index];
    final isSelected = selected == index;
    final color = isSelected ? AppColors.primary : AppColors.textSecondary;
    return Expanded(
      child: Semantics(
        selected: isSelected,
        button: true,
        child: InkResponse(
          onTap: () => onTap(index),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 24, color: color),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label,
                    maxLines: 1,
                    style: AppText.small.copyWith(
                        color: color, fontWeight: isSelected ? FontWeight.w800 : null)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The round button in the middle of the [AppBottomBar].
class BarButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  const BarButton(
      {super.key, required this.tooltip, required this.icon, required this.onPressed});

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: 64,
        child: FloatingActionButton(
          tooltip: tooltip,
          onPressed: onPressed,
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 2,
          shape: const CircleBorder(),
          child: Icon(icon, size: 32),
        ),
      );
}

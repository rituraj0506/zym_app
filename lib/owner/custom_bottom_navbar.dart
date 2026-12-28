import 'package:flutter/material.dart';

import '../widgets/ui.dart';

/// The owner's bottom bar: four tabs with room in the middle for the gym QR button.
class CustomBottomNav extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onItemTapped;

  const CustomBottomNav({
    super.key,
    required this.selectedIndex,
    required this.onItemTapped,
  });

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
              _item(0, 'Home', Icons.home_outlined),
              _item(1, 'Members', Icons.groups_outlined),
              const SizedBox(width: 72), // the gym QR button
              _item(2, 'Attendance', Icons.fact_check_outlined),
              _item(3, 'Profile', Icons.person_outline_rounded),
            ],
          ),
        ),
      ),
    );
  }

  Widget _item(int index, String label, IconData icon) {
    final selected = selectedIndex == index;
    final color = selected ? AppColors.primary : AppColors.textSecondary;
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        child: InkResponse(
          onTap: () => onItemTapped(index),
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
                        color: color, fontWeight: selected ? FontWeight.w800 : null)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

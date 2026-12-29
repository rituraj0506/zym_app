import 'package:flutter/material.dart';

import '../widgets/ui.dart';

/// The owner's bottom bar: four tabs around the gym QR button.
class CustomBottomNav extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onItemTapped;

  const CustomBottomNav({
    super.key,
    required this.selectedIndex,
    required this.onItemTapped,
  });

  @override
  Widget build(BuildContext context) => AppBottomBar(
        tabs: const [
          ('Home', Icons.home_outlined),
          ('Members', Icons.groups_outlined),
          ('Attendance', Icons.fact_check_outlined),
          ('Profile', Icons.person_outline_rounded),
        ],
        selected: selectedIndex,
        onTap: onItemTapped,
      );
}

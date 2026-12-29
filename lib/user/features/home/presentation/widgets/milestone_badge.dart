import 'package:flutter/material.dart';

import '../../../../../widgets/ui.dart';

/// The numbers of visits that earn a badge, the same as the server's.
const milestones = [10, 25, 50, 100];

/// A round badge with the number of visits it stands for.
class MilestoneBadge extends StatelessWidget {
  final int visits;
  final bool earned;
  final double size;

  const MilestoneBadge(this.visits, {super.key, required this.earned, this.size = 56});

  @override
  Widget build(BuildContext context) {
    final color = earned ? Colors.white : AppColors.hint;
    return Semantics(
      label: '$visits visits, ${earned ? 'earned' : 'not earned yet'}',
      child: ExcludeSemantics(
        child: Container(
          height: size,
          width: size,
          padding: EdgeInsets.all(size * 0.16),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: earned ? AppColors.primary : AppColors.divider,
            border: Border.all(
                color: earned ? AppColors.primaryLight : AppColors.border, width: size * 0.06),
          ),
          child: FittedBox(
            child: Column(
              children: [
                Icon(earned ? Icons.emoji_events_rounded : Icons.lock_outline_rounded,
                    size: 16, color: color),
                Text('$visits',
                    textScaler: TextScaler.noScaling,
                    style: AppText.section.copyWith(color: color, height: 1.1)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

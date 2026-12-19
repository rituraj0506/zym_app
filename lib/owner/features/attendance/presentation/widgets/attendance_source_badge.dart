import 'package:flutter/material.dart';

/// Small chips next to a member's name in the attendance lists:
/// - "Manual": the owner marked it by hand (check-in or check-out). The member
///   scanning the gym QR is the normal case and shows nothing (as do old records
///   from the former owner scan).
/// - "Flagged": a self-scan looked doubtful (mock location or weak GPS), so the
///   owner can check.
class AttendanceSourceBadge extends StatelessWidget {
  final String? source;
  final String? checkOutSource;
  final bool flagged;

  const AttendanceSourceBadge({
    super.key,
    this.source,
    this.checkOutSource,
    this.flagged = false,
  });

  static const manualColor = Color(0xFFF59E0B);
  static const flaggedColor = Color(0xFFEF4444);

  @override
  Widget build(BuildContext context) {
    final manual = source == "manual" || checkOutSource == "manual";
    final chips = <Widget>[
      if (manual) _chip("Manual", manualColor),
      if (flagged) _chip("Flagged", flaggedColor, icon: Icons.flag_rounded),
    ];

    if (chips.isEmpty) return const SizedBox.shrink();
    return Row(mainAxisSize: MainAxisSize.min, children: chips);
  }

  Widget _chip(String label, Color color, {IconData? icon}) {
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 10, color: color),
            const SizedBox(width: 2),
          ],
          Text(
            label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../../../widgets/ui.dart';

/// Small labels under a member's name in the attendance lists:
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

  /// False when there is nothing to show.
  static bool isNeeded({String? source, String? checkOutSource, bool flagged = false}) =>
      flagged || source == 'manual' || checkOutSource == 'manual';

  @override
  Widget build(BuildContext context) {
    final manual = source == 'manual' || checkOutSource == 'manual';
    if (!manual && !flagged) return const SizedBox.shrink();
    return Wrap(
      spacing: 6,
      runSpacing: AppGap.xs,
      children: [
        if (manual) const StatusLabel('Manual', Status.attention),
        if (flagged) const StatusLabel('Flagged', Status.bad, icon: Icons.flag_rounded),
      ],
    );
  }
}

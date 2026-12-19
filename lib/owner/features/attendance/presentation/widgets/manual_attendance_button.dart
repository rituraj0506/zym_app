import 'package:flutter/material.dart';

import '../../../../../api_serves/manual_attendance_api_service.dart';
import '../../../../../theme/app_colors.dart';

/// Owner marks a member's check-in / check-out by hand, for a member who came
/// without a phone. The server decides check-in or check-out with the same rules
/// as the member's self check-in (5 min wait, no new check-in after 10 PM).
class ManualAttendanceButton extends StatefulWidget {
  final String memberId;
  final String memberName;
  final bool isActive;

  /// Called after a successful mark, e.g. to refresh a list.
  final VoidCallback? onMarked;

  const ManualAttendanceButton({
    super.key,
    required this.memberId,
    required this.memberName,
    required this.isActive,
    this.onMarked,
  });

  @override
  State<ManualAttendanceButton> createState() => _ManualAttendanceButtonState();
}

class _ManualAttendanceButtonState extends State<ManualAttendanceButton> {
  bool _loading = false;

  Future<void> _onPressed() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          "Mark attendance?",
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        content: Text(
          "Mark attendance for ${widget.memberName}.\n\n"
          "Not checked in today: this checks in.\n"
          "Already checked in: this checks out.",
          style: const TextStyle(fontSize: 14, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Cancel"),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Mark"),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _loading = true);

    String message;
    bool ok;

    try {
      final response = await ManualAttendanceApiService.markManual(
        memberId: widget.memberId,
      );
      ok = true;
      message = response["message"]?.toString() ?? "Attendance marked";
    } catch (e) {
      ok = false;
      message = (e is Map ? e["message"]?.toString() : null) ??
          "Something went wrong";
    }

    if (!mounted) return;
    setState(() => _loading = false);

    // A dialog, not a SnackBar: this button sits in a bottom sheet, which would
    // hide a SnackBar shown on the page behind it.
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        icon: Icon(
          ok ? Icons.check_circle_rounded : Icons.error_rounded,
          color: ok ? AppColors.success : AppColors.error,
          size: 48,
        ),
        content: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("OK"),
          ),
        ],
      ),
    );

    if (!mounted) return;

    if (ok) widget.onMarked?.call();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.isActive && !_loading;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              disabledBackgroundColor: AppColors.border,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: enabled ? _onPressed : null,
            icon: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.how_to_reg_rounded, size: 20),
            label: Text(
              _loading ? "Marking..." : "Mark Attendance (no phone)",
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
        if (!widget.isActive) ...[
          const SizedBox(height: 6),
          const Text(
            "Only active members can be marked present.",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ],
      ],
    );
  }
}

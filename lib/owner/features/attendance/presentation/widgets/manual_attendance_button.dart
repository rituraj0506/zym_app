import 'package:flutter/material.dart';

import '../../../../../api_serves/manual_attendance_api_service.dart';
import '../../../../../widgets/ui.dart';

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
    final confirmed = await confirmDialog(
      context,
      title: "Mark attendance?",
      text: "Mark attendance for ${widget.memberName}.\n\n"
          "Not checked in today: this checks in.\n"
          "Already checked in: this checks out.",
      yes: "Mark",
    );

    if (!confirmed || !mounted) return;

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
        icon: Icon(
          ok ? Icons.check_circle_rounded : Icons.error_rounded,
          color: ok ? AppColors.success : AppColors.error,
          size: 48,
        ),
        content: Text(
          message,
          textAlign: TextAlign.center,
          style: AppText.bodyBold,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppButton(
          "Mark Attendance (no phone)",
          icon: Icons.how_to_reg_rounded,
          busy: _loading,
          // Not the Future: the button waits for the server, not for the dialogs.
          onPressed: widget.isActive
              ? () {
                  _onPressed();
                }
              : null,
        ),
        if (!widget.isActive) ...[
          const SizedBox(height: 6),
          const Text(
            "Only active members can be marked present.",
            textAlign: TextAlign.center,
            style: AppText.detail,
          ),
        ],
      ],
    );
  }
}

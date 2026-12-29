import 'package:flutter/material.dart';

import '../../../../../api_serves/member_api_services.dart';
import '../../../../../network/app_error.dart';
import '../../../../../widgets/ui.dart';
import 'share_login_sheet.dart';

/// For a member who forgot the password: makes a new temporary one to pass on.
class NewPasswordButton extends StatefulWidget {
  final String memberId;
  final String memberName;
  const NewPasswordButton({super.key, required this.memberId, required this.memberName});

  @override
  State<NewPasswordButton> createState() => _NewPasswordButtonState();
}

class _NewPasswordButtonState extends State<NewPasswordButton> {
  bool _busy = false;

  Future<void> _start() async {
    final yes = await confirmDialog(
      context,
      title: 'Make a new password?',
      text: 'The current password of ${widget.memberName} stops working and their phone is '
          'signed out. You get a temporary password to send them.',
      yes: 'Make new password',
    );
    if (!yes || !mounted) return;

    setState(() => _busy = true);
    try {
      final login = await MemberApiServices.newPassword(widget.memberId);
      if (!mounted) return;
      setState(() => _busy = false);
      await ShareLoginSheet.show(context, login);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      // A snack bar would be hidden behind the member's sheet
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          content: Text(errorText(e)),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => AppButton.soft(
        'New temporary password',
        wide: true,
        icon: Icons.key_rounded,
        busy: _busy,
        // Not the Future: the button waits for the server, not for the dialogs.
        onPressed: () {
          _start();
        },
      );
}

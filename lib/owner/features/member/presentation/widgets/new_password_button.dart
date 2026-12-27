import 'package:flutter/material.dart';

import '../../../../../api_serves/member_api_services.dart';
import '../../../../../network/app_error.dart';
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
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Make a new password?'),
        content: Text(
          'The current password of ${widget.memberName} stops working and their phone is '
          'signed out. You get a temporary password to send them.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Make new password')),
        ],
      ),
    );
    if (yes != true || !mounted) return;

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
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: _busy ? null : _start,
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        icon: _busy
            ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.key_rounded, size: 18),
        label: const Text('New temporary password'),
      );
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../../utils/support_helper.dart';
import '../../../../../widgets/ui.dart';
import '../../../../models/member_login.dart';

/// The member's login, to pass on. It can't be shown again, so a tap beside the sheet
/// doesn't close it.
class ShareLoginSheet extends StatefulWidget {
  final MemberLogin login;
  const ShareLoginSheet({super.key, required this.login});

  static Future<void> show(BuildContext context, MemberLogin login) => showAppSheet<void>(context,
      mustAnswer: true, builder: (_) => ShareLoginSheet(login: login));

  @override
  State<ShareLoginSheet> createState() => _ShareLoginSheetState();
}

class _ShareLoginSheetState extends State<ShareLoginSheet> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.login.message));
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.login;
    return AppSheet(
      title: 'Login for ${l.name}',
      detail: 'Send it now: the password is shown only once.',
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppGap.l, vertical: AppGap.s),
          decoration: BoxDecoration(
            color: AppColors.primaryLight,
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: Column(
            children: [
              DetailRow('Mobile number', l.mobNo),
              DetailRow('Temporary password', l.password),
            ],
          ),
        ),
        const SizedBox(height: AppGap.l),
        AppButton(
          'Share login on WhatsApp',
          iconWidget: const FaIcon(FontAwesomeIcons.whatsapp, size: 20),
          onPressed: () => SupportHelper.openWhatsApp(phone: l.mobNo, message: l.message),
        ),
        const SizedBox(height: AppGap.s),
        AppButton.soft(
          _copied ? 'Copied' : 'Copy',
          wide: true,
          icon: _copied ? Icons.check_rounded : Icons.copy_rounded,
          onPressed: _copy,
        ),
        const SizedBox(height: AppGap.xs),
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../../theme/app_colors.dart';
import '../../../../../utils/support_helper.dart';
import '../../../../models/member_login.dart';

/// The member's login, to pass on. It can't be shown again, so a tap beside the sheet
/// doesn't close it.
class ShareLoginSheet extends StatefulWidget {
  final MemberLogin login;
  const ShareLoginSheet({super.key, required this.login});

  static Future<void> show(BuildContext context, MemberLogin login) => showModalBottomSheet(
        context: context,
        isDismissible: false,
        enableDrag: false,
        isScrollControlled: true,
        backgroundColor: AppColors.card,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => ShareLoginSheet(login: login),
      );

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
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Login for ${l.name}',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Send it now: the password is shown only once.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  _row('Mobile number', l.mobNo),
                  const SizedBox(height: 10),
                  _row('Temporary password', l.password),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => SupportHelper.openWhatsApp(phone: l.mobNo, message: l.message),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF128C4B),
                minimumSize: const Size.fromHeight(50),
              ),
              icon: const FaIcon(FontAwesomeIcons.whatsapp, size: 20),
              label: const Text('Share login on WhatsApp'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _copy,
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              icon: Icon(_copied ? Icons.check_rounded : Icons.copy_rounded, size: 18),
              label: Text(_copied ? 'Copied' : 'Copy'),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) => Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      );
}

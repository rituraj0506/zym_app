import 'package:flutter/material.dart';

import '../../../../../api_serves/member_api_services.dart';
import '../../../../../network/app_error.dart';
import '../../../../../theme/app_colors.dart';
import '../../../../models/member_response.dart';
import '../widgets/share_login_sheet.dart';

/// Imported members who have no login yet. The password is made when the owner taps
/// "Share login", so there is no list of passwords anywhere.
class ShareLoginsPage extends StatefulWidget {
  const ShareLoginsPage({super.key});

  @override
  State<ShareLoginsPage> createState() => _ShareLoginsPageState();
}

class _ShareLoginsPageState extends State<ShareLoginsPage> {
  List<MemberData>? _members;
  int _left = 0;
  String? _error;
  String? _sharing; // the member whose login is being made

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await MemberApiServices.getAllMembers(page: 1, limit: 100, needsLogin: true);
      if (!mounted) return;
      setState(() {
        _members = List.of(r.data);
        _left = r.pagination?.totalMembers ?? r.data.length;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  Future<void> _share(MemberData m) async {
    setState(() => _sharing = m.id);
    try {
      final login = await MemberApiServices.newPassword(m.id);
      if (!mounted) return;
      setState(() => _sharing = null);
      await ShareLoginSheet.show(context, login);
      if (!mounted) return;
      setState(() {
        _members!.removeWhere((x) => x.id == m.id);
        _left--;
      });
      // The page holds the first 100; more may wait on the server
      if (_members!.isEmpty && _left > 0) {
        setState(() => _members = null);
        await _load();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorText(e))));
      }
    }
    if (mounted) setState(() => _sharing = null);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Share logins')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: _body()),
          ),
        ),
      );

  Widget _body() {
    final members = _members;
    if (members == null) {
      if (_error == null) return const Center(child: CircularProgressIndicator());
      return _message(Icons.cloud_off_rounded, 'Could not load members', _error!, 'Retry', () {
        setState(() => _error = null);
        _load();
      });
    }
    if (members.isEmpty) {
      return _message(Icons.check_circle_rounded, 'All logins shared', 'Every member has a login.', 'Done',
          () => Navigator.pop(context));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(18),
        itemCount: members.length + 1,
        itemBuilder: (_, i) => i == 0 ? _intro() : _tile(members[i - 1]),
      ),
    );
  }

  Widget _intro() => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$_left ${_left == 1 ? 'login' : 'logins'} to share',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 4),
            const Text(
              "Send each member their own login. Once you open it, the member leaves this list. "
              "To send a login again, open the member's profile.",
              style: TextStyle(fontSize: 13, height: 1.4, color: AppColors.textSecondary),
            ),
          ],
        ),
      );

  Widget _tile(MemberData m) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    m.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 14.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                  ),
                  Text(m.mobNo, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryLight,
                foregroundColor: AppColors.primaryDark,
              ),
              onPressed: _sharing == null ? () => _share(m) : null,
              child: _sharing == m.id
                  ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Share login'),
            ),
          ],
        ),
      );

  Widget _message(IconData icon, String title, String text, String action, VoidCallback onTap) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            children: [
              Icon(icon, size: 52, color: _error == null ? AppColors.success : AppColors.hint),
              const SizedBox(height: 14),
              Text(title,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              const SizedBox(height: 6),
              Text(text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13.5, color: AppColors.textSecondary)),
              const SizedBox(height: 18),
              FilledButton(onPressed: onTap, child: Text(action)),
            ],
          ),
        ),
      );
}

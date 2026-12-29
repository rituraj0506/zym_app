import 'package:flutter/material.dart';

import '../../../../../api_serves/member_api_services.dart';
import '../../../../../network/app_error.dart';
import '../../../../../widgets/ui.dart';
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
        showAppMessage(context, errorText(e), failed: true);
      }
    }
    if (mounted) setState(() => _sharing = null);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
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
      if (_error == null) return const LoadingList(rowHeight: 68, top: AppGap.s);
      return ErrorView(_error!, title: 'Could not load members', onRetry: () {
        setState(() => _error = null);
        _load();
      });
    }
    if (members.isEmpty) {
      return EmptyView(
        icon: Icons.check_rounded,
        title: 'All logins shared',
        text: 'Every member has a login.',
        action: 'Done',
        onAction: () => Navigator.pop(context),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(AppGap.page, AppGap.s, AppGap.page, AppGap.xl),
        itemCount: members.length + 1,
        itemBuilder: (_, i) => i == 0 ? _intro() : _tile(members[i - 1]),
      ),
    );
  }

  Widget _intro() => Padding(
        padding: const EdgeInsets.only(bottom: AppGap.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$_left ${_left == 1 ? 'login' : 'logins'} to share', style: AppText.title),
            const SizedBox(height: AppGap.xs),
            const Text(
              "Send each member their own login. Once you open it, the member leaves this list. "
              "To send a login again, open the member's profile.",
              style: AppText.detail,
            ),
          ],
        ),
      );

  Widget _tile(MemberData m) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AppCard(
          padding: EdgeInsets.zero,
          child: AppListRow(
            title: m.name,
            detail: m.mobNo,
            trailing: AppButton.soft(
              'Share login',
              busy: _sharing == m.id,
              // Not the Future: the button waits for the server, not for the sheet.
              onPressed: _sharing == null
                  ? () {
                      _share(m);
                    }
                  : null,
            ),
          ),
        ),
      );
}

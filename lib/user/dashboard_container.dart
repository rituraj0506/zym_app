import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../widgets/ui.dart';
import 'api_service/fcm_service.dart';
import 'features/gyms/member_screens.dart';
import 'features/home/presentation/cubit/user_dashboard_cubit.dart';
import 'features/home/presentation/pages/user_home_page.dart';
import 'features/profile/presentation/cubit/user_profile_cubit.dart';
import 'features/profile/presentation/pages/user_profile_page.dart';
import 'features/selfscan/presentation/pages/self_scan_page.dart';

/// The member's app: Home and Profile, with the scan button between them.
class DashboardContainer extends StatefulWidget {
  /// The Home tab; tests give one with their own clock.
  final Widget home;
  const DashboardContainer({super.key, this.home = const UserHomePage()});

  @override
  State<DashboardContainer> createState() => _DashboardContainerState();
}

class _DashboardContainerState extends State<DashboardContainer> {
  int _tab = 0;

  /// Both tabs stay as they were left. Profile is made when it is first opened.
  bool _profileOpened = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(FCMService.initialize);
  }

  /// Always in view, on every tab, even if Home didn't load.
  Future<void> _scan() async {
    final marked = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => const SelfScanPage()));
    if (marked == true && mounted) refreshAfterScan(context).ignore();
  }

  void _open(int tab) {
    if (tab == _tab) return;
    // The data on the screen stays until the new data comes. A new Profile loads itself.
    if (tab == 0) {
      context.read<UserDashboardCubit>().fetchUserDashboard(forceRefresh: true).ignore();
    } else if (_profileOpened) {
      context.read<UserProfileCubit>().getUserProfile().ignore();
    }
    setState(() {
      _tab = tab;
      if (tab == 1) _profileOpened = true;
    });
  }

  Future<void> _back() async {
    if (_tab != 0) return _open(0);
    final exit = await confirmDialog(context,
        title: 'Exit the app?', text: 'You stay logged in.', yes: 'Exit');
    // Not Navigator.pop: this is the last page, so that would leave an empty screen.
    if (exit) await SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        body: IndexedStack(
          index: _tab,
          children: [
            widget.home,
            if (_profileOpened) const UserProfilePage(),
          ],
        ),
        floatingActionButton: BarButton(
            tooltip: 'Scan gym QR', icon: Icons.qr_code_scanner_rounded, onPressed: _scan),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
        bottomNavigationBar: AppBottomBar(
          tabs: const [
            ('Home', Icons.home_outlined),
            ('Profile', Icons.person_outline_rounded),
          ],
          selected: _tab,
          onTap: _open,
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zymmanagement/user/features/home/presentation/cubit/user_dashboard_cubit.dart';
import 'package:zymmanagement/user/features/home/presentation/pages/user_home_page.dart';
import 'package:zymmanagement/user/features/profile/presentation/cubit/user_profile_cubit.dart';
import 'package:zymmanagement/user/features/profile/presentation/pages/user_profile_page.dart';
import 'package:zymmanagement/user/user_bottom_navbar.dart';
import '../theme/app_colors.dart';
import 'api_service/fcm_service.dart';
import 'features/gyms/member_screens.dart';
import 'features/selfscan/presentation/pages/self_scan_page.dart';

class DashboardContainer extends StatefulWidget {
  /// The Home tab; tests give one with their own clock.
  final Widget home;
  const DashboardContainer({super.key, this.home = const UserHomePage()});

  @override
  State<DashboardContainer> createState() => _DashboardContainerState();
}

class _DashboardContainerState extends State<DashboardContainer> {
  int selectedIndex = 0;


  @override
  void initState() {
    super.initState();

    Future.microtask(() async {

      await FCMService.initialize();

    });
  }

  /// Both tabs stay as they were left. Profile is made when it is first opened.
  bool _profileOpened = false;

  /// Centre button: scan the gym's attendance QR. Always visible, on every tab,
  /// even if the dashboard didn't load.
  Future<void> openSelfScan() async {
    final marked = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const SelfScanPage()),
    );
    if (marked == true && mounted) {
      refreshAfterScan(context).ignore();
    }
  }

  void onTabTapped(int index) {
    if (index == selectedIndex) return;
    // The data on the screen stays until the new data comes. A new Profile loads itself.
    if (index == 0) {
      context.read<UserDashboardCubit>().fetchUserDashboard(forceRefresh: true).ignore();
    } else if (_profileOpened) {
      context.read<UserProfileCubit>().getUserProfile().ignore();
    }
    setState(() {
      selectedIndex = index;
      if (index == 1) _profileOpened = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (selectedIndex == 0) {
          final shouldExit = await showDialog<bool>(
            context: context,
            builder: (context) {
              return AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                title: const Text("Exit App", style: TextStyle(fontWeight: FontWeight.bold)),
                content: const Text(
                  "Are you sure you want to exit?",
                ),
                actions: [
                  TextButton(
                    onPressed: () {
                      Navigator.pop(context, false);
                    },
                    child: const Text("No"),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.pop(context, true);
                    },
                    child: const Text("Yes", style: TextStyle(color: Colors.red)),
                  ),
                ],
              );
            },
          );

          if (shouldExit == true && context.mounted) {
            Navigator.of(context).pop();
          }
        } else {
          onTabTapped(0);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,

        body: IndexedStack(
          index: selectedIndex,
          children: [
            widget.home,
            if (_profileOpened) const UserProfilePage(),
          ],
        ),

        floatingActionButton: GestureDetector(
          onTap: openSelfScan,
          child: Container(
            height: 64,
            width: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [AppColors.gradientStart, AppColors.gradientEnd],
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.35),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: const Icon(
              Icons.qr_code_scanner_rounded,
              color: Colors.white,
              size: 30,
              semanticLabel: "Scan Gym QR",
            ),
          ),
        ),

        floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,

        bottomNavigationBar: UserBottomNavbar(
          selectedIndex: selectedIndex,
          onItemTapped: onTabTapped,
        ),
      ),
    );
  }
}


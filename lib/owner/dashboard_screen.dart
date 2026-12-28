import 'package:flutter/material.dart';
import 'package:zymmanagement/owner/features/attendance/presentation/pages/attendance_details_page.dart';
import 'package:zymmanagement/owner/features/member/presentation/pages/member_details_page.dart';
import 'package:zymmanagement/owner/features/profile/presentation/pages/profile_page.dart';
import 'package:zymmanagement/owner/features/selfscan/presentation/pages/gym_attendance_settings_page.dart';
import '../widgets/ui.dart';
import 'custom_bottom_navbar.dart';
import 'features/home/presentation/pages/owner_dashboard_page.dart';


class DashboardScreen extends StatefulWidget {
  final int initialIndex;

  const DashboardScreen({
    super.key,
    this.initialIndex = 0,
  });

  /// Switches the bottom tab of the nearest DashboardScreen
  /// (0 home, 1 members, 2 attendance, 3 profile). Returns false when the
  /// caller is not inside one.
  static bool switchTab(BuildContext context, int index) {
    final state = context.findAncestorStateOfType<_DashboardScreenState>();
    if (state == null) return false;
    state.onTabTapped(index);
    return true;
  }

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}


class _DashboardScreenState extends State<DashboardScreen> {
  late int selectedIndex;

  @override
  void initState() {
    super.initState();
    selectedIndex = widget.initialIndex;
  }



  /// Centre button: the gym's attendance QR (owner can keep it open on the desk;
  /// members scan it with their app).
  void openGymQr() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const GymAttendanceSettingsPage()),
    );
  }

  final List<Widget> screens = [
    const OwnerDashboardPage(),
    const MemberDetailsPage(),
    const  AttendanceDetailsPage(),
    const ProfilePage(),
  ];

  void onTabTapped(int index) {
    setState(() {
      selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        if (selectedIndex == 0) {
          return confirmDialog(
            context,
            title: 'Exit the app?',
            text: 'You stay logged in.',
            yes: 'Exit',
          );
        } else {
          setState(() {
            selectedIndex = 0;
          });

          return false;
        }
      },

      child: Scaffold(
        backgroundColor: AppColors.background,

        body: screens[selectedIndex],

        floatingActionButton: SizedBox.square(
          dimension: 64,
          child: FloatingActionButton(
            tooltip: 'Attendance QR',
            onPressed: openGymQr,
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            elevation: 2,
            shape: const CircleBorder(),
            child: const Icon(Icons.qr_code_2_rounded, size: 32),
          ),
        ),

        floatingActionButtonLocation:
        FloatingActionButtonLocation.centerDocked,

        bottomNavigationBar: CustomBottomNav(
          selectedIndex: selectedIndex,
          onItemTapped: onTabTapped,
        ),
      ),
    );
  }
}




import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shimmer/shimmer.dart';
import 'package:zymmanagement/owner/features/expiredplan/presentation/cubit/expired_plan_cubit.dart';
import 'package:zymmanagement/owner/features/fee/cubit/transaction_details_cubit.dart';
import 'package:zymmanagement/owner/features/fee/presentation/pages/transaction_details_page.dart';
import 'package:zymmanagement/utils/support_helper.dart';

import '../../../../../network/secure_storge.dart';
import '../../../../../theme/app_colors.dart';
import '../../../home/presentation/cubit/owner_dashboard_cubit.dart';
import '../../../home/presentation/cubit/owner_dashboard_state.dart';
import '../../../member/presentation/cubit/active_member_cubit.dart';
import '../../../member/presentation/cubit/inactive_member_cubit.dart';
import '../../../member/presentation/cubit/member_cubit.dart';
import '../../../selfscan/presentation/pages/gym_attendance_settings_page.dart';
import '../cubit/gym_profile_cubit.dart';
import '../cubit/gym_profile_state.dart';
import 'change_password_page.dart';
import 'create_gym_profile_page.dart';
import 'gym_details_page.dart';
import 'help_and_support_page.dart';

/// How the owner's GymFlow subscription stands today.
class SubscriptionStatus {
  final int daysLeft;
  final bool expired;
  final bool endingSoon;
  final String label;
  final String detail;
  final Color color;

  const SubscriptionStatus._(
    this.daysLeft,
    this.expired,
    this.endingSoon,
    this.label,
    this.detail,
    this.color,
  );

  factory SubscriptionStatus.of(DateTime expiry, DateTime now) {
    final local = expiry.toLocal();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(local.year, local.month, local.day);
    final days = day.difference(today).inDays;
    final expired = days < 0;
    final soon = !expired && days <= 7;
    final until = DateFormat('d MMM yyyy').format(local);
    final String label;
    final String detail;
    if (expired) {
      label = 'Expired';
      detail = 'Ended on $until';
    } else if (days == 0) {
      label = 'Ends today';
      detail = 'Last day: $until';
    } else {
      label = soon ? 'Ending soon' : 'Active';
      detail = '${days == 1 ? '1 day' : '$days days'} left \u00B7 till $until';
    }
    final color = expired
        ? const Color(0xFFDC2626)
        : soon
        ? const Color(0xFFD97706)
        : const Color(0xFF16A34A);
    return SubscriptionStatus._(days, expired, soon, label, detail, color);
  }
}

/// Owner's Profile tab: who they are, the GymFlow subscription, gym and
/// account settings, help, and logout.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool logoutLoading = false;

  @override
  void initState() {
    super.initState();
    context.read<GymProfileCubit>().getGymProfile();
  }

  Future<void> logout() async {
    setState(() {
      logoutLoading = true;
    });

    final prefs = await SharedPreferences.getInstance();

    await prefs.clear();

    if (!mounted) return;

    /// CLEAR DASHBOARD
    context.read<OwnerDashboardCubit>().clearDashboard();

    /// CLEAR MEMBERS
    context.read<MemberCubit>().clearMembers();
    context.read<ActiveMemberCubit>().reset();
    context.read<InActiveMemberCubit>().reset();

    context.read<ExpiredPlanCubit>().clearMemberShip();

    context.read<TransactionDetailsCubit>().clearTransaction();

    /// CLEAR STORAGE
    await SecureStorageService.clearAll();

    /// CLEAR IMAGE CACHE
    imageCache.clear();
    imageCache.clearLiveImages();

    if (!mounted) return;

    Navigator.pushNamedAndRemoveUntil(context, "/login", (route) => false);
  }

  Future<void> _confirmLogout() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text(
          'You will need your email and password to log in again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
            ),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) await logout();
  }

  void _push(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<GymProfileCubit, GymProfileState>(
      builder: (context, state) {
        final bool isLoading = state is GymProfileFetchingLoading;
        final String? errorMessage = state is GymProfileError
            ? state.message
            : null;
        final bool isNotFound =
            errorMessage != null &&
            errorMessage.toLowerCase().contains('not found');

        String name = '';
        String email = '';
        String mobile = '';
        String gymName = '';
        String city = '';
        DateTime? subscriptionExpiry;

        if (state is GymProfileDataSuccess) {
          final profile = state.profile.data;
          name = profile?.owner?.name ?? '';
          email = profile?.owner?.email ?? '';
          mobile = profile?.owner?.mobNo?.toString() ?? '';
          gymName = profile?.gymName ?? '';
          city = profile?.city ?? '';
          subscriptionExpiry = profile?.owner?.subscriptionExpiryDate;
        }

        // Fall back to the dashboard data while the profile is missing.
        if (name.isEmpty ||
            email.isEmpty ||
            mobile.isEmpty ||
            gymName.isEmpty ||
            subscriptionExpiry == null) {
          final dash = context.watch<OwnerDashboardCubit>().state;
          if (dash is OwnerDashboardLoaded) {
            final owner = dash.dashboardData.data?.owner;
            final gym = dash.dashboardData.data?.gym;
            if (name.isEmpty) name = owner?.name ?? '';
            if (email.isEmpty) email = owner?.email ?? '';
            if (mobile.isEmpty) mobile = owner?.mobNo?.toString() ?? '';
            if (gymName.isEmpty) gymName = gym?.gymName ?? '';
            if (city.isEmpty) city = gym?.city ?? '';
            subscriptionExpiry ??= owner?.subscriptionExpiryDate;
          }
        }

        final showError =
            errorMessage != null && !isNotFound && gymName.isEmpty;
        final showSetup =
            !showError &&
            gymName.isEmpty &&
            (state is GymProfileDataSuccess || isNotFound);

        return Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () =>
                      context.read<GymProfileCubit>().getGymProfile(),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 110),
                    children: [
                      Row(
                        children: [
                          if (Navigator.canPop(context)) ...[
                            IconButton(
                              tooltip: 'Back',
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(Icons.arrow_back_rounded),
                            ),
                            const SizedBox(width: 4),
                          ],
                          const Text(
                            'Profile',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _identityCard(
                        isLoading: isLoading,
                        name: name,
                        email: email,
                        mobile: mobile,
                        gymName: gymName,
                        city: city,
                      ),
                      if (subscriptionExpiry != null) ...[
                        const SizedBox(height: 12),
                        _subscriptionCard(subscriptionExpiry, gymName),
                      ],
                      if (showError) ...[
                        const SizedBox(height: 12),
                        _notice(
                          icon: Icons.cloud_off_rounded,
                          color: const Color(0xFFDC2626),
                          title: 'Could not load your profile',
                          text: 'Check your internet and try again.',
                          action: 'Retry',
                          onAction: () =>
                              context.read<GymProfileCubit>().getGymProfile(),
                        ),
                      ] else if (showSetup) ...[
                        const SizedBox(height: 12),
                        _notice(
                          icon: Icons.storefront_rounded,
                          color: const Color(0xFFD97706),
                          title: 'Set up your gym',
                          text:
                              'Add your gym details to start adding members and plans.',
                          action: 'Set up',
                          onAction: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const CreateGymProfilePage(),
                              ),
                            );
                            if (context.mounted) {
                              context.read<GymProfileCubit>().getGymProfile();
                            }
                          },
                        ),
                      ],
                      _sectionLabel('Gym'),
                      _group([
                        _item(
                          icon: Icons.storefront_outlined,
                          title: 'Gym details',
                          subtitle: 'Name, address and opening hours',
                          onTap: () => _push(const GymDetailsPage()),
                        ),
                        _item(
                          icon: Icons.qr_code_2_rounded,
                          title: 'Check-in QR',
                          subtitle: 'The QR members scan at your gym',
                          onTap: () => _push(const GymAttendanceSettingsPage()),
                        ),
                        _item(
                          icon: Icons.receipt_long_outlined,
                          title: 'Payments',
                          subtitle: 'All fees collected and receipts',
                          onTap: () => _push(const TransactionDetailsPage()),
                        ),
                      ]),
                      _sectionLabel('Account'),
                      _group([
                        _item(
                          icon: Icons.lock_outline_rounded,
                          title: 'Change password',
                          onTap: () => _push(const ChangePasswordPage()),
                        ),
                      ]),
                      _sectionLabel('Help'),
                      _group([
                        _item(
                          icon: Icons.help_outline_rounded,
                          title: 'Help & support',
                          subtitle: 'Questions, problems or feedback',
                          onTap: () => _push(const HelpAndSupportPage()),
                        ),
                      ]),
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          onPressed: logoutLoading ? null : _confirmLogout,
                          icon: logoutLoading
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.logout_rounded, size: 20),
                          label: Text(
                            logoutLoading ? 'Logging out...' : 'Log out',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFDC2626),
                            backgroundColor: Colors.white,
                            side: const BorderSide(color: Color(0xFFFECACA)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------- cards

  Widget _identityCard({
    required bool isLoading,
    required String name,
    required String email,
    required String mobile,
    required String gymName,
    required String city,
  }) {
    if (isLoading && name.isEmpty) {
      return Shimmer.fromColors(
        baseColor: const Color(0xFFE9EAF0),
        highlightColor: const Color(0xFFF6F7FA),
        child: Container(
          height: 150,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      );
    }

    final gymLine = gymName.isEmpty
        ? 'Gym not set up yet'
        : (city.isEmpty ? gymName : '$gymName, $city');

    return _Panel(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: AppColors.primaryLight,
                  child: Text(
                    _initials(name.isEmpty ? 'Owner' : name),
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name.isEmpty ? 'Gym owner' : name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(
                            Icons.storefront_outlined,
                            size: 15,
                            color: gymName.isEmpty
                                ? const Color(0xFFD97706)
                                : AppColors.textSecondary,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              gymLine,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: gymName.isEmpty
                                    ? const Color(0xFFD97706)
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (email.isNotEmpty || mobile.isNotEmpty) ...[
            const Divider(height: 1, color: AppColors.divider),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                children: [
                  if (email.isNotEmpty)
                    _contactLine(Icons.mail_outline_rounded, email),
                  if (email.isNotEmpty && mobile.isNotEmpty)
                    const SizedBox(height: 8),
                  if (mobile.isNotEmpty)
                    _contactLine(Icons.phone_outlined, mobile),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _contactLine(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 17, color: AppColors.hint),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13.5,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _subscriptionCard(DateTime expiry, String gymName) {
    final s = SubscriptionStatus.of(expiry, DateTime.now());
    final until = DateFormat('dd MMM yyyy').format(expiry.toLocal());
    final gym = gymName.isEmpty ? 'My Gym' : gymName;
    final needsAction = s.expired || s.endingSoon;

    return _Panel(
      border: needsAction
          ? Border.all(color: s.color.withValues(alpha: .35))
          : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  height: 40,
                  width: 40,
                  decoration: BoxDecoration(
                    color: s.color.withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    s.expired
                        ? Icons.error_outline_rounded
                        : Icons.verified_outlined,
                    color: s.color,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'GymFlow subscription',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        s.detail,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: s.color.withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    s.label,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: s.color,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 42,
              child: needsAction
                  ? FilledButton.icon(
                      onPressed: () => SupportHelper.openWhatsApp(
                        message:
                            "Hello GymFlow Support, I want to renew my GymFlow subscription for gym '$gym'. Current status: ${s.label} (Plan was valid till $until).",
                      ),
                      icon: const FaIcon(FontAwesomeIcons.whatsapp, size: 17),
                      label: Text(
                        s.expired
                            ? 'Renew on WhatsApp'
                            : 'Renew early on WhatsApp',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF25D366),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    )
                  : OutlinedButton.icon(
                      onPressed: () => SupportHelper.openWhatsApp(
                        message:
                            "Hello GymFlow Support, I have a query regarding my GymFlow subscription for gym '$gym'. Current plan is active till $until.",
                      ),
                      icon: const FaIcon(
                        FontAwesomeIcons.whatsapp,
                        size: 17,
                        color: Color(0xFF25D366),
                      ),
                      label: const Text(
                        'Ask about my subscription',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _notice({
    required IconData icon,
    required Color color,
    required String title,
    required String text,
    required String action,
    required VoidCallback onAction,
  }) {
    return _Panel(
      border: Border.all(color: color.withValues(alpha: .35)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    text,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(foregroundColor: color),
              child: Text(
                action,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- menu

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          letterSpacing: .6,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }

  Widget _group(List<Widget> items) {
    return _Panel(
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, indent: 62, color: AppColors.divider),
            items[i],
          ],
        ],
      ),
    );
  }

  Widget _item({
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(
          children: [
            Container(
              height: 36,
              width: 36,
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 20, color: AppColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.hint),
          ],
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  final Widget child;
  final BoxBorder? border;

  const _Panel({required this.child, this.border});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border:
              border ??
              Border.all(color: AppColors.border.withValues(alpha: .7)),
        ),
        child: child,
      ),
    );
  }
}

String _initials(String text) {
  final parts = text
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) {
    final s = parts.first;
    return s.substring(0, s.length >= 2 ? 2 : 1).toUpperCase();
  }
  return (parts[0][0] + parts[1][0]).toUpperCase();
}

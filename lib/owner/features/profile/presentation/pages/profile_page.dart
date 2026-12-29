import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zymmanagement/owner/features/fee/presentation/pages/transaction_details_page.dart';
import 'package:zymmanagement/utils/support_helper.dart';

import '../../../../../clear_screens.dart';
import '../../../../../network/secure_storge.dart';
import '../../../../../widgets/ui.dart';
import '../../../home/presentation/cubit/owner_dashboard_cubit.dart';
import '../../../home/presentation/cubit/owner_dashboard_state.dart';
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
  final Status status;

  const SubscriptionStatus._(
    this.daysLeft,
    this.expired,
    this.endingSoon,
    this.label,
    this.detail,
    this.status,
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
    final status = expired
        ? Status.bad
        : soon
            ? Status.attention
            : Status.good;
    return SubscriptionStatus._(days, expired, soon, label, detail, status);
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

    // The login first: answers that are still on the way are refused from here on.
    await SecureStorageService.clearAll();
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();

    if (!mounted) return;

    clearScreens(context);

    Navigator.pushNamedAndRemoveUntil(context, "/login", (route) => false);
  }

  Future<void> _confirmLogout() async {
    final yes = await confirmDialog(
      context,
      title: 'Log out?',
      text: 'You will need your mobile number or email and your password to log in again.',
      yes: 'Log out',
      danger: true,
    );
    if (yes && mounted) await logout();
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
                    padding: const EdgeInsets.fromLTRB(AppGap.page, AppGap.l, AppGap.page, 110),
                    children: [
                      Row(
                        children: [
                          if (Navigator.canPop(context)) ...[
                            IconButton(
                              tooltip: 'Back',
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(Icons.arrow_back_rounded),
                            ),
                            const SizedBox(width: AppGap.xs),
                          ],
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: const Text('Profile', style: AppText.title),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppGap.l),
                      _identityCard(
                        isLoading: isLoading,
                        name: name,
                        email: email,
                        mobile: mobile,
                        gymName: gymName,
                        city: city,
                      ),
                      if (subscriptionExpiry != null) ...[
                        const SizedBox(height: AppGap.m),
                        _subscriptionCard(subscriptionExpiry, gymName),
                      ],
                      if (showError) ...[
                        const SizedBox(height: AppGap.m),
                        AppNote(
                          'Check your internet and try again.',
                          title: 'Could not load your profile',
                          status: Status.bad,
                          icon: Icons.cloud_off_rounded,
                          action: AppButton.soft(
                            'Try again',
                            onPressed: () =>
                                context.read<GymProfileCubit>().getGymProfile(),
                          ),
                        ),
                      ] else if (showSetup) ...[
                        const SizedBox(height: AppGap.m),
                        AppNote(
                          'Add your gym details to start adding members and plans.',
                          title: 'Set up your gym',
                          status: Status.attention,
                          icon: Icons.storefront_outlined,
                          action: AppButton.soft('Set up', onPressed: () {
                            _setUpGym();
                          }),
                        ),
                      ],
                      const SizedBox(height: AppGap.s),
                      const SectionTitle('Gym'),
                      RowsCard([
                        _item(
                          icon: Icons.storefront_outlined,
                          title: 'Gym details',
                          detail: 'Name, address and opening hours',
                          page: const GymDetailsPage(),
                        ),
                        _item(
                          icon: Icons.qr_code_2_rounded,
                          title: 'Check-in QR',
                          detail: 'The QR members scan at your gym',
                          page: const GymAttendanceSettingsPage(),
                        ),
                        _item(
                          icon: Icons.receipt_long_outlined,
                          title: 'Payments',
                          detail: 'All fees collected and receipts',
                          page: const TransactionDetailsPage(),
                        ),
                      ]),
                      const SizedBox(height: AppGap.s),
                      const SectionTitle('Account'),
                      RowsCard([
                        _item(
                          icon: Icons.lock_outline_rounded,
                          title: 'Change password',
                          page: const ChangePasswordPage(),
                        ),
                      ]),
                      const SizedBox(height: AppGap.s),
                      const SectionTitle('Help'),
                      RowsCard([
                        _item(
                          icon: Icons.help_outline_rounded,
                          title: 'Help & support',
                          detail: 'Questions, problems or feedback',
                          page: const HelpAndSupportPage(),
                        ),
                      ]),
                      const SizedBox(height: AppGap.page),
                      OutlinedButton.icon(
                        onPressed: logoutLoading ? null : _confirmLogout,
                        icon: const Icon(Icons.logout_rounded, size: 20),
                        label: Text(logoutLoading ? 'Logging out...' : 'Log out'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.error,
                          backgroundColor: AppColors.card,
                          minimumSize: const Size(double.infinity, 52),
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

  Future<void> _setUpGym() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CreateGymProfilePage()),
    );
    if (mounted) context.read<GymProfileCubit>().getGymProfile();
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
      return const AppCard(
        child: SizedBox(
          height: 90,
          child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
        ),
      );
    }

    final gymLine = gymName.isEmpty
        ? 'Gym not set up yet'
        : (city.isEmpty ? gymName : '$gymName, $city');

    return AppCard(
      child: Column(
        children: [
          Row(
            children: [
              InitialsAvatar(name.isEmpty ? 'Owner' : name, size: 56),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name.isEmpty ? 'Gym owner' : name,
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.section),
                    const SizedBox(height: 2),
                    Text(gymLine,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.detail.copyWith(
                            color: gymName.isEmpty
                                ? AppColors.warning
                                : AppColors.textSecondary)),
                  ],
                ),
              ),
            ],
          ),
          if (email.isNotEmpty || mobile.isNotEmpty) ...[
            const Divider(height: AppGap.xl, color: AppColors.divider),
            if (mobile.isNotEmpty) _contactLine(Icons.phone_outlined, mobile),
            if (email.isNotEmpty) _contactLine(Icons.mail_outline_rounded, email),
          ],
        ],
      ),
    );
  }

  Widget _contactLine(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.hint),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.detail.copyWith(color: AppColors.textPrimary)),
          ),
        ],
      ),
    );
  }

  Widget _subscriptionCard(DateTime expiry, String gymName) {
    final s = SubscriptionStatus.of(expiry, DateTime.now());
    final until = DateFormat('dd MMM yyyy').format(expiry.toLocal());
    final gym = gymName.isEmpty ? 'My Gym' : gymName;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppGap.s,
            runSpacing: AppGap.xs,
            children: [
              const Text('GymFlow subscription', style: AppText.bodyBold),
              StatusLabel(s.label, s.status),
            ],
          ),
          Text(s.detail, style: AppText.detail),
          const SizedBox(height: AppGap.m),
          if (s.expired || s.endingSoon)
            AppButton(
              s.expired ? 'Renew on WhatsApp' : 'Renew early on WhatsApp',
              iconWidget: const FaIcon(FontAwesomeIcons.whatsapp, size: 18),
              onPressed: () {
                SupportHelper.openWhatsApp(
                  message:
                      "Hello GymFlow Support, I want to renew my GymFlow subscription for gym '$gym'. Current status: ${s.label} (Plan was valid till $until).",
                );
              },
            )
          else
            AppButton.soft(
              'Ask about my subscription',
              wide: true,
              iconWidget: const FaIcon(FontAwesomeIcons.whatsapp, size: 18),
              onPressed: () {
                SupportHelper.openWhatsApp(
                  message:
                      "Hello GymFlow Support, I have a query regarding my GymFlow subscription for gym '$gym'. Current plan is active till $until.",
                );
              },
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- menu

  Widget _item({
    required IconData icon,
    required String title,
    String? detail,
    required Widget page,
  }) {
    return AppListRow(
      leading: Icon(icon, size: 24, color: AppColors.primary),
      title: title,
      detail: detail,
      trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.hint),
      onTap: () => _push(page),
    );
  }
}

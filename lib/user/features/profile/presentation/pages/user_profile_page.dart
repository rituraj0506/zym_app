import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';

import '../../../../../clear_screens.dart';
import '../../../../../owner/features/profile/presentation/pages/change_password_page.dart';
import '../../../../../utils/support_helper.dart';
import '../../../../../widgets/ui.dart';
import '../../../../member_logout.dart';
import '../../../../model/user_profile_response.dart';
import '../../../gyms/choose_gym_page.dart';
import '../../../home/presentation/cubit/user_dashboard_cubit.dart';
import '../../../payments/my_payments_page.dart';
import '../../../selfscan/presentation/widgets/scan_voice_switch.dart';
import '../cubit/user_profile_cubit.dart';
import '../cubit/user_profile_state.dart';

/// The member's Profile tab: who they are, the membership and payments, the gym,
/// settings, and logout.
class UserProfilePage extends StatefulWidget {
  const UserProfilePage({super.key});

  @override
  State<UserProfilePage> createState() => _UserProfilePageState();
}

class _UserProfilePageState extends State<UserProfilePage> {
  bool _loggingOut = false;

  @override
  void initState() {
    super.initState();
    context.read<UserProfileCubit>().getUserProfile();
  }

  Future<void> _load() => context.read<UserProfileCubit>().getUserProfile();

  Future<void> _logout() async {
    final yes = await confirmDialog(
      context,
      title: 'Log out?',
      text: 'You will need your mobile number or email and your password to log in again.',
      yes: 'Log out',
      danger: true,
    );
    if (!yes || !mounted) return;
    setState(() => _loggingOut = true);

    // Push token, saved login, saved pages (C-B1)...
    await MemberLogout.run();
    if (!mounted) return;
    // ...then empty the screens, so the next person never sees them (C-B3).
    clearScreens(context);
    Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
  }

  void _push(Widget page) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: BlocBuilder<UserProfileCubit, UserProfileState>(
          builder: (context, state) {
            final data = state is UserProfileDataSuccess ? state.response.data : null;
            final gym = data?.gym;
            final gyms = data?.gyms ?? 1;

            return RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                // Room under the last button for the round scan button
                padding: const EdgeInsets.fromLTRB(AppGap.page, AppGap.l, AppGap.page, 48),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(
                              header: true,
                              child: const Text('Profile', style: AppText.title)),
                          const SizedBox(height: AppGap.l),
                          if (data != null)
                            _identity(data)
                          // Settings and logout stay in reach without internet.
                          else if (state is UserProfileError)
                            AppNote(
                              state.message,
                              title: "Couldn't load your profile",
                              status: Status.bad,
                              icon: Icons.cloud_off_rounded,
                              action: AppButton.soft('Try again', onPressed: _load),
                            )
                          else
                            const AppCard(
                              child: SizedBox(
                                height: 90,
                                child: Center(
                                    child: CircularProgressIndicator(color: AppColors.primary)),
                              ),
                            ),
                          const SizedBox(height: AppGap.s),
                          const SectionTitle('Membership'),
                          if (data != null) ...[
                            _membership(data),
                            const SizedBox(height: AppGap.m),
                          ],
                          RowsCard([
                            _row(Icons.receipt_long_outlined, 'Payments',
                                'What you paid, and receipts', const MyPaymentsPage()),
                          ]),
                          if (gym != null) ...[
                            const SizedBox(height: AppGap.s),
                            const SectionTitle('Gym'),
                            _gymCard(data!, gym),
                          ],
                          if (gyms > 1) ...[
                            const SizedBox(height: AppGap.m),
                            RowsCard([
                              _row(Icons.swap_horiz_rounded, 'Change gym',
                                  'You are a member of $gyms gyms', const ChooseGymPage()),
                            ]),
                          ],
                          const SizedBox(height: AppGap.s),
                          const SectionTitle('Settings'),
                          RowsCard([
                            const ScanVoiceSwitch(),
                            _row(Icons.lock_outline_rounded, 'Change password', null,
                                const ChangePasswordPage()),
                          ]),
                          const SizedBox(height: AppGap.page),
                          OutlinedButton.icon(
                            onPressed: _loggingOut ? null : _logout,
                            icon: const Icon(Icons.logout_rounded, size: 20),
                            label: Text(_loggingOut ? 'Logging out...' : 'Log out'),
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
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _row(IconData icon, String title, String? detail, Widget page) => AppListRow(
        leading: Icon(icon, size: 24, color: AppColors.primary),
        title: title,
        detail: detail,
        trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.hint),
        onTap: () => _push(page),
      );

  Widget _identity(MemberData data) {
    final name = data.user?.name ?? 'Member';
    return AppCard(
      child: Row(
        children: [
          InitialsAvatar(name, photo: data.profilePhoto, size: 56),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.section),
                for (final text in [data.user?.mobNo, data.user?.email])
                  if (text != null && text.isNotEmpty)
                    Text(text,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.detail),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _membership(MemberData data) {
    String? date(String? iso) {
      final d = DateTime.tryParse(iso ?? '')?.toLocal();
      return d == null ? null : DateFormat('d MMM yyyy').format(d);
    }

    final ended = data.memberStatus == 'expired';
    final (label, color) = switch (data.memberStatus) {
      'expired' => ('Plan ended', AppColors.error),
      'inactive' => ('Inactive', AppColors.textSecondary),
      _ => ('Active', AppColors.success),
    };
    final since = date(data.joiningDate);
    final until = date(data.expiryDate);
    return DetailCard([
      DetailRow('Status', label, color: color),
      if (data.plan?.planName != null) DetailRow('Plan', data.plan!.planName!),
      if (until != null) DetailRow(ended ? 'Ended on' : 'Valid till', until),
      if (since != null) DetailRow('Member since', since),
    ]);
  }

  Widget _gymCard(MemberData data, GymModel gym) {
    final address = [
      for (final part in [gym.address, gym.city, gym.state, gym.pincode])
        if (part != null && part.trim().isNotEmpty) part.trim(),
    ].join(', ');
    final open = gym.openingTime ?? '', close = gym.closingTime ?? '';
    // Home has the number; the profile's answer doesn't.
    final phone = context.watch<UserDashboardCubit>().userDashboardResponse?.data?.gym?.phone;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(gym.gymName ?? '', style: AppText.section),
          if (address.isNotEmpty) _line(Icons.location_on_outlined, address),
          if (open.isNotEmpty && close.isNotEmpty)
            _line(Icons.schedule_rounded, '$open to $close'),
          if (phone != null && phone.isNotEmpty) ...[
            const SizedBox(height: AppGap.m),
            AppButton.soft(
              'Message gym',
              wide: true,
              iconWidget: const FaIcon(FontAwesomeIcons.whatsapp,
                  size: 20, color: AppColors.primaryDark),
              onPressed: () => SupportHelper.openWhatsApp(
                phone: phone,
                message: 'Hi ${gym.gymName ?? ''}, this is ${data.user?.name ?? 'a member'} '
                    '(${data.user?.mobNo ?? ''}). ',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _line(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(top: AppGap.s),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: AppColors.hint),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: AppText.detail)),
          ],
        ),
      );
}

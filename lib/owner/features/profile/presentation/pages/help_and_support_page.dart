import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../../utils/app_version.dart';
import '../../../../../utils/support_helper.dart';
import '../../../../../widgets/ui.dart';
import '../../../home/presentation/cubit/owner_dashboard_cubit.dart';
import '../../../home/presentation/cubit/owner_dashboard_state.dart';
import '../cubit/gym_profile_cubit.dart';
import '../cubit/gym_profile_state.dart';

class HelpAndSupportPage extends StatelessWidget {
  const HelpAndSupportPage({super.key});

  /// Uses the names of the buttons as they are in the app: change both together.
  static const _questions = [
    (
      'How do I add a new member?',
      "On Home, tap 'Add member'. Enter the name and mobile number, choose the plan and how it "
          "was paid, then tap 'Save member'. A new member gets a login, which you can share on WhatsApp.",
    ),
    (
      'How does QR attendance work?',
      "Tap the QR button in the middle of the bottom bar, then print the QR or keep it open at the "
          "desk. Members scan it with the app to check in and check out. It works only at the gym's "
          "saved location.\n\nFor a member without a phone, open their profile and tap "
          "'Mark Attendance'. It shows as Manual in the attendance list.",
    ),
    (
      'How can I share a fee receipt?',
      "In Members, open the menu of a member and tap 'Share receipt'. "
          "For an older payment, go to Profile, then Payments, and open the payment.",
    ),
    (
      'How do I create or edit plans?',
      "On Home, tap 'Plans'. 'Add plan' offers four lengths: Monthly, 3 Months, 6 Months and 1 Year. "
          "You set the price. A new price counts from the next time you add or renew a member.",
    ),
    (
      'How do I renew my GymFlow subscription?',
      'Your Profile shows how many days are left. Use the WhatsApp button there to renew '
          'or to ask about it.',
    ),
    (
      'Can I use GymFlow on more than one phone?',
      'Yes, log in with the same mobile number or email. If you change the password, the other '
          'phones are logged out.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    // For the messages to support
    String gymName = "My Gym";
    String ownerName = "Gym Owner";

    final gymState = context.watch<GymProfileCubit>().state;
    if (gymState is GymProfileDataSuccess) {
      gymName = gymState.profile.data?.gymName ?? gymName;
      ownerName = gymState.profile.data?.owner?.name ?? ownerName;
    } else {
      final dashState = context.watch<OwnerDashboardCubit>().state;
      if (dashState is OwnerDashboardLoaded) {
        gymName = dashState.dashboardData.data?.gym?.gymName ?? gymName;
        ownerName = dashState.dashboardData.data?.owner?.name ?? ownerName;
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Help & support')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(AppGap.page, 0, AppGap.page, AppGap.xl),
            children: [
              const SectionTitle('Contact us'),
              RowsCard([
                _contact(
                  const FaIcon(FontAwesomeIcons.whatsapp, size: 22, color: AppColors.whatsapp),
                  'Chat on WhatsApp',
                  'Questions, problems or feedback',
                  () => SupportHelper.openWhatsApp(
                    message:
                        "Hello GymFlow Support, I need assistance for my gym '$gymName' (Owner: $ownerName).",
                  ),
                ),
                _contact(
                  const Icon(Icons.phone_outlined, color: AppColors.primary),
                  'Call us',
                  '+${SupportHelper.superAdminCountryCode} ${SupportHelper.superAdminPhone}',
                  SupportHelper.callSupport,
                ),
                _contact(
                  const Icon(Icons.mail_outline_rounded, color: AppColors.primary),
                  'Email us',
                  SupportHelper.superAdminEmail,
                  () => SupportHelper.sendEmail(
                    subject: "GymFlow Support Request - $gymName",
                    body:
                        "Hello GymFlow Team,\n\nI am reaching out regarding my gym account:\nGym Name: $gymName\nOwner Name: $ownerName\n\nIssue Description:\n",
                  ),
                ),
              ]),
              const SizedBox(height: AppGap.s),
              const Text('We answer Mon - Sat, 9 AM - 8 PM.', style: AppText.detail),
              const SizedBox(height: AppGap.s),
              const SectionTitle('Common questions'),
              RowsCard([for (final (question, answer) in _questions) _question(question, answer)]),
              const SizedBox(height: AppGap.xl),
              const Text('GymFlow, version $appVersion',
                  textAlign: TextAlign.center, style: AppText.small),
            ],
          ),
        ),
      ),
    );
  }

  Widget _contact(Widget icon, String title, String detail, VoidCallback onTap) => AppListRow(
        leading: SizedBox(width: 24, child: Center(child: icon)),
        title: title,
        detail: detail,
        trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.hint),
        onTap: onTap,
      );

  Widget _question(String question, String answer) => ExpansionTile(
        title: Text(question, style: AppText.bodyBold),
        shape: const Border(),
        collapsedShape: const Border(),
        iconColor: AppColors.primary,
        collapsedIconColor: AppColors.hint,
        tilePadding: const EdgeInsets.symmetric(horizontal: AppGap.l),
        childrenPadding: const EdgeInsets.fromLTRB(AppGap.l, 0, AppGap.l, AppGap.l),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(answer, style: AppText.body.copyWith(color: AppColors.textSecondary)),
        ],
      );
}

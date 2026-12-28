import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../network/secure_storge.dart';
import '../home/presentation/cubit/user_dashboard_cubit.dart';
import '../notification/presentation/cubit/user_notification_cubit.dart';
import '../profile/presentation/cubit/user_profile_cubit.dart';

/// Another gym was chosen: nothing of the last one stays on the screens or on the phone,
/// and answers still on their way for it are refused.
Future<void> forgetGym(BuildContext context) async {
  final home = context.read<UserDashboardCubit>();
  final profile = context.read<UserProfileCubit>();
  context.read<UserNotificationCubit>().reset();
  SecureStorageService.refuseOldAnswers();
  home.reset();
  await home.clearDashboardCache();
  await profile.clearProfileCache();
}

/// After a scan. It may have opened another gym of the member, so the profile is
/// loaded again too.
Future<void> refreshAfterScan(BuildContext context) async {
  final home = context.read<UserDashboardCubit>();
  final profile = context.read<UserProfileCubit>();
  home.fetchUserDashboard(forceRefresh: true).ignore();
  await profile.clearProfileCache();
  await profile.getUserProfile();
}

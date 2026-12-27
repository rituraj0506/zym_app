import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'network/account_pause.dart';
import 'network/secure_storge.dart';
import 'network/session.dart';
import 'owner/features/expiredplan/presentation/cubit/expired_plan_cubit.dart';
import 'owner/features/fee/cubit/transaction_details_cubit.dart';
import 'owner/features/home/presentation/cubit/owner_dashboard_cubit.dart';
import 'owner/features/member/presentation/cubit/active_member_cubit.dart';
import 'owner/features/member/presentation/cubit/inactive_member_cubit.dart';
import 'owner/features/member/presentation/cubit/member_cubit.dart';
import 'user/api_service/fcm_service.dart';
import 'user/features/home/presentation/cubit/user_dashboard_cubit.dart';
import 'user/features/notification/presentation/cubit/user_notification_cubit.dart';
import 'user/features/profile/presentation/cubit/user_profile_cubit.dart';

final appNavigatorKey = GlobalKey<NavigatorState>();

/// The login has ended (expired, or the password was changed on another phone):
/// clears the same things as the owner's and the member's logout, then opens the
/// login page with a short message (none when the user chose to log out).
Future<void> showLoginAfterSessionEnd({String? message = Session.endedMessage}) async {
  await SecureStorageService.clearAll();
  AccountPause.current.value = null;
  final prefs = await SharedPreferences.getInstance();
  await prefs.clear();

  FCMService.stopAndForgetDevice().ignore();

  final context = appNavigatorKey.currentContext;
  if (context == null || !context.mounted) return; // the splash reads the empty storage

  context.read<OwnerDashboardCubit>().clearDashboard();
  context.read<MemberCubit>().clearMembers();
  context.read<ActiveMemberCubit>().reset();
  context.read<InActiveMemberCubit>().reset();
  context.read<ExpiredPlanCubit>().clearMemberShip();
  context.read<TransactionDetailsCubit>().clearTransaction();
  context.read<UserDashboardCubit>().reset();
  context.read<UserNotificationCubit>().reset();
  context.read<UserProfileCubit>().clearProfileCache();

  final messenger = ScaffoldMessenger.of(context);
  appNavigatorKey.currentState!.pushNamedAndRemoveUntil('/login', (_) => false);
  messenger.clearSnackBars();
  if (message != null) messenger.showSnackBar(SnackBar(content: Text(message)));
}

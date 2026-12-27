import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'owner/features/attendance/presentation/cubit/attendance_by_date_cubit.dart';
import 'owner/features/attendance/presentation/cubit/attendance_cubit.dart';
import 'owner/features/expiredplan/presentation/cubit/expired_plan_cubit.dart';
import 'owner/features/fee/cubit/member_fee_cubit.dart';
import 'owner/features/fee/cubit/transaction_details_cubit.dart';
import 'owner/features/home/presentation/cubit/owner_dashboard_cubit.dart';
import 'owner/features/member/presentation/cubit/active_member_cubit.dart';
import 'owner/features/member/presentation/cubit/inactive_member_cubit.dart';
import 'owner/features/member/presentation/cubit/member_cubit.dart';
import 'owner/features/member/presentation/cubit/search_member_cubit.dart';
import 'owner/features/plan/presentation/cubit/plan_cubit.dart';
import 'owner/features/profile/presentation/cubit/gym_profile_cubit.dart';
import 'owner/features/sendnotification/presentation/cubit/send_notification_cubit.dart';
import 'user/features/home/presentation/cubit/user_dashboard_cubit.dart';
import 'user/features/notification/presentation/cubit/user_notification_cubit.dart';
import 'user/features/profile/presentation/cubit/user_profile_cubit.dart';

/// Every logout calls this: empties all screens kept in memory, so the next user of
/// this phone never sees the last one's gym. A cubit added in main.dart belongs here
/// too (test/gym_data_on_phone_test.dart fails without it).
void clearScreens(BuildContext context) {
  context.read<OwnerDashboardCubit>().clearDashboard();
  context.read<UserDashboardCubit>().reset();
  context.read<UserNotificationCubit>().reset();
  context.read<GymProfileCubit>().reset();
  context.read<PlanCubit>().reset();
  context.read<MemberCubit>().clearMembers();
  context.read<SearchMemberCubit>().reset();
  context.read<ActiveMemberCubit>().reset();
  context.read<InActiveMemberCubit>().reset();
  context.read<UserProfileCubit>().clearProfileCache().ignore();
  context.read<AttendanceCubit>().reset();
  context.read<ExpiredPlanCubit>().clearMemberShip();
  context.read<AttendanceByDateCubit>().reset();
  context.read<SendNotificationCubit>().reset();
  context.read<MemberFeeCubit>().reset();
  context.read<TransactionDetailsCubit>().clearTransaction();
  imageCache.clear();
  imageCache.clearLiveImages();
}

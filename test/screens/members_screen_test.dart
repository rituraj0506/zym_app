// Screenshots of the owner's Members tab with sample data (see screenshot_helper.dart).
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/fee/cubit/member_fee_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/active_member_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/active_member_state.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/inactive_member_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/inactive_member_state.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/member_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/member_state.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/search_member_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/search_member_state.dart';
import 'package:zymmanagement/owner/features/member/presentation/pages/member_details_page.dart';
import 'package:zymmanagement/owner/models/search_member_response.dart';
import 'package:zymmanagement/theme/app_theme.dart';

import 'screenshot_helper.dart';

String _day(int days) {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day + days, 12).toUtc().toIso8601String();
}

MemberData member(String name, String phone, String status, int endsIn,
    {String plan = '1 Month', int months = 1, bool existing = false, int lastVisit = 0}) {
  return MemberData.fromJson({
    '_id': name.toLowerCase().replaceAll(' ', '_'),
    'name': name,
    'mobNo': phone,
    'memberStatus': status,
    'expiryDate': _day(endsIn),
    'lastAttendanceDate': _day(-lastVisit),
    'isExistingMember': existing,
    'hasReceipt': !existing,
    if (!existing)
      'plan': {'_id': 'p$months', 'planName': plan, 'durationInMonths': months, 'price': 1000 * months},
  });
}

final sampleMembers = [
  member('Priya Sharma', '9811111111', 'active', 0),
  member('Arjun Mehta', '9822222222', 'active', 3, plan: 'Quarterly', months: 3),
  member('Sneha Patil', '9833333333', 'active', 45, plan: '6 Months', months: 6),
  member('Vikram Singh', '9844444444', 'expired', -4),
  member('Karan Joshi', '9855555555', 'active', 120, existing: true),
  member('Neha Gupta', '9866666666', 'active', 200, plan: 'Annual', months: 12),
  member('Rohit Kumar', '9877777777', 'active', 18),
  member('Mohammed Abdul Rahman', '9888888888', 'expired', -52, plan: 'Premium Strength Annual', months: 12),
];

class FakeMemberCubit extends MemberCubit {
  MemberState fixed;
  int loads = 0;
  FakeMemberCubit(this.fixed);
  @override
  Future<void> getAllMembers({bool isRefresh = false}) async {
    loads++;
    emit(fixed);
  }

  @override
  Future<void> refreshMembers() => getAllMembers(isRefresh: true);
}

class FakeActiveCubit extends ActiveMemberCubit {
  final ActiveMemberState fixed;
  FakeActiveCubit(this.fixed);
  @override
  Future<void> getActiveMembers({bool isRefresh = false}) async => emit(fixed);
}

class FakeInactiveCubit extends InActiveMemberCubit {
  final InActiveMemberState fixed;
  FakeInactiveCubit(this.fixed);
  @override
  Future<void> getINActiveMembers({bool isRefresh = false}) async => emit(fixed);
}

class FakeSearchCubit extends SearchMemberCubit {
  @override
  Future<void> searchMembers({required String keyword}) async {
    final k = keyword.toLowerCase();
    final found = sampleMembers.where((m) => m.name.toLowerCase().contains(k)).toList();
    emit(SearchMemberLoaded(SearchMemberResponse(success: true, totalMembers: found.length, data: found)));
  }
}

MemberLoaded loadedAll([List<MemberData>? list, int? total]) => MemberLoaded(
      members: list ?? sampleMembers,
      hasNextPage: false,
      currentPage: 1,
      total: total ?? (list ?? sampleMembers).length,
    );

Widget membersApp(FakeMemberCubit cubit, {ActiveMemberState? active, InActiveMemberState? inactive}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,
    home: MultiBlocProvider(
      providers: [
        BlocProvider<MemberCubit>.value(value: cubit),
        BlocProvider<ActiveMemberCubit>(
          create: (_) => FakeActiveCubit(active ??
              ActiveMemberLoaded(
                  members: sampleMembers.where((m) => m.memberStatus == 'active').toList(),
                  hasMore: false,
                  total: 6)),
        ),
        BlocProvider<InActiveMemberCubit>(
          create: (_) => FakeInactiveCubit(inactive ??
              InActiveMemberLoaded(
                  members: [member('Rohit Kumar', '9877777777', 'active', 18, lastVisit: 9)],
                  hasMore: false,
                  inactiveAfterDays: 7,
                  total: 1)),
        ),
        BlocProvider<SearchMemberCubit>(create: (_) => FakeSearchCubit()),
        BlocProvider<MemberFeeCubit>(create: (_) => MemberFeeCubit()),
      ],
      child: const MemberDetailsPage(),
    ),
  );
}

void main() {
  setUpAll(loadRealFonts);

  final cases = <(String, FakeMemberCubit Function())>[
    ('members_all', () => FakeMemberCubit(loadedAll(sampleMembers, 248))),
    ('members_empty', () => FakeMemberCubit(loadedAll(const [], 0))),
  ];

  for (final (name, make) in cases) {
    testWidgets('screenshot: $name', (t) async {
      usePhoneSize(t);
      final key = GlobalKey();
      await t.pumpWidget(RepaintBoundary(key: key, child: membersApp(make())));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      await savePng(t, key, name);
    }, skip: screenshotDir == null);
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../../widgets/ui.dart';
import '../../../../widgets/segmented_tabs.dart';
import '../cubit/attendance_cubit.dart';
import '../cubit/attendance_state.dart';
import '../widgets/attendance_visit_tile.dart';
import 'attendance_by_date.dart';

/// Owner's Attendance tab: today's check-ins, who is inside, who has left.
class AttendanceDetailsPage extends StatefulWidget {
  const AttendanceDetailsPage({super.key});

  @override
  State<AttendanceDetailsPage> createState() => _AttendanceDetailsPageState();
}

class _AttendanceDetailsPageState extends State<AttendanceDetailsPage> {
  int selectedTab = 0;
  final TextEditingController searchController = TextEditingController();
  String query = '';

  @override
  void initState() {
    super.initState();
    context.read<AttendanceCubit>().fetchAttendanceData();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() =>
      context.read<AttendanceCubit>().fetchAttendanceData();

  Future<void> _openPastDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime.now(),
      helpText: 'Attendance for',
    );
    if (picked == null || !mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AttendanceByDate(selectedDate: picked)),
    );
  }

  List<AttendanceVisit> _sorted(List<AttendanceVisit> list) {
    final out = [...list];
    out.sort(
      (a, b) => (b.checkIn ?? DateTime(0)).compareTo(a.checkIn ?? DateTime(0)),
    );
    return out;
  }

  List<AttendanceVisit> _filter(List<AttendanceVisit> list) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return list;
    return list
        .where((v) => v.name.toLowerCase().contains(q) || v.phone.contains(q))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BlocConsumer<AttendanceCubit, AttendanceState>(
        listenWhen: (_, s) => s is AttendanceError,
        listener: (context, state) {
          // Shown as a message only when a list is already on screen.
          final cubit = context.read<AttendanceCubit>();
          if (state is AttendanceError &&
              cubit.todayAttendanceResponseModel != null) {
            showAppMessage(context, state.message, failed: true);
          }
        },
        builder: (context, state) {
          final cubit = context.read<AttendanceCubit>();
          final hasData = cubit.todayAttendanceResponseModel != null;

          final all = _sorted(
            (cubit.todayAttendanceResponseModel?.data ?? [])
                .map(AttendanceVisit.fromAll)
                .toList(),
          );
          final inside = _sorted(
            (cubit.todayPresentMembersResponseModel?.data ?? [])
                .map(AttendanceVisit.fromPresent)
                .toList(),
          );
          final left = _sorted(
            (cubit.todayCheckedOutResponseModel?.data ?? [])
                .map(AttendanceVisit.fromCheckedOut)
                .toList(),
          );

          final counts = hasData
              ? [
                  cubit.todayAttendanceResponseModel?.totalAttendance ??
                      all.length,
                  cubit.todayPresentMembersResponseModel?.totalPresent ??
                      inside.length,
                  cubit.todayCheckedOutResponseModel?.totalCheckedOut ??
                      left.length,
                ]
              : <int?>[null, null, null];

          final list = _filter([all, inside, left][selectedTab]);

          Widget body;
          if (!hasData && state is AttendanceError) {
            body = ErrorView(state.message,
                title: 'Could not load attendance', onRetry: _refresh);
          } else if (!hasData) {
            body = const LoadingList();
          } else {
            body = _visitList(
              list,
              total: [all, inside, left][selectedTab].length,
            );
          }

          return SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(AppGap.page, AppGap.l, AppGap.page, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          PageHeader(
                            'Attendance',
                            detail: 'Today, ${DateFormat('EEE d MMM').format(DateTime.now())}',
                            actions: [
                              SmallButton('Past days',
                                  icon: const Icon(Icons.calendar_today_outlined, size: 18),
                                  onPressed: _openPastDay),
                            ],
                          ),
                          const SizedBox(height: AppGap.l),
                          AppSearchField(
                            controller: searchController,
                            hint: 'Search today\'s check-ins',
                            onChanged: (v) => setState(() => query = v),
                          ),
                          const SizedBox(height: AppGap.m),
                          SegmentedTabs(
                            items: [
                              SegmentItem('All', counts[0]),
                              SegmentItem('Inside', counts[1]),
                              SegmentItem('Left', counts[2]),
                            ],
                            selected: selectedTab,
                            onChanged: (i) => setState(() => selectedTab = i),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: _refresh,
                        child: body,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------- list

  Widget _visitList(List<AttendanceVisit> list, {required int total}) {
    if (list.isEmpty) {
      final searching = query.trim().isNotEmpty && total > 0;
      final (icon, title, message) = searching
          ? (
              Icons.search_off_rounded,
              'No one found',
              'Nobody named "${query.trim()}" checked in today.',
            )
          : switch (selectedTab) {
              1 => (
                Icons.meeting_room_outlined,
                'No one is inside',
                'Members who check in and have not left yet show here.',
              ),
              2 => (
                Icons.logout_rounded,
                'No one has left yet',
                'Members who check out today show here.',
              ),
              _ => (
                Icons.qr_code_scanner_rounded,
                'No check-ins yet today',
                'Members check in by scanning your gym QR, or you can mark them from their profile.',
              ),
            };
      return EmptyView(icon: icon, title: title, text: message);
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(AppGap.page, 0, AppGap.page, 60),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) => AttendanceVisitTile(visit: list[i]),
    );
  }
}

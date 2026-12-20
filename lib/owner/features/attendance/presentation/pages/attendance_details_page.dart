import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';

import '../../../../../theme/app_colors.dart';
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
      backgroundColor: AppColors.background,
      body: BlocConsumer<AttendanceCubit, AttendanceState>(
        listenWhen: (_, s) => s is AttendanceError,
        listener: (context, state) {
          // Shown as a message only when a list is already on screen.
          final cubit = context.read<AttendanceCubit>();
          if (state is AttendanceError &&
              cubit.todayAttendanceResponseModel != null) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(state.message)));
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
            body = _errorView(state.message);
          } else if (!hasData) {
            body = _loadingList();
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
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _header(),
                          const SizedBox(height: 16),
                          _searchField(),
                          const SizedBox(height: 14),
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
                        color: AppColors.primary,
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

  // ---------------------------------------------------------------- header

  Widget _header() {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Attendance',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Today, ${DateFormat('EEE d MMM').format(DateTime.now())}',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        OutlinedButton.icon(
          onPressed: _openPastDay,
          icon: const Icon(Icons.calendar_today_outlined, size: 17),
          label: const Text(
            'Past days',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.textPrimary,
            backgroundColor: Colors.white,
            side: BorderSide(color: AppColors.border.withValues(alpha: .9)),
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
    );
  }

  Widget _searchField() {
    return TextField(
      controller: searchController,
      onChanged: (v) => setState(() => query = v),
      style: const TextStyle(fontSize: 14.5),
      decoration: InputDecoration(
        hintText: 'Search today\'s check-ins',
        hintStyle: const TextStyle(color: AppColors.hint, fontSize: 14),
        prefixIcon: const Icon(Icons.search_rounded, color: AppColors.hint),
        suffixIcon: query.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear',
                onPressed: () {
                  searchController.clear();
                  FocusScope.of(context).unfocus();
                  setState(() => query = '');
                },
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.border.withValues(alpha: .9)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
        ),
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
      return LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: c.maxHeight,
            child: _emptyView(icon, title, message),
          ),
        ),
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 110),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) => AttendanceVisitTile(visit: list[i]),
    );
  }

  // ---------------------------------------------------------------- states

  Widget _loadingList() {
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 110),
      itemCount: 7,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, _) => Shimmer.fromColors(
        baseColor: const Color(0xFFE9EAF0),
        highlightColor: const Color(0xFFF6F7FA),
        child: Container(
          height: 70,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              const CircleAvatar(radius: 22, backgroundColor: Colors.white),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(height: 12, width: 130, color: Colors.white),
                    const SizedBox(height: 8),
                    Container(height: 10, width: 170, color: Colors.white),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyView(IconData icon, String title, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 0, 32, 80),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 64,
              width: 64,
              decoration: const BoxDecoration(
                color: AppColors.primaryLight,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppColors.primary, size: 30),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorView(String message) {
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: SizedBox(
          height: c.maxHeight,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(32, 0, 32, 80),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.cloud_off_rounded,
                    size: 44,
                    color: AppColors.hint,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Could not load attendance',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: _refresh,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

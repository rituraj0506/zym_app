import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../../widgets/ui.dart';
import '../cubit/attendance_by_date_cubit.dart';
import '../cubit/attendance_by_date_state.dart';
import '../widgets/attendance_visit_tile.dart';

/// Attendance for one past (or chosen) day, opened from "Past days".
class AttendanceByDate extends StatefulWidget {
  final DateTime selectedDate;

  const AttendanceByDate({super.key, required this.selectedDate});

  @override
  State<AttendanceByDate> createState() => _AttendanceByDateState();
}

class _AttendanceByDateState extends State<AttendanceByDate> {
  late DateTime day = widget.selectedDate;
  final TextEditingController searchController = TextEditingController();
  String query = '';

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> _load() {
    if (!mounted) return Future.value();
    return context
        .read<AttendanceByDateCubit>()
        .fetchAttendanceByDate(selectedDate: day);
  }

  bool get _isToday {
    final n = DateTime.now();
    return day.year == n.year && day.month == n.month && day.day == n.day;
  }

  Future<void> _changeDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(2024),
      lastDate: DateTime.now(),
      helpText: 'Attendance for',
    );
    if (picked == null || !mounted) return;
    setState(() {
      day = picked;
      query = '';
      searchController.clear();
    });
    _load();
  }

  String _cleanError(String message) =>
      message.startsWith('Exception:') ? message.substring(10).trim() : message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: Navigator.of(context).canPop() ? 0 : AppGap.page,
        title: const Text('Attendance'),
      ),
      body: BlocBuilder<AttendanceByDateCubit, AttendanceByDateState>(
        builder: (context, state) {
          final visits = state is AttendanceByDateLoaded
              ? ((state.attendance.data ?? []).map(visitFromByDate).toList()
                ..sort((a, b) =>
                    (b.checkIn ?? DateTime(0)).compareTo(a.checkIn ?? DateTime(0))))
              : <AttendanceVisit>[];
          final q = query.trim().toLowerCase();
          final shown = q.isEmpty
              ? visits
              : visits
                  .where((v) => v.name.toLowerCase().contains(q) || v.phone.contains(q))
                  .toList();

          Widget body;
          if (state is AttendanceByDateError) {
            body = ErrorView(_cleanError(state.message),
                title: 'Could not load attendance', onRetry: _load);
          } else if (state is! AttendanceByDateLoaded) {
            body = const LoadingList();
          } else if (visits.isEmpty) {
            body = EmptyView(
              icon: Icons.event_busy_outlined,
              title: 'No check-ins on this day',
              text: 'Nobody checked in on ${DateFormat('d MMMM yyyy').format(day)}.',
            );
          } else if (shown.isEmpty) {
            body = EmptyView(
              icon: Icons.search_off_rounded,
              title: 'No one found',
              text: 'Nobody named "${query.trim()}" checked in on this day.',
            );
          } else {
            body = ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(AppGap.page, 0, AppGap.page, AppGap.xl),
              itemCount: shown.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) =>
                  AttendanceVisitTile(visit: shown[i], pastDay: !_isToday),
            );
          }

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppGap.page, AppGap.xs, AppGap.page, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _dayHeader(state is AttendanceByDateLoaded ? visits : null),
                        const SizedBox(height: AppGap.m),
                        AppSearchField(
                          controller: searchController,
                          hint: 'Search by name or mobile number',
                          onChanged: (v) => setState(() => query = v),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _load,
                      child: body,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _dayHeader(List<AttendanceVisit>? visits) {
    String summary = ' ';
    if (visits != null) {
      final n = visits.length;
      final open = visits.where((v) => !v.checkedOut).length;
      summary = '$n ${n == 1 ? 'check-in' : 'check-ins'}';
      if (open > 0) {
        summary += _isToday ? '  \u00B7  $open inside' : '  \u00B7  $open without check-out';
      }
    }

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(DateFormat('EEE, d MMM yyyy').format(day), style: AppText.section),
              Text(summary, style: AppText.detail),
            ],
          ),
        ),
        const SizedBox(width: AppGap.m),
        SmallButton('Change date',
            icon: const Icon(Icons.calendar_today_outlined, size: 18), onPressed: _changeDate),
      ],
    );
  }
}

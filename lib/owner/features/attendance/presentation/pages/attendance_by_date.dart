import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';

import '../../../../../theme/app_colors.dart';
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
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: Navigator.of(context).canPop() ? 0 : 18,
        title: const Text(
          'Attendance',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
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
            body = _message(
              icon: Icons.cloud_off_rounded,
              title: 'Could not load attendance',
              text: _cleanError(state.message),
              retry: true,
            );
          } else if (state is! AttendanceByDateLoaded) {
            body = _loadingList();
          } else if (visits.isEmpty) {
            body = _message(
              icon: Icons.event_busy_outlined,
              title: 'No check-ins on this day',
              text: 'Nobody checked in on ${DateFormat('d MMMM yyyy').format(day)}.',
            );
          } else if (shown.isEmpty) {
            body = _message(
              icon: Icons.search_off_rounded,
              title: 'No one found',
              text: 'Nobody named "${query.trim()}" checked in on this day.',
            );
          } else {
            body = ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 32),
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
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _dayHeader(state is AttendanceByDateLoaded ? visits : null),
                        const SizedBox(height: 14),
                        _searchField(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: RefreshIndicator(
                      color: AppColors.primary,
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
              Text(
                DateFormat('EEEE, d MMMM yyyy').format(day),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                summary,
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        OutlinedButton.icon(
          onPressed: _changeDate,
          icon: const Icon(Icons.calendar_today_outlined, size: 17),
          label: const Text(
            'Change date',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.textPrimary,
            backgroundColor: Colors.white,
            side: BorderSide(color: AppColors.border.withValues(alpha: .9)),
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
        hintText: 'Search by name or mobile number',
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

  Widget _loadingList() {
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 32),
      itemCount: 7,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, _) => Shimmer.fromColors(
        baseColor: const Color(0xFFE9EAF0),
        highlightColor: const Color(0xFFF6F7FA),
        child: Container(
          height: 70,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  Widget _message({
    required IconData icon,
    required String title,
    required String text,
    bool retry = false,
  }) {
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
                    text,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                  if (retry) ...[
                    const SizedBox(height: 16),
                    OutlinedButton(onPressed: _load, child: const Text('Retry')),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

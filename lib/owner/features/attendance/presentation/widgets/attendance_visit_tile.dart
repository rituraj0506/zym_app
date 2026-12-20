import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../theme/app_colors.dart';
import '../../../../models/attendance_by_date_response.dart' as by_date;
import '../../../../models/today_attendance_response.dart';
import '../../../../models/today_checkoutmember_response.dart';
import '../../../../models/today_presentmember_response.dart';
import 'attendance_source_badge.dart';
import 'package:zymmanagement/utils/photo_config.dart'; // PHOTO: off for now

/// One check-in as the list shows it, whichever API list it came from.
class AttendanceVisit {
  final String name;
  final String phone;
  final String photo;
  final DateTime? checkIn;
  final DateTime? checkOut;
  final bool checkedOut;
  final bool autoCheckout;
  final String? source;
  final String? checkOutSource;
  final bool flagged;

  const AttendanceVisit({
    required this.name,
    required this.phone,
    required this.photo,
    required this.checkIn,
    required this.checkOut,
    required this.checkedOut,
    required this.autoCheckout,
    required this.source,
    required this.checkOutSource,
    required this.flagged,
  });

  static DateTime? _time(String? v) =>
      v == null || v.isEmpty ? null : DateTime.tryParse(v)?.toLocal();

  /// The member's own name; older records only have it on the login user.
  static String _name(dynamic member) {
    final own = (member?.name as String?)?.trim() ?? '';
    if (own.isNotEmpty) return own;
    return (member?.user?.name as String?)?.trim() ?? '';
  }

  static String _phone(dynamic member) {
    final own = (member?.mobNo as String?)?.trim() ?? '';
    if (own.isNotEmpty) return own;
    return member?.user?.mobNo?.toString() ?? '';
  }

  factory AttendanceVisit.fromAll(AttendanceData d) => AttendanceVisit(
    name: _name(d.member),
    phone: _phone(d.member),
    photo: d.member?.profilePhoto ?? '',
    checkIn: _time(d.checkInTime),
    checkOut: _time(d.checkOutTime),
    checkedOut: d.status == 'checked-out' || _time(d.checkOutTime) != null,
    autoCheckout: d.autoCheckout == true,
    source: d.source,
    checkOutSource: d.checkOutSource,
    flagged: d.flagged,
  );

  factory AttendanceVisit.fromPresent(PresentMemberData d) => AttendanceVisit(
    name: _name(d.member),
    phone: _phone(d.member),
    photo: d.member?.profilePhoto ?? '',
    checkIn: _time(d.checkInTime),
    checkOut: null,
    checkedOut: false,
    autoCheckout: false,
    source: d.source,
    checkOutSource: d.checkOutSource,
    flagged: d.flagged,
  );

  factory AttendanceVisit.fromCheckedOut(CheckedOutData d) => AttendanceVisit(
    name: _name(d.member),
    phone: _phone(d.member),
    photo: d.member?.profilePhoto ?? '',
    checkIn: _time(d.checkInTime),
    checkOut: _time(d.checkOutTime),
    checkedOut: true,
    autoCheckout: d.autoCheckout == true,
    source: d.source,
    checkOutSource: d.checkOutSource,
    flagged: d.flagged,
  );
}

/// An entry from the attendance-by-date list (a past day).
AttendanceVisit visitFromByDate(by_date.AttendanceData d) => AttendanceVisit(
  name: AttendanceVisit._name(d.member),
  phone: AttendanceVisit._phone(d.member),
  photo: d.member?.profilePhoto ?? '',
  checkIn: AttendanceVisit._time(d.checkInTime),
  checkOut: AttendanceVisit._time(d.checkOutTime),
  checkedOut:
      d.status == 'checked-out' ||
      AttendanceVisit._time(d.checkOutTime) != null,
  autoCheckout: d.autoCheckout == true,
  source: d.source,
  checkOutSource: d.checkOutSource,
  flagged: d.flagged,
);

/// "1h 28m", "45m".
String visitDuration(DateTime from, DateTime to) {
  final minutes = to.difference(from).inMinutes;
  if (minutes < 1) return '<1m';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '${m}m';
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}

/// One check-in row: who, In / Out times, Inside / Left and how long.
/// On a past day ([pastDay]) a visit without a check-out says so.
class AttendanceVisitTile extends StatelessWidget {
  final AttendanceVisit visit;
  final bool pastDay;

  const AttendanceVisitTile({
    super.key,
    required this.visit,
    this.pastDay = false,
  });

  static const green = Color(0xFF16A34A);
  static final _time = DateFormat('h:mm a');

  @override
  Widget build(BuildContext context) {
    final v = visit;
    final now = DateTime.now();
    final inside = !v.checkedOut;
    final inText = v.checkIn == null ? '' : 'In ${_time.format(v.checkIn!)}';
    final outText = v.checkOut == null
        ? ''
        : 'Out ${_time.format(v.checkOut!)}';
    final times = [
      inText,
      outText,
    ].where((t) => t.isNotEmpty).join('  \u00B7  ');

    String? duration;
    if (v.checkIn != null) {
      final end = v.checkOut ?? (inside && !pastDay ? now : null);
      if (end != null && end.isAfter(v.checkIn!)) {
        duration = visitDuration(v.checkIn!, end);
      }
    }

    final hasPhoto = showPhoto(v.photo);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: .7)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: AppColors.primaryLight,
            backgroundImage: hasPhoto
                ? NetworkImage(v.photo.replaceAll('127.0.0.1', '10.0.2.2'))
                : null,
            onBackgroundImageError: hasPhoto ? (_, _) {} : null,
            child: hasPhoto
                ? null
                : Text(
                    _initials(v.name),
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        v.name.isEmpty ? 'Member' : v.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    AttendanceSourceBadge(
                      source: v.source,
                      checkOutSource: v.checkOutSource,
                      flagged: v.flagged,
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  times,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _pill(
                inside
                    ? (pastDay ? 'No check-out' : 'Inside')
                    : (v.autoCheckout ? 'Auto out' : 'Left'),
                inside && !pastDay ? green : AppColors.textSecondary,
              ),
              if (duration != null) ...[
                const SizedBox(height: 5),
                Text(
                  duration,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

String _initials(String text) {
  final parts = text
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) {
    final s = parts.first;
    return s.substring(0, s.length >= 2 ? 2 : 1).toUpperCase();
  }
  return (parts[0][0] + parts[1][0]).toUpperCase();
}

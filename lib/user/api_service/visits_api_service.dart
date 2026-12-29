import 'package:dio/dio.dart';

import '../../network/app_error.dart';
import '../../network/dio_client.dart';
import '../../network/retry.dart';

/// One visit of a member.
class Visit {
  final DateTime day;
  final DateTime? checkIn;

  /// Null also when the server closed the visit at night: that time isn't when the
  /// member left.
  final DateTime? checkOut;

  Visit.fromJson(Map json)
      : day = DateTime.parse(json['day'] as String),
        checkIn = DateTime.tryParse('${json['checkInTime']}')?.toLocal(),
        checkOut = json['autoCheckout'] == true
            ? null
            : DateTime.tryParse('${json['checkOutTime']}')?.toLocal();
}

class VisitMonth {
  final List<Visit> visits;

  /// The month of the first visit, "2026-08". Null: never came.
  final String? firstMonth;

  VisitMonth.fromJson(Map json)
      : visits = [for (final d in json['days'] as List? ?? const []) Visit.fromJson(d as Map)],
        firstMonth = json['firstMonth'] as String?;
}

class VisitsApiService {
  /// [month]: "2026-12".
  static Future<VisitMonth> month(String month) async {
    final body = (await DioClient.dio
            .get('/member-dashboard/attendance', queryParameters: {'month': month}))
        .data;
    if (body['success'] != true) throw AppError.from(body['message']);
    return VisitMonth.fromJson(body['data'] as Map);
  }

  static Future<void> saveWeeklyGoal(int goal) async {
    final response = await DioClient.dio.put(
      '/member-dashboard/weekly-goal',
      data: {'goal': goal},
      options: Options(extra: {...RetryInterceptor.safeToRepeat}),
    );
    if (response.data['success'] != true) throw AppError.from(response.data['message']);
  }
}

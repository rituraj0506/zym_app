import 'package:dio/dio.dart';

import '../network/dio_client.dart';
import '../utils/location_helper.dart';

/// Self check-in (member scans the gym QR) and the owner's settings for it.
/// Every call returns the response body on success, and throws a
/// `{"type", "message", ...}` map otherwise (like ManualAttendanceApiService).
class SelfAttendanceApiService {
  /// MEMBER: scan of the gym QR + current location.
  static Future<Map<String, dynamic>> selfScan({
    required String qr,
    required LocationFix fix,
  }) {
    return _send(
      () => DioClient.dio.post(
        "/attendance/self-scan",
        data: {"qr": qr, ...fix.toJson()},
      ),
    );
  }

  /// OWNER: location, radius and the QR text.
  static Future<Map<String, dynamic>> getSettings() {
    return _send(
      () => DioClient.dio.get("/gym-profile/attendance-settings"),
    );
  }

  /// OWNER: lat+lng and/or radiusM.
  static Future<Map<String, dynamic>> updateSettings({
    double? lat,
    double? lng,
    int? radiusM,
  }) {
    final body = <String, dynamic>{
      "lat": ?lat,
      "lng": ?lng,
      "radiusM": ?radiusM,
    };
    return _send(
      () => DioClient.dio.put(
        "/gym-profile/attendance-settings",
        data: body,
      ),
    );
  }

  /// OWNER: new QR; every old printed QR stops working.
  static Future<Map<String, dynamic>> rotateQr() {
    return _send(
      () => DioClient.dio.post("/gym-profile/attendance-qr/rotate"),
    );
  }

  static Future<Map<String, dynamic>> _send(
    Future<Response<dynamic>> Function() request,
  ) async {
    try {
      final response = await request();
      final data = response.data is Map
          ? Map<String, dynamic>.from(response.data)
          : <String, dynamic>{};

      if (data["success"] == true) return data;

      throw {
        "type": data["type"] ?? "unknown",
        "message": data["message"] ?? "Something went wrong",
      };
    } on DioException catch (e) {
      final body = e.response?.data;
      final data =
          body is Map ? Map<String, dynamic>.from(body) : <String, dynamic>{};
      throw {
        ...data,
        "type": data["type"] ?? "server-error",
        "message": data["message"] ??
            (e.error is String ? e.error : "Something went wrong"),
      };
    }
  }
}

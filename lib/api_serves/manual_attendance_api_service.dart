import 'package:dio/dio.dart';

import '../network/dio_client.dart';

/// Owner marks a member's attendance by hand (POST /attendance/manual).
class ManualAttendanceApiService {

  /// OWNER MARKS A MEMBER BY HAND (member came without a phone).
  /// Same rules and response as the member's self check-in.
  static Future<Map<String, dynamic>>
  markManual({
    required String memberId,
  }) {

    return _markAttendance(
      "/attendance/manual",
      {
        "memberId": memberId,
      },
    );
  }


  /// Returns the response on success; throws {"type", "message"} otherwise.
  static Future<Map<String, dynamic>>
  _markAttendance(
    String path,
    Map<String, dynamic> body,
  ) async {

    try {

      final response =
      await DioClient.dio.post(
        path,

        data: body,
      );

      final data =
      Map<String, dynamic>.from(
        response.data,
      );

      /// SUCCESS
      if ((response.statusCode == 200 ||
          response.statusCode == 201) &&
          data["success"] == true) {

        return data;
      }

      /// MANUAL ERROR
      throw {

        "type":
        data["type"] ?? "unknown",

        "message":
        data["message"] ??
            "Attendance failed",
      };

    } on DioException catch (e) {

      print(
        "STATUS CODE : ${e.response?.statusCode}",
      );

      print(
        "DIO ERROR : ${e.message}",
      );

      print(
        "RESPONSE : ${e.response?.data}",
      );

      final responseData =
          e.response?.data;

      final data =
      responseData is Map
          ? Map<String, dynamic>.from(
              responseData,
            )
          : <String, dynamic>{};

      throw {

        "type":
        data["type"] ??
            "server-error",

        "message":
        data["message"] ??
            (e.error is String
                ? e.error
                : "Something went wrong"),
      };
    }
  }
}

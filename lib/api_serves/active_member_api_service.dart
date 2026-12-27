import 'package:dio/dio.dart';
import 'package:zymmanagement/network/app_error.dart';
import '../network/dio_client.dart';
import '../owner/models/active_member_response.dart';
import '../owner/models/inactive_member_response.dart';

class ActiveMemberApiService {

  static Future<ActiveMembersResponseModel>
  getAllActiveMembers({
    required int page,
    int limit = 10,
  }) async {

    try {

      final Response response =
      await DioClient.dio.get(
        "/members/active-members",
        queryParameters: {
          "page": page,
          "limit": limit,
        },
      );


      /// SAFELY HANDLE RESPONSE
      if (response.data is! Map<String, dynamic>) {

        throw Exception(
          "Invalid response format",
        );
      }

      final Map<String, dynamic> data =
          response.data;

      if (response.statusCode == 200 &&
          data["success"] == true) {

        return
          ActiveMembersResponseModel.fromJson(data);

      } else {

        throw Exception(
          data["message"]?.toString() ??
              "Failed to fetch members",
        );
      }

    } catch (e) {


      throw AppError.from(e);
    }
  }


  static Future<INActiveMembersResponseModel>
  getAllINActiveMembers({
    required int page,
    int limit = 10,
  }) async {

    try {

      final Response response =
      await DioClient.dio.get(
        "/members/inactive-members",
        queryParameters: {
          "page": page,
          "limit": limit,
        },
      );


      /// SAFELY HANDLE RESPONSE
      if (response.data is! Map<String, dynamic>) {

        throw Exception(
          "Invalid response format",
        );
      }

      final Map<String, dynamic> data =
          response.data;

      if (response.statusCode == 200 &&
          data["success"] == true) {

        return
          INActiveMembersResponseModel.fromJson(data);

      } else {

        throw Exception(
          data["message"]?.toString() ??
              "Failed to fetch members",
        );
      }

    } catch (e) {


      throw AppError.from(e);
    }
  }


}
import 'package:dio/dio.dart';
import '../owner/models/member_login.dart';
import 'package:zymmanagement/network/app_error.dart';

import '../network/dio_client.dart';
import '../owner/models/member_response.dart';

/// The number belongs to someone who uses GymFlow already; nothing was saved. The owner
/// confirms before the person is added.
class KnownLogin implements Exception {
  const KnownLogin();
}

class MemberApiServices {

  static Future<MembersResponseModel>
  getAllMembers({
    required int page,
    int limit = 10,
    bool needsLogin = false, // only imported members without a login
  }) async {

    try {

      final Response response =
      await DioClient.dio.get(

        "/members/all",

        queryParameters: {
          "page": page,
          "limit": limit,
          if (needsLogin) "needsLogin": "true",
        },
      );


      /// SAFE RESPONSE
      if (response.data
      is! Map<String, dynamic>) {

        throw "Invalid response format";
      }

      final Map<String, dynamic> data =
      Map<String, dynamic>.from(
        response.data,
      );

      /// SUCCESS
      if (data["success"] == true) {

        return MembersResponseModel
            .fromJson(data);
      }

      /// BACKEND ERROR
      throw data["message"] ??
          "Failed to fetch members";

    } on DioException catch (e) {


      throw e.error ??
          e.response?.data["message"] ??
          "Something went wrong";

    } catch (e) {


      throw AppError.from(e);
    }
  }



  /// A new temporary password for a member who forgot theirs.
  static Future<MemberLogin> newPassword(String memberId) async {
    final response = await DioClient.dio.put("/members/new-password/$memberId");
    final login = MemberLogin.from(response.data);
    if (login == null) {
      throw "${response.data["message"] ?? "Something went wrong"}";
    }
    return login;
  }

  static Future<(String, MemberLogin?)> addMember({
    required FormData formData,
  }) async {
    try {
      final response = await DioClient.dio.post(
        "/members/add",
        data: formData,
      );

      final data = response.data;

      if ((response.statusCode == 200 ||
          response.statusCode == 201) &&
          data["success"] == true) {
        return (
          "${data["message"] ?? "Member added successfully"}",
          MemberLogin.from(data),
        );
      } else if (data["knownLogin"] == true) {
        throw const KnownLogin();
      } else {
        throw Exception(
          data["message"] ??
              "Failed to add member",
        );
      }
    } on DioException catch (e) {
      throw Exception(
        e.response?.data["message"] ??
            e.message ??
            "Something went wrong",
      );
    }
  }


  static Future<String> updateMember({
    required String memberId,
    required FormData formData,
  }) async {

    try {

      final Response response =
      await DioClient.dio.put(
        "/members/update/$memberId",
        data: formData,
      );

      final data = response.data;

      if ((response.statusCode == 200 ||
          response.statusCode == 201) &&
          data["success"] == true) {

        return data["message"] ??
            "Member updated successfully";
      }

      throw Exception(
        data["message"] ??
            "Failed to update member",
      );

    } on DioException catch (e) {

      throw Exception(

        e.response?.data?["message"] ??

            e.message ??

            "Something went wrong",
      );
    }
  }



}
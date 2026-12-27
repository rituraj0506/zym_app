
import 'package:dio/dio.dart';
import 'package:zymmanagement/network/app_error.dart';

import '../network/dio_client.dart';
import '../owner/models/search_member_response.dart';

class SearchMemberApiService {

  static Future<SearchMemberResponse>
  searchMembers(
      String keyword,
      ) async {
    try {

      final Response response =
      await DioClient.dio.get(
        "/members/search",
        queryParameters: {
          "keyword": keyword,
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
          SearchMemberResponse.fromJson(data);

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
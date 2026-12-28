import 'package:dio/dio.dart';

import '../../network/app_error.dart';
import '../../network/dio_client.dart';
import '../../network/retry.dart';
import '../model/my_gym.dart';

/// The gyms of a member who trains at more than one.
class MyGymsApiService {
  static Future<List<MyGym>> list() async {
    final body = (await DioClient.dio.get('/members/my-gyms')).data;
    if (body['success'] != true) throw AppError.from(body['message']);
    return [for (final g in body['data'] as List? ?? const []) MyGym.fromJson(g as Map)];
  }

  static Future<void> choose(String memberId) async {
    final response = await DioClient.dio.put(
      '/members/my-gyms/$memberId',
      options: Options(extra: {...RetryInterceptor.safeToRepeat}),
    );
    if (response.data['success'] != true) throw AppError.from(response.data['message']);
  }
}

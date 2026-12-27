import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'api_end_point.dart';
import 'app_error.dart';
import 'retry.dart';
import 'session.dart';

class DioClient {
  /// Wakes a sleeping server while the splash or login page is up.
  static void wakeServer() {
    dio.get(Apiendpoint.imageBaseUrl).ignore();
  }

  static final Dio dio = Dio(
    BaseOptions(
      baseUrl: Apiendpoint.baseUrl,

      // The free server sleeps when idle and needs 30-60 s to answer again.
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 60),

      /// IMPORTANT: 4xx answers come back as a normal response with the server's
      /// message; only 5xx and connection problems are errors.
      validateStatus: (status) => status != null && status < 500,
    ),
  )
    ..interceptors.add(SessionInterceptor())
    ..interceptors.add(RetryInterceptor(() => dio))
    ..interceptors.add(
      InterceptorsWrapper(
        // Our API always answers with a JSON object. Anything else is a page from the
        // host or a Wi-Fi login page, so no screen has to handle it.
        onResponse: (response, handler) {
          if (response.requestOptions.responseType == ResponseType.json && response.data is! Map) {
            response.data = <String, dynamic>{"success": false, "message": AppError.general};
          }
          handler.next(response);
        },
        // Every error leaves here with a text for the user, and without the server's
        // body, so `e.message` is always safe to show.
        onError: (error, handler) {
          if (kDebugMode) {
            debugPrint("API ${error.requestOptions.path}: ${error.type.name} ${error.response?.statusCode ?? ''}");
          }
          final text = errorText(error);
          handler.reject(
            DioException(
              requestOptions: error.requestOptions,
              type: error.type,
              error: text,
              message: text,
            ),
          );
        },
      ),
    );
}

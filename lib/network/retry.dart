import 'package:dio/dio.dart';

import 'connection_status.dart';

/// Repeats a request that failed because the server was waking up or the network
/// dropped for a moment. Only requests that change nothing (GET, or marked with
/// [safeToRepeat]) are repeated: a second "renew" or "send" would really happen twice.
class RetryInterceptor extends Interceptor {
  static const safeToRepeat = {"safeToRepeat": true};
  static const _attempt = "attempt";
  static const _id = "requestId";

  /// Waits between tries while the host answers "starting" (502 / 503 / 504).
  static var startingWaits = const [Duration(seconds: 3), Duration(seconds: 6), Duration(seconds: 10)];

  /// One quick second try when the network is gone, so the message isn't late.
  static var offlineWaits = const [Duration(seconds: 1)];

  final Dio Function() dio;
  RetryInterceptor(this.dio);

  static bool isSafe(RequestOptions o) => o.method == "GET" || o.extra["safeToRepeat"] == true;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    ConnectionStatus.started(options.extra[_id] ??= Object());
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    ConnectionStatus.finished(response.requestOptions.extra[_id]);
    handler.next(response);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final options = err.requestOptions;
    final attempt = options.extra[_attempt] as int? ?? 0;
    final waits = switch (err.response?.statusCode) {
      502 || 503 || 504 => startingWaits,
      _ => err.type == DioExceptionType.connectionError ? offlineWaits : const <Duration>[],
    };

    if (isSafe(options) && attempt < waits.length) {
      await Future.delayed(waits[attempt]);
      options.extra[_attempt] = attempt + 1;
      // A form with a file can be sent only once
      if (options.data case final FormData form) options.data = form.clone();
      try {
        return handler.resolve(await dio().fetch(options));
      } on DioException catch (e) {
        return handler.reject(e); // the repeat already went through every step
      }
    }

    // A 500 is an answer; the bar is only for a server that can't be reached.
    final unreachable = waits.isNotEmpty || err.type != DioExceptionType.badResponse;
    ConnectionStatus.finished(options.extra[_id] ?? options, failed: unreachable && isSafe(options));
    handler.next(err);
  }
}

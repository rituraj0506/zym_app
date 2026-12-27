import 'package:dio/dio.dart';

import 'account_pause.dart';
import 'secure_storge.dart';

/// The login session. The server renews the token while the app is used (in the
/// `x-new-token` header) and answers 401 once the login has ended.
class Session {
  static const endedMessage = "Please log in again";

  /// Signs out on this phone and shows the login page. Set in main.dart.
  static Future<void> Function()? onEnded;

  static bool _ended = false;

  /// Saves a renewed token, but only over the token the request was sent with: a
  /// late answer must not sign the user back in after a logout.
  static Future<void> renew({required String? usedToken, required String newToken}) async {
    if (usedToken == null || await SecureStorageService.getToken() != usedToken) return;
    await SecureStorageService.saveToken(newToken);
  }

  /// Ends the session once, however many requests fail together. A 401 for a token
  /// that is no longer the saved one (renewed or logged out since) is ignored.
  static Future<void> end({required String? usedToken}) async {
    if (_ended) return;
    if (await SecureStorageService.getToken() != usedToken) return;
    if (_ended) return; // another request ended it meanwhile
    _ended = true;
    await onEnded?.call();
  }

  /// A request goes out with a token: someone is logged in.
  static void active() => _ended = false;
}

/// Adds the token to every request, saves a renewed one, and handles 401.
class SessionInterceptor extends Interceptor {
  static const _usedToken = "usedToken";
  static const _logouts = "logouts";

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    // Sent with a login that isn't saved on the phone (first password).
    if (options.headers["Authorization"] != null && options.extra[_usedToken] == null) {
      return handler.next(options);
    }
    final token = await SecureStorageService.getToken();
    if (token != null) {
      Session.active();
      options.headers["Authorization"] = "Bearer $token";
      options.extra[_usedToken] = token;
      options.extra[_logouts] = SecureStorageService.logouts;
    }
    handler.next(options);
  }

  // DioClient lets every status under 500 through as a response, so 401 arrives here.
  @override
  Future<void> onResponse(Response response, ResponseInterceptorHandler handler) async {
    final usedToken = response.requestOptions.extra[_usedToken] as String?;
    final status = response.statusCode ?? 0;
    if (usedToken != null &&
        status < 300 &&
        response.requestOptions.extra[_logouts] != SecureStorageService.logouts) {
      // Data of a user who has logged out meanwhile: no screen may show or save it.
      return handler.reject(
        DioException(
          requestOptions: response.requestOptions,
          type: DioExceptionType.cancel,
          error: Session.endedMessage,
          message: Session.endedMessage,
        ),
      );
    }
    try {
      final newToken = response.headers.value("x-new-token");
      if (response.statusCode == 401) {
        // What a screen shows until the login page is up.
        final data = response.data;
        if (data is Map) data["message"] = Session.endedMessage;
        await Session.end(usedToken: usedToken);
      } else if (response.statusCode == 403) {
        // Not for an answer that comes back after a logout.
        if (usedToken != null && await SecureStorageService.getToken() == usedToken) {
          AccountPause.read(response.data);
        }
      } else if (newToken != null && newToken.isNotEmpty) {
        await Session.renew(usedToken: usedToken, newToken: newToken);
      }
    } catch (_) {
      // Phone storage failed: the answer itself is still good.
    }
    handler.next(response);
  }
}

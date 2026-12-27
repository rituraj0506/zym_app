import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';

import 'retry.dart';

/// An error with a text that can be shown to the user.
class AppError implements Exception {
  static const noInternet = "No internet connection. Please check it and try again.";
  static const slowServer = "The server is taking too long to answer. Please try again in a minute.";
  static const serverStarting = "The server is starting. Please try again in a minute.";
  static const notSure = "The server didn't answer in time. Please check if it was saved before you try again.";
  static const general = "Something went wrong. Please try again.";

  final String message;
  const AppError(this.message);

  /// Anything that was thrown → a text for the user. Server messages and our own
  /// `Exception("…")` texts are kept; technical errors become [general].
  factory AppError.from(Object? error) {
    if (error is AppError) return error;
    if (error is DioException) return AppError(_dioText(error));
    if (error is SocketException) return const AppError(noInternet);
    if (error is TimeoutException) return const AppError(slowServer);

    var text = "";
    if (error is String) text = error;
    if (error is Exception && error.toString().startsWith("Exception:")) text = error.toString();
    text = text.replaceFirst(RegExp(r'^(\s*Exception:)+'), "").trim();
    return AppError(text.isEmpty || text == "null" ? general : text);
  }

  static String _dioText(DioException e) {
    final ready = e.error; // DioClient already put the text here
    if (ready is String) return ready;
    switch (e.type) {
      case DioExceptionType.connectionError:
        return noInternet;
      case DioExceptionType.connectionTimeout:
        return slowServer;
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        // The server may still finish an add, a renewal or a send.
        return RetryInterceptor.isSafe(e.requestOptions) ? slowServer : notSure;
      default:
        if (e.error is SocketException) return noInternet;
        // The host answers these while our server wakes up or restarts.
        final status = e.response?.statusCode;
        return status == 502 || status == 503 || status == 504 ? serverStarting : general;
    }
  }

  @override
  String toString() => message;
}

/// The text to show for anything a `catch` got.
String errorText(Object? error) => AppError.from(error).message;

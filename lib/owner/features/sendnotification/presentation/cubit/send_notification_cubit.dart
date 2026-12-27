import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zymmanagement/network/app_error.dart';
import '../../../../../api_serves/send_notification_api_service.dart';
import 'send_notification_state.dart';

class SendNotificationCubit
    extends Cubit<SendNotificationState> {
  SendNotificationCubit()
      : super(SendNotificationInitial());

  /// The last send that got no "sent" answer. The server may still have sent it, so
  /// the same text within 10 minutes goes out with the same id and arrives once.
  ({String content, String id, DateTime at})? _failed;

  String _requestIdFor(String content) {
    final last = _failed;
    if (last != null &&
        last.content == content &&
        DateTime.now().difference(last.at) < const Duration(minutes: 10)) {
      return last.id;
    }
    final now = DateTime.now();
    final id = "${now.microsecondsSinceEpoch}-${Random().nextInt(1 << 32)}";
    _failed = (content: content, id: id, at: now);
    return id;
  }

  Future<void> sendNotification({
    required String title,
    required String message,
    required String targetType,
    List<String>? customMembers,
  }) async {
    if (state is SendNotificationLoading) return; // double tap

    emit(SendNotificationLoading());

    final requestId = _requestIdFor("$title\n$message\n$targetType\n$customMembers");

    try {
      final response =
      await SendNotificationApiService
          .sendNotification(
        title: title,
        message: message,
        targetType: targetType,
        requestId: requestId,
        customMembers: customMembers,
      );

      _failed = null;

      emit(
        SendNotificationSuccess(response),
      );
    } catch (e) {
      emit(
        SendNotificationError(
          errorText(e),
        ),
      );
    }
  }

  /// On logout: the next user of this phone must not see this gym's data.
  void reset() {
    _failed = null;
    emit(SendNotificationInitial());
  }
}

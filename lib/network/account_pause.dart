import 'package:flutter/foundation.dart';

/// The login is fine, but the gym can't use the app now: its subscription ended or
/// the owner is blocked. The user stays logged in, so a renewal brings everything back.
class AccountPause {
  final String message;

  /// True for the owner whose subscription ended: they can ask for a renewal.
  final bool canRenew;
  final String? supportNumber;

  const AccountPause({required this.message, this.canRenew = false, this.supportNumber});

  /// Set by an answer from the server; null = the app can be used.
  static final current = ValueNotifier<AccountPause?>(null);

  /// Reads a 403 answer; other refusals (no `accountPaused`) are left to the screens.
  static void read(Object? data) {
    if (data is! Map || data["accountPaused"] != true) return;
    current.value = AccountPause(
      message: data["message"]?.toString() ?? "Your account can't be used right now.",
      canRenew: data["isSubscriptionExpired"] == true,
      supportNumber: data["supportNumber"]?.toString(),
    );
  }
}

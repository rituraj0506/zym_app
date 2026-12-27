import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'clear_screens.dart';
import 'network/account_pause.dart';
import 'network/secure_storge.dart';
import 'network/session.dart';
import 'user/api_service/fcm_service.dart';

final appNavigatorKey = GlobalKey<NavigatorState>();

/// The login has ended (expired, or the password was changed on another phone):
/// clears the same things as the owner's and the member's logout, then opens the
/// login page with a short message (none when the user chose to log out).
Future<void> showLoginAfterSessionEnd({String? message = Session.endedMessage}) async {
  await SecureStorageService.clearAll();
  AccountPause.current.value = null;
  final prefs = await SharedPreferences.getInstance();
  await prefs.clear();

  FCMService.stopAndForgetDevice().ignore();

  final context = appNavigatorKey.currentContext;
  if (context == null || !context.mounted) return; // the splash reads the empty storage

  clearScreens(context);

  final messenger = ScaffoldMessenger.of(context);
  appNavigatorKey.currentState!.pushNamedAndRemoveUntil('/login', (_) => false);
  messenger.clearSnackBars();
  if (message != null) messenger.showSnackBar(SnackBar(content: Text(message)));
}

import 'package:shared_preferences/shared_preferences.dart';

import '../network/secure_storge.dart';
import 'api_service/fcm_api_service.dart';
import 'api_service/fcm_service.dart';

/// Signs the member out on this phone. Order matters:
/// 1. stop push messages to this phone (needs the login token, so it goes first),
/// 2. remove the saved login (token + role) — without this the app signed the
///    member straight back in on the next launch (C-B1). From here on, answers that
///    are still on the way are refused, so they can't be saved again,
/// 3. remove cached screens.
class MemberLogout {
  static Future<void> run({Future<void> Function()? clearServerPushToken}) async {
    try {
      await (clearServerPushToken ?? FcmApiServices.clearFcmToken)();
    } catch (_) {
      // Offline or server down: still sign out on this phone.
    }
    await FCMService.stop();
    await SecureStorageService.clearAll();
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }
}

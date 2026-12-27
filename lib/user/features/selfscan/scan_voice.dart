import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Says "Sarthak, check-in successful" after a scan. The member can switch it off in
/// Profile. The voice is an extra: whatever goes wrong with it, the scan is not affected.
class ScanVoice {
  static const _key = "scan_voice_on";
  static final _tts = FlutterTts();

  static Future<bool> isOn() async =>
      (await SharedPreferences.getInstance()).getBool(_key) ?? true;

  static Future<void> setOn(bool on) async =>
      (await SharedPreferences.getInstance()).setBool(_key, on);

  /// First name only: long names are slow to hear at a busy desk.
  static String text({required String? name, required bool checkOut}) {
    final result = checkOut ? "check-out successful" : "check-in successful";
    final first = (name ?? "").trim().split(RegExp(r"\s+")).first;
    return first.isEmpty ? result : "$first, $result";
  }

  static Future<void> say({required String? name, required bool checkOut}) async {
    try {
      if (!await isOn()) return;
      await _tts.setLanguage("en-IN"); // not on the phone → it keeps its own voice
      // focus: music gets quieter while the voice speaks (Android).
      await _tts.speak(text(name: name, checkOut: checkOut), focus: true);
    } catch (e) {
      if (kDebugMode) debugPrint("Scan voice: $e"); // e.g. no voice on this phone
    }
  }
}

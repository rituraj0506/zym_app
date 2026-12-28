import 'package:flutter/material.dart';

/// The app's colours ("Calm violet"). Text colours reach 4.5:1 on white, on
/// [background] and on their own pale ground; test/design_system_test.dart checks it.
class AppColors {
  // Brand
  static const Color primary = Color(0xFF6A3DE8);
  static const Color primaryDark = Color(0xFF4E27BE);
  static const Color primaryLight = Color(0xFFEFEAFD);

  // Grounds
  static const Color background = Color(0xFFFBFAFE);
  static const Color scaffold = Colors.white;
  static const Color card = Colors.white;
  static const Color inputFill = background;

  // Text
  static const Color textPrimary = Color(0xFF17132B);
  static const Color textSecondary = Color(0xFF625C78);
  static const Color hint = Color(0xFF706A85);

  // Status: the colour for text and icons, and its pale ground
  static const Color success = Color(0xFF146C3E);
  static const Color successBg = Color(0xFFE6F5EC);
  static const Color warning = Color(0xFFA85800);
  static const Color warningBg = Color(0xFFFFF3E2);
  static const Color error = Color(0xFFC02B2B);
  static const Color errorBg = Color(0xFFFDECEC);

  /// Warnings on a dark ground (the scanner's camera view).
  static const Color warningOnDark = Color(0xFFFFB020);

  /// WhatsApp's own green, for its icon only (too pale for text).
  static const Color whatsapp = Color(0xFF25D366);

  // Lines
  static const Color border = Color(0xFFE9E6F2);
  static const Color divider = Color(0xFFF1EFF7);

  static const Color black = Colors.black;
  static const Color shadow = Color(0x14000000);
  static const Color premiumShadow = Color(0x1A6A3DE8);
  static const Color redBg = errorBg;

  // The design has no gradients. Both ends are the same until the last screens
  // that draw one are moved (steps 4.3 and 4.4).
  static const Color gradientStart = primary;
  static const Color gradientEnd = primary;
}

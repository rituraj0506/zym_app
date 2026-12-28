import 'package:flutter/material.dart';

import 'app_colors.dart';

/// The app's seven text sizes. Change the colour with `.copyWith(color: ...)`,
/// not the size.
class AppText {
  static const String family = 'Manrope';

  /// 44: the one big number of a screen.
  static const TextStyle hero = TextStyle(
      fontSize: 44, height: 1.1, fontWeight: FontWeight.w800, color: AppColors.textPrimary);

  /// 28: an important number.
  static const TextStyle number = TextStyle(
      fontSize: 28, height: 1.2, fontWeight: FontWeight.w800, color: AppColors.textPrimary);

  /// 22: the title of a page, a number on a tile.
  static const TextStyle title = TextStyle(
      fontSize: 22, height: 1.25, fontWeight: FontWeight.w800, color: AppColors.textPrimary);

  /// 17: a section, a dialog, an app bar.
  static const TextStyle section = TextStyle(
      fontSize: 17, height: 1.3, fontWeight: FontWeight.w700, color: AppColors.textPrimary);

  /// 15: normal text.
  static const TextStyle body = TextStyle(
      fontSize: 15, height: 1.4, fontWeight: FontWeight.w500, color: AppColors.textPrimary);

  /// 15, bold: buttons and names.
  static const TextStyle bodyBold = TextStyle(
      fontSize: 15, height: 1.4, fontWeight: FontWeight.w700, color: AppColors.textPrimary);

  /// 13: details under a name or number.
  static const TextStyle detail = TextStyle(
      fontSize: 13, height: 1.4, fontWeight: FontWeight.w500, color: AppColors.textSecondary);

  /// 12: the smallest text: labels and the bottom bar.
  static const TextStyle small = TextStyle(
      fontSize: 12, height: 1.35, fontWeight: FontWeight.w600, color: AppColors.textSecondary);
}

/// Corners: [field] for fields and buttons, [card], and [main] for the main card.
class AppRadius {
  static const double field = 12;
  static const double card = 18;
  static const double main = 22;
}

/// Gaps between things.
class AppGap {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double page = 20;
  static const double xl = 24;
}

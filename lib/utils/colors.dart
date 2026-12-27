import 'package:flutter/material.dart';
import 'package:simo_learn/utils/theme_color.dart';

export 'package:simo_learn/utils/theme_color.dart';

/// The app's colors. The neutrals have a second, «نیمه‌شب» value that shows in
/// dark mode, so they are named by the job they do:
///
/// * page and cards: [gray1], [white], [whiteSec]; lines and tracks: [gray2]
/// * text and icons on those: [black1], [gray], [secondaryInk]
/// * a dark pill or selected chip: [inverse], with [onDark] text on it
///
/// So never use [black1] as a background or [white] as a text color: they
/// swap in dark mode. The brand and status colors stay the same.
class AppColors {
  /// Text and icons on [inverse], [primary] and other strong fills.
  static const Color onDark = Color(0xFFFCFCFC);

  /// Text and icons on gold and other fills that stay light in dark mode.
  static const Color onLight = Color(0xFF23232B);

  /// A dark fill: selected chips, dark buttons, badges.
  static const Color inverse = ThemeColor(0xFF23232B, 0xFF3B4571);

  /// Behind dialogs and in shadows; dark in both themes.
  static const Color scrim = ThemeColor(0xFF23232B, 0xFF05070F);

  /// [secondary] as text or an icon.
  static const Color secondaryInk = ThemeColor(0xFF4361EE, 0xFF8FA4FF);

  static const Color primary = ThemeColor(0xFFF14922, 0xFFFF5A33);
  static const Color success = Color(0xFF1AC56A);
  static const Color white = ThemeColor(0xFFFCFCFC, 0xFF181D33);
  static const Color whiteSec = ThemeColor(0xFFFFFFFF, 0xFF1C2239);

  static const Color black = Color(0xFF000000);

  static const Color textPrimary = ThemeColor(0xFF212121, 0xFFEEF0FA);
  static const Color black1 = ThemeColor(0xFF23232B, 0xFFEEF0FA);
  static const Color errorColor = ThemeColor(0xFFF12222, 0xFFFF5257);
  static const Color toastSuccess = Color(0xFF1AC56A);
  static const Color toastError = Color(0xFFFF2025);
  static const Color toastInfo = Color(0xFF4361EE);
  static const Color toastWarning = Color(0xFFF4B72F);
  static const Color toastSuccessBackground = toastSuccess;
  static const Color toastSuccessText = onDark;
  static const Color toastWarningBackground = toastWarning;
  static const Color toastWarningText = onLight;
  static const Color toastErrorBackground = toastError;
  static const Color toastErrorText = onDark;

  static const Color lightGray = Color.fromARGB(35, 35, 43, 0);

  static const Color gray = ThemeColor(0xFF8b8b91, 0xFF949BBB);
  static const Color gray1 = ThemeColor(0xFFF5F5F9, 0xFF0E1222);
  static const Color gray2 = ThemeColor(0xFFEBECF0, 0xFF2A3152);

  static const Color simoCoin = Color(0xFFF0B430);
  static const Color secondary = Color(0xFF4361EE);
  static const Color done = Color(0xFF1AC56A);

  static const Color dark1Color = ThemeColor(0xFFFEFEFE, 0xFF181D33);
  static const Color dark2Color = ThemeColor(0xFFF9F9F9, 0xFF141930);
  static const Color dark3Color = ThemeColor(0xFFEDEDED, 0xFF232A45);
  static const Color dark4Color = ThemeColor(0xFFDEDEDE, 0xFF333B5E);
  static const Color dark5Color = ThemeColor(0xFFBDBDBD, 0xFF4A5378);
  static const Color dark6Color = ThemeColor(0xFF9C9C9C, 0xFF7F87A8);
  static const Color dark7Color = ThemeColor(0xFF7A7A7A, 0xFF9AA2C2);
  static const Color dark8Color = ThemeColor(0xFF595959, 0xFFB4BAD4);
  static const Color dark9Color = ThemeColor(0xFF383838, 0xFFD5D9EA);
  static const Color dark10Color = ThemeColor(0xFF171717, 0xFFEEF0FA);
}

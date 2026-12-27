import 'package:flutter/painting.dart';

/// A color with a light and a dark value. It reads as whichever theme is on
/// at that moment, so it can stay `const` everywhere a [Color] can.
///
/// `withOpacity`, `Color.lerp` and the like return a plain color of the
/// current theme; that is fine inside `build`, but do not store the result in
/// a `static final`.
class ThemeColor extends Color {
  const ThemeColor(this.light, this.dark) : super(light);

  /// ARGB values, as for [Color.new].
  final int light;
  final int dark;

  /// Set only by `AppTheme`.
  static bool isDark = false;

  int get _argb => isDark ? dark : light;

  @override
  double get a => (_argb >> 24 & 0xFF) / 255;

  @override
  double get r => (_argb >> 16 & 0xFF) / 255;

  @override
  double get g => (_argb >> 8 & 0xFF) / 255;

  @override
  double get b => (_argb & 0xFF) / 255;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is ThemeColor) return other.light == light && other.dark == dark;
    return other is Color && other.toARGB32() == _argb;
  }

  @override
  int get hashCode => Object.hash(light, dark);
}

import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:simo_learn/utils/colors.dart';

/// The app is laid out for phones. On a wide window (the web app on a laptop
/// or desktop, a tablet) it keeps a phone-wide column in the middle instead of
/// stretching every card and bar across the screen.
///
/// The column gets its own [MediaQuery] size, so sheets, dialogs, toasts and
/// every width check inside lay out exactly as they do on a phone. The sides
/// stay plain gray on purpose: nothing there to pull the eye from the app.
class DesktopFrame extends StatelessWidget {
  const DesktopFrame({super.key, required this.child});

  final Widget child;

  /// Column width: a large phone.
  static const double columnWidth = 440;

  /// Windows narrower than this keep the full width.
  static const double minFramedWidth = 600;

  static const Color _desk = Color(0xFFE3E4EA);

  /// Framed on the web at any wide window; on Android and iOS only on a
  /// tablet, so a phone turned sideways keeps the whole screen.
  static bool framesFor(MediaQueryData media) {
    if (media.size.width < minFramedWidth) return false;
    return kIsWeb || media.size.shortestSide >= minFramedWidth;
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (!framesFor(media)) return child;

    return ColoredBox(
      color: _desk,
      child: Center(
        child: Container(
          key: const ValueKey('desktop-frame'),
          width: columnWidth,
          height: media.size.height,
          decoration: const BoxDecoration(
            color: AppColors.gray1,
            boxShadow: [
              BoxShadow(
                  color: Color(0x2623232B), blurRadius: 56, spreadRadius: 2),
              BoxShadow(color: Color(0x0F23232B), blurRadius: 6),
            ],
          ),
          clipBehavior: Clip.hardEdge,
          child: MediaQuery(
            data: media.copyWith(size: Size(columnWidth, media.size.height)),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Lets a mouse drag page views, carousels and horizontal lists as a finger
/// does; Flutter only scrolls them by touch on its own.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
      };
}

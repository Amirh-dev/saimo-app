import 'package:flutter/material.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:simo_learn/features/calls/call_store.dart';
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/utils/colors.dart';

import 'call_clock_text.dart';

/// The counselor's name, with their microphone next to it during the call.
class CallPeerName extends StatelessWidget {
  const CallPeerName({super.key, required this.store, required this.fontSize});

  final CallStore store;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      textDirection: TextDirection.rtl,
      children: [
        Flexible(
          child: ReText(
            store.shownCall?.counselorName ?? '',
            fontSize: fontSize,
            fontWeight: FontWeight.w900,
            color: AppColors.black1,
            maxLines: 1,
          ),
        ),
        CallPeerMicrophone(store: store, size: fontSize * 1.1),
      ],
    );
  }
}

/// The counselor's picture, faded while the two sides are not connected.
class CallPeerFade extends StatelessWidget {
  const CallPeerFade({super.key, required this.store, required this.child});

  final CallStore store;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: store.waiting ? 0.4 : 1,
      duration: const Duration(milliseconds: 240),
      child: child,
    );
  }
}

/// The counselor's microphone, open or muted, or a red icon in its place while
/// the connection is cut.
class CallPeerMicrophone extends StatelessWidget {
  const CallPeerMicrophone({super.key, required this.store, required this.size});

  final CallStore store;
  final double size;

  @override
  Widget build(BuildContext context) {
    final room = store.room;
    if (room == null) return const SizedBox.shrink();
    final (icon, key, color) = store.waiting
        ? (Icons.wifi_off_rounded, 'peer-cut', AppColors.errorColor)
        : room.peerMuted
            ? (IconsaxPlusBold.microphone_slash, 'peer-muted', AppColors.errorColor)
            : (IconsaxPlusBold.microphone_2, 'peer-unmuted', AppColors.gray);
    return Padding(
      padding: EdgeInsets.only(right: size * 0.32),
      child: Icon(icon, key: ValueKey(key), size: size, color: color),
    );
  }
}

/// The line under the name: the clock, «در حال اتصال» while one side is not
/// connected, or an error the student has to act on. A signal icon warns that
/// this phone's connection is weak.
class CallStateLine extends StatelessWidget {
  const CallStateLine({super.key, required this.store, required this.fontSize, this.color = AppColors.gray});

  final CallStore store;
  final double fontSize;
  final Color color;

  /// Whether there is anything to show; a ringing call has only its buttons.
  static bool hasContent(CallStore store) =>
      store.message.isNotEmpty || store.waiting || store.stage == CallStage.talking;

  @override
  Widget build(BuildContext context) {
    final answeredAt = store.call?.answeredAt;
    final talking = store.room != null && !store.waiting;
    return Semantics(
      liveRegion: true,
      label: callStatusText(store),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        textDirection: TextDirection.rtl,
        children: [
          if (store.message.isNotEmpty)
            Flexible(
              child: ReText(store.message, fontSize: fontSize, color: AppColors.errorColor, maxLines: 2),
            )
          else if (store.waiting) ...[
            ReText('در حال اتصال', fontSize: fontSize, color: AppColors.gray, maxLines: 1),
            const SizedBox(width: 6),
            ReDotsLoader(color: AppColors.gray, dotRadius: fontSize * 0.14),
          ] else if (talking && answeredAt != null)
            CallClockText(since: answeredAt, color: color, fontSize: fontSize),
          if (talking && store.room!.weak) ...[
            const SizedBox(width: 6),
            Icon(IconsaxPlusBold.wifi, size: fontSize * 1.2, color: AppColors.toastWarning),
          ],
        ],
      ),
    );
  }
}

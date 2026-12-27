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

/// The counselor's microphone, open or muted; nothing while they are not in
/// the call.
class CallPeerMicrophone extends StatelessWidget {
  const CallPeerMicrophone({super.key, required this.store, required this.size});

  final CallStore store;
  final double size;

  @override
  Widget build(BuildContext context) {
    final room = store.room;
    if (store.stage != CallStage.talking || room == null || !room.peerHere) return const SizedBox.shrink();
    final muted = room.peerMuted;
    return Padding(
      padding: EdgeInsets.only(right: size * 0.32),
      child: Icon(
        muted ? IconsaxPlusBold.microphone_slash : IconsaxPlusBold.microphone_2,
        key: ValueKey(muted ? 'peer-muted' : 'peer-unmuted'),
        size: size,
        color: muted ? AppColors.errorColor : AppColors.gray,
      ),
    );
  }
}

/// The line under the name: the clock, dots while something is connecting, and
/// a signal icon when the connection is bad. Only errors are words, because
/// the student has to act on them.
class CallStateLine extends StatelessWidget {
  const CallStateLine({super.key, required this.store, required this.fontSize, this.color = AppColors.gray});

  final CallStore store;
  final double fontSize;
  final Color color;

  /// Whether there is anything to show; a ringing call has only its buttons.
  static bool hasContent(CallStore store) =>
      store.message.isNotEmpty || store.stage == CallStage.connecting || store.stage == CallStage.talking;

  @override
  Widget build(BuildContext context) {
    final room = store.room;
    final answeredAt = store.call?.answeredAt;
    final talking = store.stage == CallStage.talking && room != null;
    final offline = talking && room.reconnecting;
    final waiting = store.stage == CallStage.connecting || offline || (talking && !room.peerHere);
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
          else if (waiting)
            SizedBox(
              height: fontSize * 1.5,
              child: ReDotsLoader(color: color, dotRadius: fontSize * 0.18),
            )
          else if (talking && answeredAt != null)
            CallClockText(since: answeredAt, color: color, fontSize: fontSize),
          if (offline || (talking && room.weak)) ...[
            const SizedBox(width: 6),
            Icon(
              IconsaxPlusBold.wifi,
              size: fontSize * 1.2,
              color: offline ? AppColors.errorColor : AppColors.toastWarning,
            ),
          ],
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:simo_learn/features/calls/call_store.dart';
import 'package:simo_learn/presentation/widgets/user_avatar.dart';
import 'package:simo_learn/utils/colors.dart';

import 'call_actions.dart';
import 'call_peer.dart';

/// The call while the student uses the rest of the app, on the same floating
/// surface as the bottom navigation bar. A tap opens the full screen; its
/// buttons mute and hang up.
class CallIsland extends StatelessWidget {
  const CallIsland({super.key, required this.store});

  final CallStore store;

  static const double height = 60;

  /// Around the round avatar and buttons, the same on every side.
  static const double _inset = 9;
  static const double _circle = height - 2 * _inset;
  static final BorderRadius _radius = BorderRadius.circular(height / 2);

  @override
  Widget build(BuildContext context) {
    final call = store.shownCall;
    if (call == null) return const SizedBox.shrink();
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: _radius,
        boxShadow: [
          BoxShadow(
            color: AppColors.scrim.withValues(alpha: 0.1),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: AppColors.scrim.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: _radius,
          side: const BorderSide(color: AppColors.gray2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('call-island'),
          onTap: store.stage == CallStage.over ? null : store.open,
          child: Container(
            height: height,
            padding: const EdgeInsets.all(_inset),
            child: Row(
              textDirection: TextDirection.rtl,
              children: [
                CallPeerFade(
                  store: store,
                  child: UserAvatar(imageUrl: call.counselorAvatar, name: call.counselorName, size: _circle),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      CallPeerName(store: store, fontSize: 14),
                      if (CallStateLine.hasContent(store)) CallStateLine(store: store, fontSize: 12),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                CallActions(store: store, size: _circle),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

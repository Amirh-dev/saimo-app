import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:simo_learn/features/calls/call_store.dart';
import 'package:simo_learn/features/calls/voice_call.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/presentation/widgets/user_avatar.dart';
import 'package:simo_learn/utils/colors.dart';

import 'call_button.dart';
import 'call_peer.dart';
import 'recording_badge.dart';

/// The call over the whole screen: ringing with answer and refuse, then
/// talking with mute, speaker and hang up.
class CallScreen extends StatelessWidget {
  const CallScreen({super.key, required this.store});

  final CallStore store;

  @override
  Widget build(BuildContext context) {
    final call = store.call;
    if (call == null) return const SizedBox.shrink();
    final incoming = store.stage == CallStage.incoming;
    return Material(
      key: const ValueKey('call-screen'),
      color: AppColors.gray1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.3),
            radius: 0.9,
            colors: [AppColors.secondary.withValues(alpha: 0.14), AppColors.gray1.withValues(alpha: 0)],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
            child: Column(
              children: [
                _TopBar(recorded: call.recorded && !incoming, onMinimize: store.minimize),
                const Spacer(flex: 2),
                _Peer(store: store, call: call),
                const Spacer(flex: 3),
                incoming ? _IncomingButtons(store: store) : _TalkingButtons(store: store),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.recorded, required this.onMinimize});

  final bool recorded;
  final VoidCallback onMinimize;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('call-minimize'),
            onPressed: onMinimize,
            icon: const Icon(IconsaxPlusLinear.arrow_down, color: AppColors.black1),
          ),
          const Spacer(),
          if (recorded)
            const RecordingBadge(),
        ],
      ),
    );
  }
}

class _Peer extends StatelessWidget {
  const _Peer({required this.store, required this.call});

  final CallStore store;
  final VoiceCall call;

  @override
  Widget build(BuildContext context) {
    final speaking = !store.waiting && (store.room?.peerSpeaking ?? false);
    return Column(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.success.withValues(alpha: speaking ? 0.55 : 0),
          ),
          child: CallPeerFade(
            store: store,
            child: UserAvatar(imageUrl: call.counselorAvatar, name: call.counselorName, size: 136),
          ),
        ),
        const SizedBox(height: 18),
        CallPeerName(store: store, fontSize: 24),
        const SizedBox(height: 8),
        SizedBox(
          height: 52,
          child: Column(
            children: [
              CallStateLine(store: store, fontSize: 16),
              if (store.stage == CallStage.incoming && call.recorded && store.message.isEmpty)
                const ReText(
                  'ضبط می‌شه تا بعداً هم بتونی گوش بدی',
                  fontSize: 13,
                  color: AppColors.gray,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _IncomingButtons extends StatelessWidget {
  const _IncomingButtons({required this.store});

  final CallStore store;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        CallButton.end(key: const ValueKey('call-refuse'), store: store, size: 72),
        CallButton(
          key: const ValueKey('call-answer'),
          icon: IconsaxPlusBold.call,
          label: 'جواب دادن',
          size: 72,
          color: AppColors.onDark,
          background: AppColors.success,
          onTap: store.answer,
        ),
      ],
    );
  }
}

class _TalkingButtons extends StatelessWidget {
  const _TalkingButtons({required this.store});

  final CallStore store;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // A browser plays through whatever the computer is set to.
        if (!kIsWeb) ...[
          CallButton(
            icon: IconsaxPlusBold.volume_high,
            label: store.speaker ? 'خاموش کردن بلندگو' : 'روشن کردن بلندگو',
            color: store.speaker ? AppColors.onDark : AppColors.black1,
            background: store.speaker ? AppColors.inverse : AppColors.gray2,
            onTap: store.room == null ? null : store.toggleSpeaker,
          ),
          const SizedBox(width: 24),
        ],
        CallButton.end(key: const ValueKey('call-hang-up'), store: store),
        const SizedBox(width: 24),
        CallButton.mute(key: const ValueKey('call-mute'), store: store),
      ],
    );
  }
}

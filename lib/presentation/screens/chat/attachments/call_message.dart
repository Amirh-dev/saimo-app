import 'package:flutter/material.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:simo_learn/features/calls/voice_call.dart';
import 'package:simo_learn/presentation/widgets/_widgets.dart';
import 'package:simo_learn/utils/colors.dart';

import '../chat_models.dart';
import 'chat_format.dart';
import 'voice_player.dart';

/// A message about a voice call. It belongs to both sides, so it stands in the
/// middle of the chat: the recording as a card shaped like the call island, or
/// a small line when nothing was recorded.
class CallMessage extends StatelessWidget {
  const CallMessage({
    super.key,
    required this.message,
    required this.time,
    required this.highlighted,
    required this.onLongPress,
  });

  final ChatMessage message;

  /// When it was sent, as shown.
  final String time;
  final bool highlighted;
  final ValueChanged<Offset> onLongPress;

  @override
  Widget build(BuildContext context) {
    final recording = message.attachment;
    return GestureDetector(
      onLongPressStart: (details) => onLongPress(details.globalPosition),
      onSecondaryTapDown: (details) => onLongPress(details.globalPosition),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        color: AppColors.secondary.withValues(alpha: highlighted ? 0.1 : 0),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
        alignment: Alignment.center,
        child: recording == null
            ? _CallLine(message: message, time: time)
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CallRecordingCard(recording: recording),
                  const SizedBox(height: 5),
                  ReText(time, fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.gray),
                ],
              ),
      ),
    );
  }
}

/// The recording of a call, played by the same player as voice notes. While it
/// plays or is paused, its length makes room for the seek bar.
class CallRecordingCard extends StatelessWidget {
  const CallRecordingCard({super.key, required this.recording});

  final ChatAttachment recording;

  static const double _height = 62;
  static const double _circle = 42;

  /// Around the round icon and button, the same on every side.
  static const double _inset = (_height - _circle) / 2;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: _height,
      constraints: const BoxConstraints(maxWidth: 292),
      padding: const EdgeInsets.all(_inset - 1),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(_height / 2),
        border: Border.all(color: AppColors.gray2),
        boxShadow: [
          BoxShadow(color: AppColors.scrim.withValues(alpha: 0.07), blurRadius: 18, offset: const Offset(0, 6)),
        ],
      ),
      child: ListenableBuilder(
        listenable: ChatVoicePlayer.instance,
        builder: (context, _) => _content(context, ChatVoicePlayer.instance),
      ),
    );
  }

  Widget _content(BuildContext context, ChatVoicePlayer player) {
    final current = player.isCurrent(recording.id);
    final started = current && (player.playing || player.position > Duration.zero);
    final length = (current ? player.duration : null) ?? Duration(milliseconds: recording.durationMs ?? 0);
    return Row(
      textDirection: TextDirection.rtl,
      children: [
        Container(
          width: _circle,
          height: _circle,
          decoration: BoxDecoration(color: AppColors.secondary.withValues(alpha: 0.12), shape: BoxShape.circle),
          child: const Icon(IconsaxPlusBold.call, size: 20, color: AppColors.secondaryInk),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                height: 21,
                child: Row(
                  textDirection: TextDirection.rtl,
                  children: [
                    const Expanded(
                      child: ReText(
                        'تماس ضبط شده',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: AppColors.black1,
                        textAlign: TextAlign.right,
                        maxLines: 1,
                      ),
                    ),
                    if (started) VoiceSpeedButton(player: player),
                  ],
                ),
              ),
              SizedBox(
                height: 20,
                child: Row(
                  textDirection: TextDirection.rtl,
                  children: [
                    if (started) ...[
                      Expanded(child: _SeekBar(position: player.position, length: length, onSeek: player.seekFraction)),
                      const SizedBox(width: 9),
                    ],
                    ReText(
                      recording.expired
                          ? 'دیگه در دسترس نیست'
                          : voiceTimeLabel(started ? player.position : length),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.gray,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 11),
        if (recording.url != null)
          VoicePlayButton(
            accent: AppColors.black1,
            ink: AppColors.whiteSec,
            playing: current && player.playing,
            loading: current && player.loading,
            onTap: () => playVoice(context, recording),
          ),
      ],
    );
  }
}

/// How far the recording is; from right to left, like everything else here.
class _SeekBar extends StatelessWidget {
  const _SeekBar({required this.position, required this.length, required this.onSeek});

  final Duration position;
  final Duration length;

  /// Gets the share of the length to go to, 0 to 1.
  final ValueChanged<double> onSeek;

  static const double _thumb = 11;
  static const double _track = 4;

  @override
  Widget build(BuildContext context) {
    final played =
        length > Duration.zero ? (position.inMilliseconds / length.inMilliseconds).clamp(0.0, 1.0) : 0.0;
    return LayoutBuilder(
      builder: (context, box) {
        final room = box.maxWidth - _thumb;
        void seek(Offset at) => onSeek((1 - (at.dx - _thumb / 2) / room).clamp(0.0, 1.0));
        return GestureDetector(
          key: const ValueKey('call-seek'),
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) => seek(details.localPosition),
          onHorizontalDragUpdate: (details) => seek(details.localPosition),
          child: Stack(
            alignment: Alignment.centerRight,
            children: [
              _line(box.maxWidth, AppColors.gray2),
              _line(room * played + _thumb / 2, AppColors.secondary),
              Positioned(
                right: room * played,
                child: Container(
                  width: _thumb,
                  height: _thumb,
                  decoration: const BoxDecoration(color: AppColors.secondary, shape: BoxShape.circle),
                ),
              ),
              const SizedBox(width: double.infinity, height: double.infinity),
            ],
          ),
        );
      },
    );
  }

  Widget _line(double width, Color color) => Container(
        width: width,
        height: _track,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(_track)),
      );
}

/// «تماس بی‌پاسخ از طرف مشاور»: how a call went that left no recording.
class _CallLine extends StatelessWidget {
  const _CallLine({required this.message, required this.time});

  final ChatMessage message;
  final String time;

  @override
  Widget build(BuildContext context) {
    final talked = message.callStatus == CallStatus.ended;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: AppColors.gray2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        textDirection: TextDirection.rtl,
        children: [
          Icon(
            talked ? IconsaxPlusBold.call : IconsaxPlusBold.call_slash,
            size: 15,
            color: talked ? AppColors.secondaryInk : AppColors.errorColor,
          ),
          const SizedBox(width: 7),
          Flexible(
            child: ReText(
              // The sign in front is for app builds that show only the text.
              message.content.replaceFirst('📞 ', ''),
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: AppColors.black1,
              maxLines: 1,
            ),
          ),
          const SizedBox(width: 8),
          ReText(time, fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.gray),
        ],
      ),
    );
  }
}

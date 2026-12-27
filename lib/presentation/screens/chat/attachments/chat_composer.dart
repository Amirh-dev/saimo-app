// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:simo_learn/presentation/widgets/_widgets.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:solar_icons/solar_icons.dart';

import 'chat_format.dart';
import 'voice_player.dart';
import 'voice_recorder.dart';

/// The bottom of a chat: text, the + button, and voice notes.
///
/// The app is right to left: the mic (or send) sits on the right, + on the
/// left. Hold the mic to record; slide left to throw it away, slide up to
/// keep recording hands-free; then send it or listen first.
class ChatComposer extends StatefulWidget {
  const ChatComposer({
    super.key,
    required this.controller,
    required this.onSendText,
    required this.onAttach,
    required this.onVoice,
    this.onCamera,
    this.onTyping,
    this.top,
    this.hintText = 'پیام...',
    this.recorder,
    this.editing = false,
    this.focusNode,
  });

  final TextEditingController controller;
  final VoidCallback onSendText;
  final VoidCallback onAttach;
  final ValueChanged<VoiceClip> onVoice;

  /// Opens the camera straight away (the paperclip opens the full sheet).
  final VoidCallback? onCamera;

  /// Called at most every 3 seconds while the user types.
  final VoidCallback? onTyping;

  /// Above the input, such as the message being replied to.
  final Widget? top;
  final String hintText;

  /// The text is a sent message being changed: a check mark saves it, and
  /// there is nothing to record or attach.
  final bool editing;
  final FocusNode? focusNode;

  /// For tests; otherwise the composer makes its own.
  final VoiceRecorderController? recorder;

  static const Duration typingEvery = Duration(seconds: 3);

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> with WidgetsBindingObserver {
  late VoiceRecorderController _recorder;
  bool _ownsRecorder = false;
  bool _hasText = false;
  bool _pointerDown = false;
  bool _opening = false;

  /// Counts the times the app left the foreground: a permission dialog
  /// does that, and takes the finger off the mic with it.
  int _interruptions = 0;
  Offset? _downPosition;
  DateTime? _downAt;
  DateTime? _lastTyping;

  AudioPlayer? _previewPlayer;
  StreamSubscription<Duration>? _previewPosition;
  StreamSubscription<PlayerState>? _previewState;
  bool _previewPlaying = false;
  Duration _previewAt = Duration.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _recorder = widget.recorder ?? VoiceRecorderController();
    _ownsRecorder = widget.recorder == null;
    _recorder.addListener(_onRecorder);
    _recorder.onLimitReached = (clip) {
      if (!mounted) return;
      showReToast(context, 'ویس به ۵ دقیقه رسید و فرستاده شد.', ReToastType.info);
      widget.onVoice(clip);
    };
    widget.controller.addListener(_onText);
    _hasText = widget.controller.text.trim().isNotEmpty;
  }

  @override
  void didUpdateWidget(covariant ChatComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onText);
      widget.controller.addListener(_onText);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_onText);
    _recorder.removeListener(_onRecorder);
    if (_ownsRecorder) _recorder.dispose();
    _disposePreview();
    super.dispose();
  }

  void _onRecorder() {
    if (_recorder.stage != VoiceStage.preview) _disposePreview();
    if (mounted) setState(() {});
  }

  void _onText() {
    final hasText = widget.controller.text.trim().isNotEmpty;
    if (hasText) {
      final now = DateTime.now();
      final last = _lastTyping;
      if (last == null || now.difference(last) >= ChatComposer.typingEvery) {
        _lastTyping = now;
        widget.onTyping?.call();
      }
    }
    if (hasText != _hasText) setState(() => _hasText = hasText);
  }

  // Holding the mic.

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) return;
    _interruptions += 1;
    // The app went to the background mid-hold (a call, the notification
    // shade): the finger is gone, so keep the recording for listening
    // instead of leaving it running or sending it.
    if (_recorder.stage == VoiceStage.recording) {
      _pointerDown = false;
      unawaited(_recorder.toPreview());
    }
  }

  Future<void> _onPointerDown(PointerDownEvent event) async {
    if (_hasText || widget.editing || _opening || _recorder.stage != VoiceStage.idle) return;
    _pointerDown = true;
    _downPosition = event.position;
    _downAt = DateTime.now();
    _opening = true;
    try {
      unawaited(HapticFeedback.lightImpact());
      await ChatVoicePlayer.instance.stop();
      final interruptions = _interruptions;
      final asking = Stopwatch()..start();
      final allowed = await _recorder.ensurePermission();
      if (!allowed) {
        _pointerDown = false;
        if (mounted) {
          showReToast(context, 'برای فرستادن ویس، اجازهٔ میکروفون رو بده.', ReToastType.info);
        }
        return;
      }
      // The first time, a permission dialog opens and the finger is lifted
      // on it; the screen may never hear that it let go. Start only with the
      // next hold instead of recording with nobody holding the button.
      final asked = _interruptions != interruptions || asking.elapsed > const Duration(milliseconds: 900);
      if (asked) {
        _pointerDown = false;
        if (mounted) {
          showReToast(context, 'حالا دکمهٔ میکروفون رو نگه دار و حرف بزن.', ReToastType.info);
        }
        return;
      }
      if (!_pointerDown) {
        if (mounted) showReToast(context, 'برای ضبط ویس، دکمه رو نگه دار.', ReToastType.info);
        return;
      }
      final started = await _recorder.start();
      if (!started) {
        _pointerDown = false;
        if (mounted) {
          showReToast(context, 'برای فرستادن ویس، اجازهٔ میکروفون رو بده.', ReToastType.info);
        }
        return;
      }
      // Let go while the microphone was still opening.
      if (!_pointerDown) await _release();
    } finally {
      _opening = false;
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    final from = _downPosition;
    if (!_pointerDown || from == null) return;
    _recorder.drag(
      dx: math.max(0, from.dx - event.position.dx),
      dy: math.max(0, from.dy - event.position.dy),
    );
    if (_recorder.cancelProgress >= 1) {
      _pointerDown = false;
      unawaited(HapticFeedback.mediumImpact());
      unawaited(_recorder.cancel());
    }
  }

  void _onPointerUp(PointerEvent _) {
    if (!_pointerDown) return;
    _pointerDown = false;
    unawaited(_release());
  }

  Future<void> _release() async {
    if (_recorder.stage != VoiceStage.recording) return;
    final at = _downAt;
    if (at != null && DateTime.now().difference(at) < const Duration(milliseconds: 400)) {
      await _recorder.cancel();
      if (mounted) showReToast(context, 'برای ضبط ویس، دکمه رو نگه دار.', ReToastType.info);
      return;
    }
    final clip = await _recorder.finish();
    if (clip != null) {
      widget.onVoice(clip);
    } else if (mounted) {
      showReToast(context, 'ویس خیلی کوتاه بود.', ReToastType.info);
    }
  }

  Future<void> _sendLocked() async {
    final clip = await _recorder.finish();
    if (clip != null) widget.onVoice(clip);
  }

  void _sendPreview() {
    _disposePreview();
    final clip = _recorder.takeClip();
    if (clip != null) widget.onVoice(clip);
  }

  void _discard() {
    _disposePreview();
    unawaited(_recorder.cancel());
  }

  // Listening before sending.

  Future<void> _togglePreview() async {
    final clip = _recorder.clip;
    final uri = clip?.playUri;
    if (clip == null || uri == null) return;
    var player = _previewPlayer;
    if (player == null) {
      player = _previewPlayer = AudioPlayer();
      _previewPosition = player.positionStream.listen((p) {
        if (mounted) setState(() => _previewAt = p);
      });
      _previewState = player.playerStateStream.listen((s) {
        final done = s.processingState == ProcessingState.completed;
        if (done) {
          unawaited(player!.pause());
          unawaited(player.seek(Duration.zero));
        }
        if (mounted) setState(() => _previewPlaying = s.playing && !done);
      });
      try {
        await player.setUrl(uri);
      } catch (_) {
        if (mounted) showReToast(context, 'پخش ناموفق بود.', ReToastType.failed);
        return;
      }
    }
    if (player.playing) {
      await player.pause();
    } else {
      unawaited(player.play());
    }
  }

  void _disposePreview() {
    _previewPosition?.cancel();
    _previewState?.cancel();
    _previewPlayer?.dispose();
    _previewPlayer = null;
    _previewPosition = null;
    _previewState = null;
    _previewPlaying = false;
    _previewAt = Duration.zero;
  }

  @override
  Widget build(BuildContext context) {
    final stage = _recorder.stage;
    final idle = stage == VoiceStage.idle;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.white.withOpacity(0.94),
              borderRadius: BorderRadius.circular(36),
              boxShadow: [
                BoxShadow(
                  color: AppColors.black.withOpacity(0.05),
                  blurRadius: 20,
                  offset: const Offset(0, -8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (idle && widget.top != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: widget.top),
                SizedBox(
                  height: idle ? null : 48,
                  child: Row(
                    children: [
                      _mainButton(stage),
                      const SizedBox(width: 8),
                      Expanded(child: _middle(stage)),
                      if (stage == VoiceStage.locked || stage == VoiceStage.preview) ...[
                        const SizedBox(width: 8),
                        _SideButton(
                          key: const ValueKey('voice-discard'),
                          icon: Icons.delete_outline_rounded,
                          color: AppColors.errorColor,
                          onTap: _discard,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (stage == VoiceStage.recording) _lockHint(),
        ],
      ),
    );
  }

  /// The mic while idle (send once there is text or a finished recording).
  /// The same widget stays under the finger the whole time it is held.
  Widget _mainButton(VoiceStage stage) {
    final recording = stage == VoiceStage.recording;
    final editing = widget.editing && stage == VoiceStage.idle;
    final showSend = editing || _hasText || stage == VoiceStage.locked || stage == VoiceStage.preview;
    final VoidCallback? onTap = switch (stage) {
      VoiceStage.locked => _sendLocked,
      VoiceStage.preview => _sendPreview,
      VoiceStage.recording => null,
      VoiceStage.idle => _hasText || widget.editing ? widget.onSendText : null,
    };
    return Listener(
      key: const ValueKey('chat-mic-slot'),
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerUp,
      onPointerCancel: _onPointerUp,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedScale(
          scale: recording ? 1.45 : 1,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutBack,
          child: Container(
            key: ValueKey(editing ? 'chat-save-edit' : showSend ? 'chat-send' : 'chat-mic'),
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withOpacity(recording ? 0.22 : 0.26),
                  blurRadius: recording ? 0 : 14,
                  spreadRadius: recording ? 10 : 0,
                  offset: recording ? Offset.zero : const Offset(0, 6),
                ),
              ],
            ),
            child: Icon(
              editing ? Icons.check_rounded : (showSend ? Icons.near_me_rounded : Icons.mic_rounded),
              color: AppColors.onDark,
              size: showSend ? 23 : 24,
            ),
          ),
        ),
      ),
    );
  }

  Widget _middle(VoiceStage stage) {
    switch (stage) {
      case VoiceStage.idle:
        return _TextInput(
          controller: widget.controller,
          hintText: widget.hintText,
          focusNode: widget.focusNode,
          onAttach: widget.editing ? null : widget.onAttach,
          onCamera: widget.editing ? null : widget.onCamera,
        );
      case VoiceStage.recording:
        final c = _recorder.cancelProgress;
        return Row(
          children: [
            const SizedBox(width: 18),
            Transform.translate(
              offset: Offset(-c * 40, 0),
              child: Opacity(
                opacity: (1 - c).clamp(0.2, 1.0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Slide toward the left to cancel (this icon never mirrors).
                    Icon(SolarIconsOutline.altArrowLeft, size: 15, color: AppColors.black1.withOpacity(0.5)),
                    const SizedBox(width: 3),
                    ReText(
                      'برای لغو بکش',
                      key: const ValueKey('voice-cancel-hint'),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.black1.withOpacity(0.55),
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            _RecordingClock(elapsed: _recorder.elapsed),
            const SizedBox(width: 10),
          ],
        );
      case VoiceStage.locked:
        final levels = _recorder.liveLevels;
        final recent = levels.length > 60 ? levels.sublist(levels.length - 60) : levels;
        return Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(28)),
          child: Row(
            children: [
              GestureDetector(
                key: const ValueKey('voice-stop'),
                onTap: _recorder.toPreview,
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(color: AppColors.inverse, shape: BoxShape.circle),
                  child: const Icon(Icons.stop_rounded, color: AppColors.onDark, size: 18),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CustomPaint(
                  size: const Size(double.infinity, 26),
                  painter: VoiceWavePainter(
                    values: [for (final v in recent) (v * 100).round()],
                    played: 1,
                    playedColor: AppColors.black1.withOpacity(0.55),
                    restColor: AppColors.black1.withOpacity(0.2),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _RecordingClock(elapsed: _recorder.elapsed),
            ],
          ),
        );
      case VoiceStage.preview:
        final clip = _recorder.clip;
        final total = clip?.duration ?? Duration.zero;
        final played =
            total.inMilliseconds == 0 ? 0.0 : (_previewAt.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
        return Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(28)),
          child: Row(
            children: [
              const SizedBox(width: 6),
              ReText(
                voiceTimeLabel(_previewPlaying || _previewAt > Duration.zero ? _previewAt : total),
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AppColors.black1.withOpacity(0.6),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CustomPaint(
                  size: const Size(double.infinity, 26),
                  painter: VoiceWavePainter(
                    values: clip?.waveform ?? const [],
                    played: played,
                    playedColor: AppColors.secondary,
                    restColor: AppColors.black1.withOpacity(0.22),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // Play sits at the left, as in voice notes in the chat.
              GestureDetector(
                key: const ValueKey('voice-preview-play'),
                onTap: _togglePreview,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: const BoxDecoration(color: AppColors.inverse, shape: BoxShape.circle),
                  child: _previewPlaying
                      ? const Icon(Icons.pause_rounded, color: AppColors.onDark, size: 19)
                      : const Icon(Icons.play_arrow_rounded, color: AppColors.onDark, size: 21),
                ),
              ),
            ],
          ),
        );
    }
  }

  /// The lock above the held mic: slide up to record hands-free.
  Widget _lockHint() {
    final p = _recorder.lockProgress;
    return Positioned(
      right: 26,
      bottom: 92 + p * 24,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            key: const ValueKey('voice-lock'),
            width: 40,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(color: AppColors.black.withOpacity(0.10), blurRadius: 14, offset: const Offset(0, 5)),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  p > 0.6 ? Icons.lock_rounded : Icons.lock_outline_rounded,
                  size: 18,
                  color: Color.lerp(AppColors.black1, AppColors.primary, p),
                ),
                const SizedBox(height: 6),
                Icon(Icons.keyboard_arrow_up_rounded, size: 18, color: AppColors.black1.withOpacity(0.5)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Padding(
              padding: const EdgeInsets.only(top: 9),
              child: AnimatedOpacity(
                opacity: p > 0.15 ? 0 : 1,
                duration: const Duration(milliseconds: 150),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(color: AppColors.inverse, borderRadius: BorderRadius.circular(10)),
                  child: const ReText(
                    'برای ضبط بدون دست، بکش بالا',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onDark,
                  ),
                ),
              )),
        ],
      ),
    );
  }
}

class _TextInput extends StatelessWidget {
  const _TextInput({required this.controller, required this.hintText, this.onAttach, this.onCamera, this.focusNode});

  final TextEditingController controller;
  final String hintText;
  final FocusNode? focusNode;
  final VoidCallback? onAttach;
  final VoidCallback? onCamera;

  Widget _icon(String key, IconData icon, VoidCallback onTap) => GestureDetector(
        key: ValueKey(key),
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 38,
          height: 48,
          child: Icon(icon, size: 21, color: AppColors.black1.withOpacity(0.55)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(28)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.newline,
              keyboardType: TextInputType.multiline,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontFamily: AppFonts.iranSansVar,
                fontSize: 12.5,
                fontVariations: [FontVariation.weight(600)],
                color: AppColors.black1,
              ),
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: TextStyle(
                  fontFamily: AppFonts.iranSansVar,
                  fontSize: 12,
                  color: AppColors.black1.withOpacity(0.36),
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.fromLTRB(4, 14, 18, 14),
              ),
            ),
          ),
          // Camera and attach live inside the box (left in this RTL app).
          if (onCamera != null) _icon('chat-camera-button', Icons.photo_camera_outlined, onCamera!),
          if (onAttach != null) _icon('chat-attachment-button', Icons.attach_file_rounded, onAttach!),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

class _SideButton extends StatelessWidget {
  const _SideButton({super.key, required this.icon, required this.onTap, this.color = AppColors.black1});

  final IconData icon;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: AppColors.white,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.gray2),
        ),
        child: Icon(icon, color: color, size: 24),
      ),
    );
  }
}

/// «۰:۱۲» with a blinking red dot.
class _RecordingClock extends StatelessWidget {
  const _RecordingClock({required this.elapsed});

  final Duration elapsed;

  @override
  Widget build(BuildContext context) {
    final on = (elapsed.inMilliseconds ~/ 500).isEven;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ReText(
          voiceTimeLabel(elapsed),
          key: const ValueKey('voice-clock'),
          fontSize: 12.5,
          fontWeight: FontWeight.w900,
          color: AppColors.black1,
        ),
        const SizedBox(width: 6),
        AnimatedOpacity(
          opacity: on ? 1 : 0.25,
          duration: const Duration(milliseconds: 200),
          child: Container(
            width: 9,
            height: 9,
            decoration: const BoxDecoration(color: AppColors.errorColor, shape: BoxShape.circle),
          ),
        ),
      ],
    );
  }
}

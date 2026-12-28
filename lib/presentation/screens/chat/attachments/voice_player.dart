// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/presentation/widgets/_widgets.dart';
import 'package:simo_learn/utils/_utils.dart';

import '../chat_models.dart';
import 'chat_format.dart';

/// Plays one chat voice note at a time across the app. The speed the user
/// picks stays for the next notes.
class ChatVoicePlayer extends ChangeNotifier {
  ChatVoicePlayer._();

  static final ChatVoicePlayer instance = ChatVoicePlayer._();

  static const speeds = [1.0, 1.5, 2.0];

  AudioPlayer? _player;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<PlayerState>? _stateSub;

  String? currentID;
  bool playing = false;
  bool loading = false;
  Duration position = Duration.zero;
  Duration? duration;
  double speed = 1;

  bool isCurrent(String id) => currentID == id;

  // Voice notes already listened to on this phone (for the blue dot).
  static const _heardKey = 'chat_voice_heard';
  final Set<String> _heard = {};
  bool _heardLoaded = false;

  bool isHeard(String id) => _heard.contains(id);

  Future<void> loadHeard() async {
    if (_heardLoaded) return;
    _heardLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      _heard.addAll(prefs.getStringList(_heardKey) ?? const []);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _markHeard(String id) async {
    if (!_heard.add(id)) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = _heard.toList();
      // Keep the newest few hundred.
      await prefs.setStringList(_heardKey, list.length > 400 ? list.sublist(list.length - 400) : list);
    } catch (_) {}
  }

  AudioPlayer _ensurePlayer() {
    final existing = _player;
    if (existing != null) return existing;
    final player = AudioPlayer();
    _positionSub = player.positionStream.listen((p) {
      position = p;
      notifyListeners();
    });
    _stateSub = player.playerStateStream.listen((s) {
      playing = s.playing && s.processingState != ProcessingState.completed;
      loading = s.processingState == ProcessingState.loading || s.processingState == ProcessingState.buffering;
      if (s.processingState == ProcessingState.completed) {
        unawaited(player.pause());
        unawaited(player.seek(Duration.zero));
        position = Duration.zero;
      }
      notifyListeners();
    });
    return _player = player;
  }

  /// Plays [attachment], or pauses it when it is already playing.
  Future<void> toggle(ChatAttachment attachment) async {
    final url = attachment.url;
    if (url == null) return;
    return toggleUrl(attachment.id, url, durationMs: attachment.durationMs);
  }

  /// Plays the recording at [url] (named [id], for [isCurrent]), or pauses it
  /// when it is already playing. Other voices (a note's voice block, a card's
  /// back) share the one player, so only one sound plays at a time.
  Future<void> toggleUrl(String id, String url, {int? durationMs, bool markHeard = true}) async {
    final player = _ensurePlayer();
    if (currentID == id) {
      if (playing) {
        await player.pause();
      } else {
        unawaited(player.play());
      }
      return;
    }
    currentID = id;
    if (markHeard) unawaited(_markHeard(id));
    position = Duration.zero;
    duration = durationMs == null ? null : Duration(milliseconds: durationMs);
    loading = true;
    notifyListeners();
    try {
      final d = await player.setUrl(url);
      if (d != null) duration = d;
      await player.setSpeed(speed);
      unawaited(player.play());
    } catch (_) {
      currentID = null;
      loading = false;
      notifyListeners();
      rethrow;
    }
  }

  /// Jumps to [fraction] (0-1) of the playing note.
  Future<void> seekFraction(double fraction) async {
    final d = duration;
    final player = _player;
    if (d == null || player == null) return;
    await player.seek(d * fraction.clamp(0.0, 1.0));
  }

  Future<void> cycleSpeed() async {
    speed = speeds[(speeds.indexOf(speed) + 1) % speeds.length];
    notifyListeners();
    await _player?.setSpeed(speed);
  }

  Future<void> stop() async {
    await _player?.stop();
    currentID = null;
    notifyListeners();
  }

  @visibleForTesting
  static void resetForTest() {
    instance._positionSub?.cancel();
    instance._stateSub?.cancel();
    instance._player = null;
    instance.currentID = null;
    instance.playing = false;
    instance.position = Duration.zero;
  }
}

/// The inside of a voice-note bubble: play button, waveform, time and speed.
class VoiceNoteView extends StatelessWidget {
  const VoiceNoteView({
    super.key,
    required this.attachment,
    required this.isMine,
    this.uploadProgress,
  });

  final ChatAttachment attachment;
  final bool isMine;

  /// While sending: 0-1.
  final double? uploadProgress;

  @override
  Widget build(BuildContext context) {
    // On my blue bubble: white play button with a blue icon, white wave.
    final accent = isMine ? AppColors.onDark : AppColors.black1;
    final ink = isMine ? AppColors.secondary : AppColors.whiteSec;
    unawaited(ChatVoicePlayer.instance.loadHeard());
    return ListenableBuilder(
      listenable: ChatVoicePlayer.instance,
      builder: (context, _) {
        final player = ChatVoicePlayer.instance;
        final current = player.isCurrent(attachment.id);
        final total = (current ? player.duration : null) ?? Duration(milliseconds: attachment.durationMs ?? 0);
        final played = current && total.inMilliseconds > 0
            ? (player.position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0)
            : 0.0;
        final time = current && (player.playing || player.position > Duration.zero)
            ? '${voiceTimeLabel(player.position)} از ${voiceTimeLabel(total)}'
            : voiceTimeLabel(total);

        final heardDot = !isMine && !current && !player.isHeard(attachment.id) && attachment.url != null;
        final showSpeed = current && (player.playing || player.position > Duration.zero);
        return SizedBox(
          width: 244,
          // RTL: the wave and time first (right), the play button at the left.
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    LayoutBuilder(
                      builder: (context, box) => GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown:
                            current ? (d) => player.seekFraction(_fraction(d.localPosition.dx, box.maxWidth)) : null,
                        onHorizontalDragUpdate:
                            current ? (d) => player.seekFraction(_fraction(d.localPosition.dx, box.maxWidth)) : null,
                        child: CustomPaint(
                          size: Size(box.maxWidth, 26),
                          painter: VoiceWavePainter(
                            values: attachment.waveform,
                            played: played,
                            playedColor: accent,
                            restColor: isMine ? AppColors.onDark.withOpacity(0.38) : AppColors.black1.withOpacity(0.18),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    SizedBox(
                      height: 18,
                      child: Row(
                        children: [
                          ReText(time,
                              fontSize: 10.5, fontWeight: FontWeight.w700, color: isMine ? AppColors.onDark.withOpacity(0.8) : AppColors.black1.withOpacity(0.5)),
                          if (heardDot) ...[
                            const SizedBox(width: 5),
                            Container(
                              key: const ValueKey('voice-unheard'),
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(color: AppColors.secondary, shape: BoxShape.circle),
                            ),
                          ],
                          const Spacer(),
                          // The speed shows while playing; it stays for the next notes.
                          if (showSpeed) VoiceSpeedButton(player: player, accent: accent, ink: ink),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              VoicePlayButton(
                accent: accent,
                ink: ink,
                playing: current && player.playing,
                loading: current && player.loading,
                progress: uploadProgress,
                onTap: attachment.url == null || uploadProgress != null
                    ? null
                    : () => playVoice(context, attachment),
              ),
            ],
          ),
        );
      },
    );
  }

  /// In RTL the wave starts at the right edge.
  static double _fraction(double dx, double width) => width <= 0 ? 0 : 1 - (dx / width);
}

/// Plays or pauses [voice], and tells the student when it cannot be played.
Future<void> playVoice(BuildContext context, ChatAttachment voice) async {
  try {
    await ChatVoicePlayer.instance.toggle(voice);
  } catch (_) {
    if (context.mounted) showReToast(context, 'پخش ناموفق بود. دوباره امتحان کن.', ReToastType.failed);
  }
}

/// The playing speed; a tap goes to the next one.
class VoiceSpeedButton extends StatelessWidget {
  const VoiceSpeedButton({
    super.key,
    required this.player,
    this.accent = AppColors.black1,
    this.ink = AppColors.whiteSec,
  });

  final ChatVoicePlayer player;
  final Color accent;

  /// The text's colour on [accent].
  final Color ink;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('voice-speed'),
      onTap: player.cycleSpeed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
        decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(20)),
        child: ReText(speedLabel(player.speed), fontSize: 10.5, fontWeight: FontWeight.w900, color: ink),
      ),
    );
  }
}

/// The round button of a voice: play, pause, loading, or being sent.
class VoicePlayButton extends StatelessWidget {
  const VoicePlayButton({
    super.key,
    required this.accent,
    this.ink = AppColors.onDark,
    required this.playing,
    required this.loading,
    required this.onTap,
    this.progress,
  });

  final Color accent;

  /// The icon's colour on [accent].
  final Color ink;
  final bool playing;
  final bool loading;
  final double? progress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('voice-play'),
      onTap: onTap,
      child: SizedBox(
        width: 42,
        height: 42,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(decoration: BoxDecoration(color: accent, shape: BoxShape.circle)),
            if (progress != null)
              SizedBox(
                width: 34,
                height: 34,
                child: CircularProgressIndicator(
                  value: progress! < 0.02 ? null : progress,
                  strokeWidth: 2.4,
                  color: ink,
                  backgroundColor: ink.withOpacity(0.25),
                ),
              )
            else if (loading)
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: ink),
              )
            else if (playing)
              Icon(Icons.pause_rounded, color: ink, size: 24)
            else
              // The user's choice: the play triangle points right (▶), as usual.
              Icon(Icons.play_arrow_rounded, color: ink, size: 26),
          ],
        ),
      ),
    );
  }
}

/// Bars of a voice note, drawn from the right; the [played] share from the
/// right in [playedColor].
class VoiceWavePainter extends CustomPainter {
  VoiceWavePainter({
    required this.values,
    required this.played,
    required this.playedColor,
    required this.restColor,
  });

  final List<int> values;
  final double played;
  final Color playedColor;
  final Color restColor;

  static const double barWidth = 3;
  static const double gap = 2;

  /// Resamples [values] to [count] bars; a flat gentle wave when empty.
  static List<double> resample(List<int> values, int count) {
    if (count <= 0) return const [];
    if (values.isEmpty) {
      return [for (var i = 0; i < count; i++) 0.25 + 0.15 * math.sin(i * 0.9).abs()];
    }
    return [
      for (var i = 0; i < count; i++)
        values[(i * values.length / count).floor().clamp(0, values.length - 1)].clamp(0, 100) / 100,
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final count = ((size.width + gap) / (barWidth + gap)).floor();
    final bars = resample(values, count);
    final paint = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < bars.length; i++) {
      final x = size.width - i * (barWidth + gap) - barWidth / 2;
      final h = math.max(4.0, bars[i] * size.height);
      paint.color = (i + 0.5) / bars.length <= played ? playedColor : restColor;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, size.height / 2), width: barWidth, height: h),
          const Radius.circular(2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(VoiceWavePainter old) =>
      old.played != played || old.values != values || old.playedColor != playedColor;
}

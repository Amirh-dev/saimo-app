import 'dart:async';
import 'dart:io' show File, Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import 'chat_media_api.dart';

/// A finished recording, ready to preview or send.
class VoiceClip {
  const VoiceClip({
    required this.bytes,
    required this.fileName,
    required this.duration,
    required this.waveform,
    this.playUri,
  });

  final Uint8List bytes;
  final String fileName;
  final Duration duration;

  /// Up to 48 loudness values 0-100.
  final List<int> waveform;

  /// Where the clip can be played from before it is sent (a file or blob).
  final String? playUri;
}

/// The microphone, behind an interface so tests can run without one.
abstract class VoiceCapture {
  Future<bool> hasPermission();
  Future<void> start();

  /// Loudness 0-1, a few times a second, while recording.
  Stream<double> get levels;

  /// Ends the recording: its bytes and where it can be played.
  Future<(Uint8List, String?)?> stop();
  Future<void> cancel();
  String get fileName;
}

class RecordVoiceCapture implements VoiceCapture {
  final AudioRecorder _recorder = AudioRecorder();
  String _ext = 'm4a';

  @override
  String get fileName => 'voice.$_ext';

  @override
  Future<bool> hasPermission() => _recorder.hasPermission();

  @override
  Future<void> start() async {
    if (kIsWeb) {
      final opus = await _recorder.isEncoderSupported(AudioEncoder.opus);
      _ext = opus ? 'webm' : 'wav';
      await _recorder.start(
        RecordConfig(encoder: opus ? AudioEncoder.opus : AudioEncoder.wav, numChannels: 1),
        path: '',
      );
      return;
    }
    final dir = await getTemporaryDirectory();
    final path = '${dir.path}${Platform.pathSeparator}voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 48000, sampleRate: 44100, numChannels: 1),
      path: path,
    );
  }

  @override
  Stream<double> get levels => _recorder
      .onAmplitudeChanged(const Duration(milliseconds: 100))
      // dBFS: about -50 is quiet speech, 0 the loudest.
      .map((a) => ((a.current + 50) / 50).clamp(0.0, 1.0));

  @override
  Future<(Uint8List, String?)?> stop() async {
    final path = await _recorder.stop();
    if (path == null || path.isEmpty) return null;
    if (kIsWeb) {
      final response = await http.get(Uri.parse(path));
      return (response.bodyBytes, path);
    }
    final bytes = await File(path).readAsBytes();
    return (bytes, Uri.file(path).toString());
  }

  @override
  Future<void> cancel() => _recorder.cancel();
}

enum VoiceStage { idle, recording, locked, preview }

/// Hold to record, slide away to cancel, slide up to lock; then send or
/// listen first.
class VoiceRecorderController extends ChangeNotifier {
  VoiceRecorderController({VoiceCapture Function()? capture, this.maxDuration = chatVoiceMaxDuration})
      : _captureFactory = capture ?? RecordVoiceCapture.new;

  /// A recording stops by itself at this length (5 minutes in chats).
  final Duration maxDuration;

  static const Duration minimum = Duration(seconds: 1);
  static const int waveBars = 48;

  final VoiceCapture Function() _captureFactory;
  VoiceCapture? _capture;
  StreamSubscription<double>? _levelSub;
  Timer? _ticker;
  DateTime? _startedAt;

  VoiceStage stage = VoiceStage.idle;
  Duration elapsed = Duration.zero;
  final List<double> _levels = [];
  VoiceClip? clip;

  /// 0 at rest, 1 when the finger has slid far enough to cancel.
  double cancelProgress = 0;

  /// 0 at rest, 1 when the finger has slid up far enough to lock.
  double lockProgress = 0;

  /// Called when [maxDuration] ends a held recording.
  void Function(VoiceClip clip)? onLimitReached;

  List<double> get liveLevels => List.unmodifiable(_levels);
  bool get isActive => stage == VoiceStage.recording || stage == VoiceStage.locked;

  /// Asks for the microphone when it is not allowed yet (the system may
  /// show a dialog); true once it is allowed.
  Future<bool> ensurePermission() => (_capture ??= _captureFactory()).hasPermission();

  /// Starts recording; false when the microphone is not allowed.
  Future<bool> start() async {
    if (stage != VoiceStage.idle) return false;
    final capture = _capture ??= _captureFactory();
    if (!await capture.hasPermission()) return false;
    _levels.clear();
    elapsed = Duration.zero;
    cancelProgress = 0;
    lockProgress = 0;
    stage = VoiceStage.recording;
    notifyListeners();
    try {
      await capture.start();
    } catch (_) {
      stage = VoiceStage.idle;
      notifyListeners();
      return false;
    }
    _startedAt = DateTime.now();
    _levelSub = capture.levels.listen((v) => _levels.add(v));
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
    return true;
  }

  void _tick() {
    final started = _startedAt;
    if (started == null) return;
    elapsed = DateTime.now().difference(started);
    if (elapsed >= maxDuration) {
      if (stage == VoiceStage.locked) {
        unawaited(toPreview());
      } else {
        unawaited(finish().then((c) {
          if (c != null) onLimitReached?.call(c);
        }));
      }
      return;
    }
    notifyListeners();
  }

  /// Moves while holding: [dx] toward the cancel side and [dy] upward, in
  /// logical pixels (both positive).
  void drag({required double dx, required double dy}) {
    if (stage != VoiceStage.recording) return;
    cancelProgress = (dx / 120).clamp(0.0, 1.0);
    lockProgress = (dy / 90).clamp(0.0, 1.0);
    if (lockProgress >= 1 && cancelProgress < 0.5) {
      lock();
      return;
    }
    notifyListeners();
  }

  void lock() {
    if (stage != VoiceStage.recording) return;
    stage = VoiceStage.locked;
    cancelProgress = 0;
    lockProgress = 0;
    notifyListeners();
  }

  /// Ends recording and returns the clip, or null when it was shorter than
  /// [minimum] (then nothing is kept).
  Future<VoiceClip?> finish() async {
    if (!isActive) return null;
    final result = await _stopCapture();
    stage = VoiceStage.idle;
    notifyListeners();
    return result;
  }

  /// Ends a locked recording and shows it for listening first.
  Future<void> toPreview() async {
    if (!isActive) return;
    final result = await _stopCapture();
    clip = result;
    stage = result == null ? VoiceStage.idle : VoiceStage.preview;
    notifyListeners();
  }

  Future<VoiceClip?> _stopCapture() async {
    _ticker?.cancel();
    unawaited(_levelSub?.cancel());
    _levelSub = null;
    final duration = elapsed;
    final stopped = await _capture?.stop();
    if (stopped == null || duration < minimum) return null;
    return VoiceClip(
      bytes: stopped.$1,
      playUri: stopped.$2,
      fileName: _capture!.fileName,
      duration: duration,
      waveform: downsample(_levels, waveBars),
    );
  }

  /// Throws the recording (or the preview) away. The screen goes back to
  /// idle at once; the microphone closes after.
  Future<void> cancel() async {
    final wasActive = isActive;
    _ticker?.cancel();
    unawaited(_levelSub?.cancel());
    _levelSub = null;
    clip = null;
    stage = VoiceStage.idle;
    elapsed = Duration.zero;
    cancelProgress = 0;
    lockProgress = 0;
    notifyListeners();
    if (wasActive) await _capture?.cancel();
  }

  /// The preview's clip, taken for sending.
  VoiceClip? takeClip() {
    final c = clip;
    clip = null;
    stage = VoiceStage.idle;
    notifyListeners();
    return c;
  }

  /// Averages [levels] (0-1) into [count] values 0-100.
  static List<int> downsample(List<double> levels, int count) {
    if (levels.isEmpty) return const [];
    final n = math.min(count, levels.length);
    return [
      for (var i = 0; i < n; i++)
        () {
          final from = (i * levels.length / n).floor();
          final to = math.max(from + 1, ((i + 1) * levels.length / n).floor());
          final slice = levels.sublist(from, to);
          final avg = slice.reduce((a, b) => a + b) / slice.length;
          return (avg * 100).round().clamp(0, 100);
        }(),
    ];
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _levelSub?.cancel();
    if (isActive) unawaited(_capture?.cancel());
    super.dispose();
  }
}

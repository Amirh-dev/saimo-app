import 'dart:async';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/chat_format.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/voice_recorder.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';

/// A voice block's recording, saved: its media key, length and loudness bars.
typedef OwnVoice = ({String key, String url, int secs, List<int> wave});

/// The longest voice a note keeps (the server allows a little more, for
/// files whose length is read a bit long).
const ownVoiceMax = Duration(minutes: 2);

/// Opens the recorder: it starts at once; the orange square ends it and puts
/// the voice in the note. A sound file from the phone works too.
Future<OwnVoice?> showOwnVoiceSheet(BuildContext context) => showModalBottomSheet<OwnVoice>(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      builder: (context) => const Directionality(textDirection: TextDirection.rtl, child: OwnVoiceSheet()),
    );

class OwnVoiceSheet extends StatefulWidget {
  const OwnVoiceSheet({super.key});

  /// Tests put a fake microphone and upload here.
  @visibleForTesting
  static VoiceCapture Function()? captureForTest;
  @visibleForTesting
  static Future<({String key, String url})> Function(Uint8List bytes, String fileName)? uploadForTest;

  @override
  State<OwnVoiceSheet> createState() => _OwnVoiceSheetState();
}

class _OwnVoiceSheetState extends State<OwnVoiceSheet> {
  late final VoiceRecorderController _rec =
      VoiceRecorderController(capture: OwnVoiceSheet.captureForTest, maxDuration: ownVoiceMax)..onLimitReached = _save;
  bool _saving = false;
  bool _denied = false;

  @override
  void initState() {
    super.initState();
    _rec.addListener(_redraw);
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _rec.removeListener(_redraw);
    _rec.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final ok = await _rec.start();
    if (!mounted) return;
    if (!ok) {
      setState(() => _denied = true);
      return;
    }
    _rec.lock();
  }

  Future<void> _again() async {
    await _rec.cancel();
    if (mounted) await _start();
  }

  Future<void> _stop() async {
    final clip = await _rec.finish();
    if (clip == null) {
      if (mounted) showReToast(context, 'ویس خیلی کوتاه بود.', ReToastType.error);
      if (mounted) await _start();
      return;
    }
    await _save(clip);
  }

  Future<void> _save(VoiceClip clip) => _upload(clip.bytes, clip.fileName, clip.duration.inSeconds, clip.waveform);

  Future<void> _upload(Uint8List bytes, String fileName, int secs, List<int> wave) async {
    final upload = OwnVoiceSheet.uploadForTest ?? NotesStore.instance.own?.uploadAudio;
    if (upload == null) return;
    setState(() => _saving = true);
    try {
      final up = await upload(bytes, fileName);
      if (mounted) Navigator.of(context).pop<OwnVoice>((key: up.key, url: up.url, secs: secs, wave: wave));
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showReToast(context, '$e', ReToastType.error);
    }
  }

  /// «یا یه فایل صوتی از گوشیت بذار».
  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.audio, withData: true);
    final file = result?.files.firstOrNull;
    if (file == null || file.bytes == null || !mounted) return;
    await _rec.cancel();
    var secs = 0;
    if (!kIsWeb && file.path != null) {
      final probe = AudioPlayer();
      try {
        secs = (await probe.setFilePath(file.path!))?.inSeconds ?? 0;
      } catch (_) {
      } finally {
        unawaited(probe.dispose());
      }
    }
    if (!mounted) return;
    if (secs > ownVoiceMax.inSeconds + 20) {
      showReToast(context, 'ویس باید کمتر از ۲ دقیقه باشه.', ReToastType.error);
      return;
    }
    final ext = (file.extension ?? 'm4a').toLowerCase();
    await _upload(file.bytes!, 'voice.$ext', secs, const []);
  }

  @override
  Widget build(BuildContext context) {
    final recording = _rec.isActive;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(
          child: Container(
              width: 40,
              height: 5,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(9))),
        ),
        const NText('ویس', size: 20, weight: 1000, align: TextAlign.center),
        const NText('بلند توضیح بده، انگار داری به یکی درس می‌دی.', size: 13, weight: 600, color: AppColors.gray, align: TextAlign.center),
        const SizedBox(height: 16),
        if (_denied)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: NText('برای ضبط ویس، اجازه‌ی میکروفون رو به سایمو بده.', size: 14, weight: 700, align: TextAlign.center),
          )
        else ...[
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Text(voiceTimeLabel(_rec.elapsed), style: Kit.style(size: 40, weight: 1000, height: 1.3)),
              const SizedBox(width: 6),
              Text('/ ${voiceTimeLabel(ownVoiceMax)}', style: Kit.style(size: 14, weight: 700, color: Kit.muted)),
            ]),
          ),
          const SizedBox(height: 12),
          SizedBox(height: 56, child: CustomPaint(painter: _LivePainter(_rec.liveLevels))),
          const SizedBox(height: 18),
          if (_saving)
            const SizedBox(height: 92, child: Center(child: CircularProgressIndicator(color: AppColors.primary)))
          else
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _RoundButton(icon: Icons.replay_rounded, label: 'از اول', onTap: recording ? _again : null),
              const SizedBox(width: 26),
              Semantics(
                button: true,
                label: 'تموم شد',
                child: GestureDetector(
                  key: const ValueKey('own-voice-stop'),
                  onTap: recording ? _stop : null,
                  child: Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.primary.withValues(alpha: 0.18), width: 7, strokeAlign: BorderSide.strokeAlignOutside),
                    ),
                    child: const Center(child: SizedBox(width: 24, height: 24, child: DecoratedBox(decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.all(Radius.circular(6)))))),
                  ),
                ),
              ),
              const SizedBox(width: 26),
              _RoundButton(icon: Icons.close_rounded, label: 'بی‌خیال', onTap: () => Navigator.of(context).pop()),
            ]),
        ],
        const SizedBox(height: 14),
        Center(
          child: TextButton(
            onPressed: _saving ? null : _pickFile,
            child: Text('یا یه فایل صوتی از گوشیت بذار', style: Kit.style(size: 13.5, weight: 800, color: Kit.muted)),
          ),
        ),
        if (!_denied)
          Container(
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(16)),
            child: const NText('روی دکمه‌ی نارنجی بزنی، ویس می‌ره تو جزوه. بعداً می‌تونی یه خط توضیح زیرش بنویسی.',
                size: 12.5, weight: 600, color: AppColors.gray),
          )
        else
          Center(
            child: TextButton(onPressed: () => Navigator.of(context).pop(), child: const NText('بستن', size: 14, weight: 800)),
          ),
      ]),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(color: ThemeColor(0xFFF1F0F5, 0xFF141930), shape: BoxShape.circle),
            child: Icon(icon, color: onTap == null ? Kit.ghost : Kit.ink, size: 24),
          ),
          const SizedBox(height: 6),
          NText(label, size: 12.5, weight: 700, color: AppColors.gray),
        ]),
      ),
    );
  }
}

/// The live loudness, newest at the left end, drawn in the main colour.
class _LivePainter extends CustomPainter {
  _LivePainter(this.levels);

  final List<double> levels;

  @override
  void paint(Canvas canvas, Size size) {
    const bar = 3.0, gap = 2.5;
    final count = ((size.width + gap) / (bar + gap)).floor();
    final paint = Paint();
    final shown = levels.length > count ? levels.sublist(levels.length - count) : levels;
    final start = (size.width - shown.length * (bar + gap)) / 2;
    for (var i = 0; i < count; i++) {
      if (i >= shown.length) break;
      final v = shown[i];
      final h = math.max(4.0, v * size.height);
      final x = start + i * (bar + gap);
      paint.color = AppColors.primary.withValues(alpha: 0.45 + 0.55 * v);
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x + bar / 2, size.height / 2), width: bar, height: h), const Radius.circular(2)),
          paint);
    }
  }

  @override
  bool shouldRepaint(_LivePainter old) => true;
}

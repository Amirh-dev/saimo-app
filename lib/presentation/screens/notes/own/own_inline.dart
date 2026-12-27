import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simo_learn/features/notes/inline_media.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/chat_format.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/voice_player.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/presentation/widgets/math_text.dart';
import 'package:simo_learn/presentation/widgets/net_image.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/colors.dart';

/// Read-only text with its voices and photos: a voice is a small pill in the
/// line, a photo either a small picture in the line or a picture on a line
/// of its own. Bold, highlight and formulas are drawn as everywhere else.
class InlineRich extends StatelessWidget {
  const InlineRich(this.text, {super.key, required this.style, this.align = TextAlign.right});

  final String text;
  final TextStyle style;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    // Cut at the photos that stand on their own line.
    final runs = <List<InlinePart>>[[]];
    final photos = <InlinePhoto>[];
    for (final p in inlineParts(text)) {
      if (p.media case InlinePhoto(block: true)) {
        photos.add(p.media! as InlinePhoto);
        runs.add([]);
      } else {
        runs.last.add(p);
      }
    }
    final children = <Widget>[];
    for (var i = 0; i < runs.length; i++) {
      final run = runs[i];
      if (run.any((p) => p.media != null || p.text.trim().isNotEmpty)) children.add(_line(run));
      if (i < photos.length) {
        children.add(Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: InlinePhotoBlock(photo: photos[i])));
      }
    }
    if (children.length == 1) return children.single;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }

  Widget _line(List<InlinePart> run) {
    final words = run.where((p) => p.media == null).map((p) => p.text).join();
    if (MathText.hasMath(words)) {
      // Formulas are typeset as a whole: the voices and small photos follow.
      return Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, runSpacing: 6, textDirection: TextDirection.rtl, children: [
        MathText(words.trim().replaceAll(RegExp(r'\*\*|=='), ''), style: style, textAlign: align),
        for (final p in run)
          if (p.media != null) _chip(p.media!),
      ]);
    }
    return Text.rich(
      TextSpan(children: [
        for (final p in run)
          if (p.media == null)
            ...kitSpans(p.text, style)
          else
            WidgetSpan(alignment: PlaceholderAlignment.middle, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: _chip(p.media!))),
      ]),
      textAlign: align,
      textDirection: TextDirection.rtl,
    );
  }

  Widget _chip(InlineMedia m) => switch (m) {
        InlineVoice() => InlineVoiceChip(voice: m),
        InlinePhoto() => InlinePhotoThumb(photo: m),
      };
}

/// A voice in the line: play, its wave, its length. Dark while it plays.
class InlineVoiceChip extends StatelessWidget {
  const InlineVoiceChip({super.key, required this.voice});

  final InlineVoice voice;

  @override
  Widget build(BuildContext context) {
    final player = ChatVoicePlayer.instance;
    final id = 'own-inline-${voice.key}';
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        final current = player.isCurrent(id);
        final total = (current ? player.duration : null) ?? Duration(seconds: voice.secs);
        final played = current && total.inMilliseconds > 0 ? (player.position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0) : 0.0;
        final on = current && (player.playing || player.loading);
        final ink = on ? Colors.white : Kit.ink;
        return Semantics(
          button: true,
          label: on ? 'مکث ویس' : 'پخش ویس، ${voiceTimeLabel(total)}',
          excludeSemantics: true,
          child: GestureDetector(
            key: ValueKey('inline-voice-${voice.key}'),
            onTap: () {
              HapticFeedback.selectionClick();
              player.toggleUrl(id, ownMediaUrl(voice.key), durationMs: voice.secs * 1000, markHeard: false).catchError((Object _) {
                if (context.mounted) showReToast(context, 'ویس پخش نشد. اینترنتت رو چک کن.', ReToastType.error);
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              height: 30,
              padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 10, 0),
              decoration: BoxDecoration(
                color: on ? Kit.ink : AppColors.whiteSec,
                borderRadius: BorderRadius.circular(100),
                border: Border.all(color: Kit.ink, width: 1.5),
              ),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: const BoxDecoration(color: Color(0xFFF14922), shape: BoxShape.circle),
                    child: current && player.loading
                        ? const Padding(padding: EdgeInsets.all(5), child: CircularProgressIndicator(strokeWidth: 1.8, color: Colors.white))
                        : Icon(current && player.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 15, color: Colors.white),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 46,
                    height: 16,
                    child: CustomPaint(
                      painter: VoiceWavePainter(values: voice.wave, played: played, playedColor: ink, restColor: ink.withValues(alpha: 0.35)),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(faDigits(voiceTimeLabel(current && player.position > Duration.zero ? player.position : total)),
                      style: Kit.style(size: 11.5, weight: 900, color: ink, height: 1.2)),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A photo in the line: about as tall as the text; a tap opens it big.
class InlinePhotoThumb extends StatelessWidget {
  const InlinePhotoThumb({super.key, required this.photo, this.selected = false});

  final InlinePhoto photo;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final url = ownMediaUrl(photo.key);
    return Semantics(
      button: true,
      image: true,
      label: 'عکس، بزن تا بزرگ شه',
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('inline-photo-${photo.key}'),
        onTap: () => showPhotoViewer(context, url),
        child: Container(
          width: 46,
          height: 32,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Kit.blue,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Kit.ink, width: 1.5),
          ),
          child: NetImage(url, fit: BoxFit.cover),
        ),
      ),
    );
  }
}

/// A photo on a line of its own, as wide as the text.
class InlinePhotoBlock extends StatelessWidget {
  const InlinePhotoBlock({super.key, required this.photo, this.height});

  final InlinePhoto photo;

  /// A fixed height, the picture cropped to fill it; null: its own shape.
  final double? height;

  @override
  Widget build(BuildContext context) {
    final url = ownMediaUrl(photo.key);
    return Semantics(
      button: true,
      image: true,
      label: 'عکس، بزن تا بزرگ شه',
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('inline-photo-${photo.key}'),
        onTap: () => showPhotoViewer(context, url),
        child: Container(
          clipBehavior: Clip.antiAlias,
          height: height,
          constraints: height == null ? const BoxConstraints(minHeight: 80, maxHeight: 360) : null,
          decoration: BoxDecoration(
            color: Kit.blue,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const ThemeColor(0xFFE4E4EC, 0xFF2A3152), width: 1.5),
          ),
          child: NetImage(url, fit: height == null ? BoxFit.fitWidth : BoxFit.cover),
        ),
      ),
    );
  }
}

/// A voice or photo inside the text being written: it looks as it does when
/// reading, with an orange ring while it is selected.
class InlineMediaInField extends StatelessWidget {
  const InlineMediaInField({super.key, required this.media, this.selected = false});

  final InlineMedia media;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final m = media;
    final Widget child = switch (m) {
      InlineVoice() => Padding(padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2), child: InlineVoiceChip(voice: m)),
      InlinePhoto(block: false) => Padding(padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2), child: InlinePhotoThumb(photo: m)),
      InlinePhoto() => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          // The field sets a line's height before the picture loads, so here
          // the picture has a fixed height; reading shows it whole.
          child: FractionallySizedBox(widthFactor: 0.96, alignment: AlignmentDirectional.centerStart, child: InlinePhotoBlock(photo: m, height: 150)),
        ),
    };
    if (!selected) return child;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(switch (m) { InlineVoice() => 100, InlinePhoto(block: true) => 16, _ => 10 }),
        boxShadow: const [BoxShadow(color: Color(0xFFF14922), spreadRadius: 2)],
      ),
      child: child,
    );
  }
}

/// A photo over the whole screen: pinch to zoom, swipe down or ✕ to close.
Future<void> showPhotoViewer(BuildContext context, String url) => Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: const Color(0xF00F0F14),
      pageBuilder: (context, _, __) => _PhotoViewer(url: url),
      transitionsBuilder: (context, a, _, child) => FadeTransition(opacity: a, child: child),
    ));

class _PhotoViewer extends StatefulWidget {
  const _PhotoViewer({required this.url});

  final String url;

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  double _drag = 0;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Stack(children: [
        Positioned.fill(
          child: GestureDetector(
            onVerticalDragUpdate: (d) => setState(() => _drag = (_drag + d.delta.dy).clamp(0, 400)),
            onVerticalDragEnd: (_) {
              if (_drag > 120) {
                Navigator.of(context).maybePop();
              } else {
                setState(() => _drag = 0);
              }
            },
            child: Transform.translate(
              offset: Offset(0, _drag),
              child: InteractiveViewer(
                maxScale: 5,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: ClipRRect(borderRadius: BorderRadius.circular(14), child: NetImage(widget.url, fit: BoxFit.contain)),
                  ),
                ),
              ),
            ),
          ),
        ),
        PositionedDirectional(
          top: MediaQuery.paddingOf(context).top + 12,
          end: 16,
          child: Semantics(
            button: true,
            label: 'بستن',
            child: GestureDetector(
              key: const ValueKey('photo-viewer-close'),
              onTap: () => Navigator.of(context).maybePop(),
              child: Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(color: Color(0x24FFFFFF), shape: BoxShape.circle),
                child: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

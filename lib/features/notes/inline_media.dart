/// Voices and photos inside a note's text, wherever the student put them,
/// like formulas. Each one is a token in the text:
///
///   `[[ویس ۰:۱۲|v:KEY:12:WAVE]]`  a voice: its upload key, its length in
///                                 seconds and its loudness bars (a-z);
///   `[[عکس|p:KEY:i]]`             a photo: small inside the line (i) or on
///                                 a line of its own (b).
///
/// The part before «|» is what an editor shows in place of the token, and
/// what an older app build shows as plain text. The server reads the same
/// tokens (internal/notes/inline_media.go) to count voices and photos.
sealed class InlineMedia {
  const InlineMedia(this.key);

  /// The upload's key (served from /notes/cover/{key}).
  final String key;

  String get token;
}

class InlineVoice extends InlineMedia {
  const InlineVoice(super.key, {required this.secs, this.wave = const []});

  final int secs;

  /// Loudness bars, 0-100.
  final List<int> wave;

  @override
  String get token {
    final bars = _shrink(wave, 24).map((v) => String.fromCharCode(0x61 + (v.clamp(0, 100) * 25 ~/ 100))).join();
    return '[[ویس ${_fa(voiceClock(secs))}|v:$key:$secs:$bars]]';
  }
}

class InlinePhoto extends InlineMedia {
  const InlinePhoto(super.key, {this.block = false});

  /// On a line of its own, as wide as the text; else small inside the line.
  final bool block;

  InlinePhoto withBlock(bool b) => InlinePhoto(key, block: b);

  @override
  String get token => '[[عکس|p:$key:${block ? 'b' : 'i'}]]';
}

/// «۰:۱۲»-style length, in Latin digits (callers turn them Persian).
String voiceClock(int secs) => '${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}';

final inlineMediaRe = RegExp(r'\[\[([^\[\]|\n]{1,24})\|([vp]):([A-Za-z0-9._/-]{1,120})(?::([^\[\]\n]{0,80}))?\]\]');

InlineMedia? _parse(RegExpMatch m) {
  final key = m.group(3)!;
  final rest = (m.group(4) ?? '').split(':');
  if (m.group(2) == 'v') {
    final secs = int.tryParse(rest.first) ?? 0;
    final bars = rest.length > 1 ? rest[1] : '';
    return InlineVoice(key, secs: secs, wave: [
      for (final c in bars.codeUnits)
        if (c >= 0x61 && c <= 0x7A) (c - 0x61) * 4,
    ]);
  }
  return InlinePhoto(key, block: rest.first == 'b');
}

/// A piece of text, or a voice or photo, in the order they come.
typedef InlinePart = ({String text, InlineMedia? media, int start, int end});

/// [text] cut into its words and its voices and photos.
List<InlinePart> inlineParts(String text) {
  final out = <InlinePart>[];
  var at = 0;
  for (final m in inlineMediaRe.allMatches(text)) {
    final media = _parse(m);
    if (media == null) continue;
    if (m.start > at) out.add((text: text.substring(at, m.start), media: null, start: at, end: m.start));
    out.add((text: m[0]!, media: media, start: m.start, end: m.end));
    at = m.end;
  }
  if (at < text.length) out.add((text: text.substring(at), media: null, start: at, end: text.length));
  return out;
}

bool hasInlineMedia(String text) => text.contains('[[') && inlineMediaRe.hasMatch(text);

/// The voices and photos in [text].
List<InlineMedia> inlineMediaIn(String text) => [
      if (text.contains('[['))
        for (final p in inlineParts(text))
          if (p.media != null) p.media!,
    ];

/// [text] without its voices and photos (for cards, search and titles).
String withoutInlineMedia(String text) =>
    text.contains('[[') ? text.replaceAll(inlineMediaRe, ' ').replaceAll(RegExp(r'[ \t]{2,}'), ' ').trim() : text;

/// [text] with the token at [range] replaced by [media] (null: removed).
String replaceInline(String text, TextRangeLike range, InlineMedia? media) =>
    text.replaceRange(range.start, range.end, media?.token ?? '');

/// A start and an end, without needing Flutter here.
typedef TextRangeLike = ({int start, int end});

List<int> _shrink(List<int> v, int n) {
  if (v.length <= n) return v;
  return [for (var i = 0; i < n; i++) v[(i * v.length) ~/ n]];
}

String _fa(String s) => s.replaceAllMapped(RegExp('[0-9]'), (m) => '۰۱۲۳۴۵۶۷۸۹'[m[0]!.codeUnitAt(0) - 0x30]);

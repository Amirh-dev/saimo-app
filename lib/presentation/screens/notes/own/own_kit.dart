import 'package:simo_learn/features/notes/inline_media.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_inline.dart';
import 'package:simo_learn/utils/_utils.dart';

/// The published-note look (simo-backend internal/noteskit/assets/kit.css,
/// «pastel layer») drawn natively, so a student's own note looks exactly like
/// the notes in the store: grid paper, brush-stroke headings, sticky-note
/// boxes. Colours and shapes come from the block type only; nothing here can
/// be styled by the student.
class Kit {
  static const paper = ThemeColor(0xFFFFFDF8, 0xFF141826);
  static const grid = ThemeColor(0xFFE9EDF5, 0xFF1D2338);
  static const ink = ThemeColor(0xFF2B2A33, 0xFFEEF0FA);
  static const muted = ThemeColor(0xFF5D5B66, 0xFFB4BAD4);
  static const ghost = Color(0xFFA9A7B3);

  static const pink = ThemeColor(0xFFFFD9E3, 0xFF53384B), pinkInk = ThemeColor(0xFFD6457A, 0xFFFF8DB0), pinkBrush = ThemeColor(0xFFFFC7D6, 0xFF8E556E);
  static const blue = ThemeColor(0xFFD6E6FF, 0xFF314161), blueInk = ThemeColor(0xFF3F6FD8, 0xFF7FB0FF), blueBrush = ThemeColor(0xFFC6DBFF, 0xFF4C6797);
  static const yellow = ThemeColor(0xFFFFF1B8, 0xFF534734), yellowInk = ThemeColor(0xFFB07F00, 0xFFFFC55A), yellowBrush = ThemeColor(0xFFFFE98F, 0xFF8E7241);
  static const mint = ThemeColor(0xFFD2F3E3, 0xFF294F4A), mintInk = ThemeColor(0xFF1C9A62, 0xFF63E2AC), mintBrush = ThemeColor(0xFFBDEED5, 0xFF3D816C);
  static const lilac = ThemeColor(0xFFE6DCFF, 0xFF413D61), lilacInk = ThemeColor(0xFF7A55D6, 0xFFBBA0FF), lilacBrush = ThemeColor(0xFFDCCFFF, 0xFF6B5F97);
  static const peach = ThemeColor(0xFFFFE0CC, 0xFF533F3A);

  static const peachInk = ThemeColor(0xFFD0662A, 0xFFFFA970);

  /// The plain (white) box: a step above the paper at night.
  static const box = ThemeColor(0xFFFFFFFF, 0xFF20273C);

  /// Behind ==highlighted== words: yellow by day, orange at night.
  static const highlight = ThemeColor(0xFFFFEFA8, 0xFFA84D0C);

  /// Words on [highlight]: their own colour by day, white at night.
  static Color? onHighlight(Color? own) => ThemeColor.isDark ? AppColors.onDark : own;

  /// Line around labels, numbers and ticks. At night a bright outline glares,
  /// so the fill alone carries them.
  static const outline = ThemeColor(0xFF2B2A33, 0x00000000);

  /// The text colour on a pastel [fill]: ink by day, the pastel's own bright
  /// shade at night.
  static Color onFill(Color fill) => ThemeColor.isDark
      ? switch (fill) {
          pink => pinkInk,
          blue => blueInk,
          yellow => yellowInk,
          mint => mintInk,
          lilac => lilacInk,
          peach => peachInk,
          _ => ink,
        }
      : ink;

  /// A label's fill at night: its pastel over the box it sits on.
  static Color chipFill(Color fill) => ThemeColor.isDark ? onFill(fill).withValues(alpha: 0.24) : fill;

  static const shadow = [
    BoxShadow(color: Color(0x0A000000), offset: Offset(0, 1)),
    BoxShadow(color: Color(0x262B2A33), blurRadius: 14, offset: Offset(0, 6), spreadRadius: -6),
  ];

  static TextStyle style({double size = 15.5, Object weight = 500, Color color = ink, double height = 2}) => TextStyle(
        fontFamily: AppFonts.iranSansVar,
        fontVariations: AppFonts.fontVariations(weight),
        fontSize: size,
        height: height,
        color: color,
        letterSpacing: -0.3,
      );

  /// Heading brush colours, in turn: pink, blue, yellow, mint, lilac.
  static const brushes = [pinkBrush, blueBrush, yellowBrush, mintBrush, lilacBrush];

  /// Default labels on boxes.
  static String defaultLabel(OwnBlockType t) => switch (t) {
        OwnBlockType.def => 'تعریف',
        OwnBlockType.tip => 'نکته',
        OwnBlockType.warn => 'دام تستی',
        OwnBlockType.summary => 'خلاصه',
        _ => '',
      };
}

/// Grid paper behind the note.
class KitPaper extends StatelessWidget {
  const KitPaper({super.key, required this.child, this.plain = false});

  final Widget child;

  /// Plain white, no grid: the page while writing.
  final bool plain;

  @override
  Widget build(BuildContext context) {
    if (plain) return ColoredBox(key: const ValueKey('paper-plain'), color: AppColors.whiteSec, child: child);
    return CustomPaint(painter: _GridPainter(), child: child);
  }
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Kit.paper);
    final p = Paint()
      ..color = Kit.grid
      ..strokeWidth = 1;
    for (var y = 0.0; y < size.height; y += 22) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
    for (var x = 0.0; x < size.width; x += 22) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => false;
}

/// Inline marks: **bold** and ==highlight==.
List<InlineSpan> kitSpans(String text, TextStyle base) {
  final out = <InlineSpan>[];
  final re = RegExp(r'\*\*(.+?)\*\*|==(.+?)==');
  var at = 0;
  for (final m in re.allMatches(text)) {
    if (m.start > at) out.add(TextSpan(text: text.substring(at, m.start), style: base));
    if (m.group(1) != null) {
      out.add(TextSpan(text: m.group(1), style: base.copyWith(fontVariations: AppFonts.fontVariations(900))));
    } else {
      out.add(
          TextSpan(text: m.group(2), style: base.copyWith(fontVariations: AppFonts.fontVariations(800), color: Kit.onHighlight(base.color), background: Paint()..color = Kit.highlight)));
    }
    at = m.end;
  }
  if (at < text.length) out.add(TextSpan(text: text.substring(at), style: base));
  return out;
}

/// A controller that shows **bold** and ==highlight== while typing. The marks
/// themselves stay out of sight; only the span the caret is in shows them
/// (faint), so they can still be removed or extended there.
/// Left-to-right characters that make a run inside Persian text: Latin
/// letters and digits (also Persian and Arabic digits).
bool _ltrChar(int c) =>
    (c >= 0x30 && c <= 0x39) ||
    (c >= 0x41 && c <= 0x5A) ||
    (c >= 0x61 && c <= 0x7A) ||
    (c >= 0xC0 && c <= 0x24F) ||
    (c >= 0x660 && c <= 0x669) ||
    (c >= 0x6F0 && c <= 0x6F9);

/// [value] with a collapsed caret right after a left-to-right character
/// bound to that character, so it is drawn beside it.
TextEditingValue stickyCaret(TextEditingValue value) {
  final s = value.selection;
  if (!s.isValid || !s.isCollapsed || s.baseOffset <= 0 || s.baseOffset > value.text.length || s.affinity == TextAffinity.upstream) return value;
  if (!_ltrChar(value.text.codeUnitAt(s.baseOffset - 1))) return value;
  return value.copyWith(selection: TextSelection.collapsed(offset: s.baseOffset, affinity: TextAffinity.upstream));
}

/// Around a right-to-left text field: a tap in the empty space beside a
/// line puts the caret at that line's start or end, as the eye expects.
/// (Text engines pick the nearest run edge there, which, when the line
/// ends in an English word, is the wrong end of that word.)
class KitBidiTap extends StatefulWidget {
  const KitBidiTap({super.key, required this.child});

  final Widget child;

  @override
  State<KitBidiTap> createState() => _KitBidiTapState();
}

class _KitBidiTapState extends State<KitBidiTap> {
  Offset? _down;
  Duration? _downAt;

  EditableTextState? _editable() {
    EditableTextState? found;
    void visit(Element e) {
      if (found != null) return;
      if (e is StatefulElement && e.state is EditableTextState) {
        found = e.state as EditableTextState;
        return;
      }
      e.visitChildren(visit);
    }

    context.visitChildElements(visit);
    return found;
  }

  void _fix(Offset global) {
    if (!mounted) return;
    final st = _editable();
    if (st == null) return;
    final c = st.widget.controller;
    final sel = c.selection;
    if (c.text.isEmpty || !sel.isValid || !sel.isCollapsed) return;
    final re = st.renderEditable;
    final line = re.getLineAtOffset(sel.base);
    if (line.isCollapsed) return;
    final boxes = re.getBoxesForSelection(TextSelection(baseOffset: line.start, extentOffset: line.end));
    if (boxes.isEmpty) return;
    var left = double.infinity, right = -double.infinity;
    for (final b in boxes) {
      if (b.left < left) left = b.left;
      if (b.right > right) right = b.right;
    }
    final x = re.globalToLocal(global).dx;
    final rtl = st.widget.textDirection != TextDirection.ltr;
    int? to;
    if (x < left) to = rtl ? line.end : line.start;
    if (x > right) to = rtl ? line.start : line.end;
    if (to == null) return;
    // A wrapped line's end is also the next line's start: stay on this one.
    var end = to;
    if (end == line.end && end > line.start && end <= c.text.length && c.text.codeUnitAt(end - 1) == 0x0A) end--;
    c.selection = TextSelection.collapsed(offset: end, affinity: end == line.end ? TextAffinity.upstream : TextAffinity.downstream);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (e) {
        _down = e.position;
        _downAt = e.timeStamp;
      },
      onPointerUp: (e) {
        final down = _down, at = _downAt;
        if (down == null || at == null) return;
        if ((e.position - down).distance > kTouchSlop || e.timeStamp - at > kLongPressTimeout) return;
        // After the field has placed its caret for this tap.
        final where = e.position;
        WidgetsBinding.instance.addPostFrameCallback((_) => _fix(where));
        WidgetsBinding.instance.scheduleFrame();
      },
      child: widget.child,
    );
  }
}

class KitTextController extends TextEditingController {
  KitTextController({super.text});

  /// Called after [toggle] changes the text: changing [value] from code
  /// doesn't call the field's onChanged, so the block would never get it.
  VoidCallback? onEdited;

  /// Persian and English in one line: right after an English letter or a
  /// digit the caret sticks to that character (upstream), so it shows where
  /// the next letter goes and backspace takes the one beside it.
  ///
  /// Bold and highlight marks (`**`, `==`) are never seen, as in other note
  /// apps: backspace beside one takes the letter past it, not the mark, and
  /// the caret never rests between a mark's two characters.
  @override
  set value(TextEditingValue newValue) {
    final old = super.value;
    super.value = stickyCaret(_wholeMedia(old, _offMarks(_keepMarks(old, newValue))));
  }

  /// Where the voices and photos sit in [t].
  static List<({int start, int end, InlineMedia media})> mediaIn(String t) => [
        if (t.contains('[['))
          for (final p in inlineParts(t))
            if (p.media != null) (start: p.start, end: p.end, media: p.media!),
      ];

  /// A voice or photo is one piece: a backspace beside it takes all of it,
  /// and a caret put inside it (a tap on it) selects it.
  static TextEditingValue _wholeMedia(TextEditingValue old, TextEditingValue v) {
    if (!v.text.contains('[[') && !old.text.contains('[[')) return v;
    if (v.text.length == old.text.length - 1) {
      var i = 0;
      while (i < v.text.length && old.text.codeUnitAt(i) == v.text.codeUnitAt(i)) {
        i++;
      }
      if (old.text.substring(0, i) + old.text.substring(i + 1) == v.text) {
        for (final m in mediaIn(old.text)) {
          if (i >= m.start && i < m.end) {
            return TextEditingValue(text: old.text.replaceRange(m.start, m.end, ''), selection: TextSelection.collapsed(offset: m.start));
          }
        }
      }
    }
    final s = v.selection;
    if (!s.isValid) return v;
    final media = mediaIn(v.text);
    if (media.isEmpty) return v;
    if (s.isCollapsed) {
      for (final m in media) {
        if (s.baseOffset > m.start && s.baseOffset < m.end) {
          return v.copyWith(selection: TextSelection(baseOffset: m.start, extentOffset: m.end));
        }
      }
      return v;
    }
    var start = s.start, end = s.end;
    for (final m in media) {
      if (start > m.start && start < m.end) start = m.start;
      if (end > m.start && end < m.end) end = m.end;
    }
    if (start == s.start && end == s.end) return v;
    return v.copyWith(selection: TextSelection(baseOffset: start, extentOffset: end));
  }

  /// The voice or photo that is selected now, if any.
  ({TextRange range, InlineMedia media})? get selectedMedia {
    final s = selection;
    if (!s.isValid || s.isCollapsed) return null;
    for (final m in mediaIn(text)) {
      if (m.start == s.start && m.end == s.end) return (range: TextRange(start: m.start, end: m.end), media: m.media);
    }
    return null;
  }

  /// Puts a voice or photo at the caret, apart from the words around it.
  void putMedia(InlineMedia media) {
    final s = selection.isValid ? selection : TextSelection.collapsed(offset: text.length);
    final before = text.substring(0, s.start), after = text.substring(s.end);
    final padBefore = before.isNotEmpty && !before.endsWith(' ') && !before.endsWith('\n') ? ' ' : '';
    final padAfter = after.isNotEmpty && !after.startsWith(' ') && !after.startsWith('\n') ? ' ' : '';
    final put = '$padBefore${media.token}$padAfter';
    super.value = TextEditingValue(text: '$before$put$after', selection: TextSelection.collapsed(offset: s.start + put.length - padAfter.length));
    onEdited?.call();
  }

  /// Changes the voice or photo at [range] ([media] null: takes it out).
  void setMedia(TextRange range, InlineMedia? media) {
    final token = media?.token ?? '';
    super.value = TextEditingValue(
      text: text.replaceRange(range.start, range.end, token),
      selection: media == null
          ? TextSelection.collapsed(offset: range.start)
          : TextSelection(baseOffset: range.start, extentOffset: range.start + token.length),
    );
    onEdited?.call();
  }

  static final _spans = RegExp(r'(\*\*)(.*?)(\*\*)|(==)(.*?)(==)|(?<!\\)\$[^$\n]+?(?<!\\)\$');

  /// Where the bold and highlight marks sit in [t].
  static List<TextRange> marksIn(String t) => [
        for (final m in _spans.allMatches(t))
          if (m.group(1) != null || m.group(4) != null) ...[
            TextRange(start: m.start, end: m.start + 2),
            TextRange(start: m.end - 2, end: m.end),
          ],
      ];

  /// One character deleted from inside a mark: delete the letter past the
  /// mark instead, and drop the pair when nothing is left between it.
  static TextEditingValue _keepMarks(TextEditingValue old, TextEditingValue v) {
    final o = old.selection;
    if (v.text.length != old.text.length - 1 || !o.isValid || !o.isCollapsed) return v;
    var i = 0;
    while (i < v.text.length && old.text.codeUnitAt(i) == v.text.codeUnitAt(i)) {
      i++;
    }
    if (old.text.substring(0, i) + old.text.substring(i + 1) != v.text) return v;
    final marks = marksIn(old.text);
    TextRange? markAt(int p) {
      for (final r in marks) {
        if (p >= r.start && p < r.end) return r;
      }
      return null;
    }

    final hit = markAt(i);
    final back = o.baseOffset > i;
    var j = i;
    if (hit != null) {
      j = back ? hit.start - 1 : hit.end;
      while (true) {
        if (j < 0 || j >= old.text.length) return old; // only marks that way
        final m = markAt(j);
        if (m == null) break;
        j = back ? m.start - 1 : m.end;
      }
    }
    var text = old.text.replaceRange(j, j + 1, '');
    var caret = back ? j : o.baseOffset;
    if (hit == null && !text.contains('****') && !text.contains('====')) return v;
    // The last letter of a bold or highlighted span: the empty pair goes too.
    if (j >= 2 && j + 2 <= text.length) {
      final pair = text.substring(j - 2, j + 2);
      if (pair == '****' || pair == '====') {
        text = text.replaceRange(j - 2, j + 2, '');
        caret = j - 2;
      } else if (hit == null) {
        return v;
      }
    } else if (hit == null) {
      return v;
    }
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: caret));
  }

  /// A caret or selection end between a mark's two characters moves out to
  /// the side of the marked text.
  static TextEditingValue _offMarks(TextEditingValue v) {
    final s = v.selection;
    if (!s.isValid) return v;
    final marks = marksIn(v.text);
    if (marks.isEmpty) return v;
    var opening = true;
    int fix(int p) {
      opening = true;
      for (final r in marks) {
        if (p > r.start && p < r.end) return opening ? r.end : r.start;
        opening = !opening;
      }
      return p;
    }

    final b = fix(s.baseOffset), e = fix(s.extentOffset);
    if (b == s.baseOffset && e == s.extentOffset) return v;
    return v.copyWith(selection: s.copyWith(baseOffset: b, extentOffset: e));
  }

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    final base = style ?? Kit.style();
    final hidden = base.copyWith(color: const Color(0x00000000), fontSize: 0.01, letterSpacing: 0);
    final media = mediaIn(text);
    if (media.isEmpty) return TextSpan(style: base, children: _markSpans(text, 0, base));
    // A voice or photo shows as itself: the voice chip, a small thumbnail or
    // the whole picture (a widget counts as one character); the rest of the
    // token takes no room.
    final sel = selection;
    final children = <InlineSpan>[];
    var at = 0;
    for (final m in media) {
      if (m.start > at) children.addAll(_markSpans(text.substring(at, m.start), at, base));
      final token = text.substring(m.start, m.end);
      final picked = sel.isValid && sel.start <= m.start && sel.end >= m.end && !sel.isCollapsed;
      // The widget stands for the label's first letter, so a tap on it lands
      // inside the token and selects it.
      children
        ..add(TextSpan(text: token.substring(0, 2), style: hidden))
        ..add(WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          // Taps fall through to the field, which selects the whole token.
          child: IgnorePointer(child: InlineMediaInField(media: m.media, selected: picked)),
        ))
        ..add(TextSpan(text: token.substring(3), style: hidden));
      at = m.end;
    }
    if (at < text.length) children.addAll(_markSpans(text.substring(at), at, base));
    return TextSpan(style: base, children: children);
  }

  /// [part] (from [offset] in the text) with its marks and formulas drawn.
  List<InlineSpan> _markSpans(String part, int offset, TextStyle base) {
    final shown = base.copyWith(color: base.color?.withValues(alpha: 0.25), fontSize: (base.fontSize ?? 15) * 0.8);
    // Kept in the text (the caret steps over them) but takes no room.
    final hidden = base.copyWith(color: const Color(0x00000000), fontSize: 0.01, letterSpacing: 0);
    final caret = selection;
    final text = part;
    final children = <InlineSpan>[];
    var at = 0;
    for (final m in _spans.allMatches(text)) {
      if (m.start > at) children.add(TextSpan(text: text.substring(at, m.start), style: base));
      if (m.group(1) == null && m.group(4) == null) {
        // A formula: its TeX stays out of sight unless the caret is in it;
        // the typeset one shows under the field.
        final here = caret.isValid && caret.start <= m.end + offset && caret.end >= m.start + offset;
        children.add(TextSpan(text: m[0], style: here ? shown : hidden));
        at = m.end;
        continue;
      }
      // Never seen, even with the caret inside: the bold or the yellow is
      // the only sign, as in other note apps.
      final faint = hidden;
      if (m.group(1) != null) {
        children
          ..add(TextSpan(text: m.group(1), style: faint))
          ..add(TextSpan(text: m.group(2), style: base.copyWith(fontVariations: AppFonts.fontVariations(900))))
          ..add(TextSpan(text: m.group(3), style: faint));
      } else {
        children
          ..add(TextSpan(text: m.group(4), style: faint))
          ..add(TextSpan(text: m.group(5), style: base.copyWith(color: Kit.onHighlight(base.color), background: Paint()..color = Kit.highlight)))
          ..add(TextSpan(text: m.group(6), style: faint));
      }
      at = m.end;
    }
    if (at < text.length) children.add(TextSpan(text: text.substring(at), style: base));
    return children;
  }

  static final _formula = RegExp(r'(?<!\\)\$([^$\n]+?)(?<!\\)\$');

  /// The formula ($…$) the caret is in or touches, if any.
  TextRange? formulaAt([int? offset]) {
    final at = offset ?? (selection.isValid ? selection.baseOffset : text.length);
    for (final m in _formula.allMatches(text)) {
      if (at >= m.start && at <= m.end) return TextRange(start: m.start, end: m.end);
    }
    return null;
  }

  /// The TeX of the formula at [range].
  String texAt(TextRange range) => text.substring(range.start + 1, range.end - 1);

  /// Puts [tex] in the text as a formula: in place of [replace], else at the
  /// caret (a space keeps it apart from the word before).
  void putFormula(String tex, {TextRange? replace}) {
    final mark = '\$$tex\$';
    final s = selection.isValid ? selection : TextSelection.collapsed(offset: text.length);
    final from = replace?.start ?? s.start, to = replace?.end ?? s.end;
    final before = text.substring(0, from), after = text.substring(to);
    final padBefore = before.isNotEmpty && !before.endsWith(' ') && !before.endsWith('\n') ? ' ' : '';
    final padAfter = after.isNotEmpty && !after.startsWith(' ') && !after.startsWith('\n') ? ' ' : '';
    final put = '$padBefore$mark$padAfter';
    value = TextEditingValue(text: '$before$put$after', selection: TextSelection.collapsed(offset: from + put.length - padAfter.length));
    onEdited?.call();
  }

  /// Takes the formula at [range] out of the text.
  void removeFormula(TextRange range) {
    value = TextEditingValue(text: text.replaceRange(range.start, range.end, ''), selection: TextSelection.collapsed(offset: range.start));
    onEdited?.call();
  }

  /// Wraps the selection in [mark] (or removes it when already wrapped).
  /// With nothing selected it takes the word at the caret; between words it
  /// opens an empty pair and puts the caret inside, ready to type.
  void toggle(String mark) {
    var s = selection;
    if (!s.isValid) return;
    if (s.isCollapsed) {
      final word = wordAt(text, s.baseOffset);
      if (word == null) {
        value = TextEditingValue(
          text: '${s.textBefore(text)}$mark$mark${s.textAfter(text)}',
          selection: TextSelection.collapsed(offset: s.baseOffset + mark.length),
        );
        onEdited?.call();
        return;
      }
      s = TextSelection(baseOffset: word.start, extentOffset: word.end);
    }
    final picked = s.textInside(text);
    final before = s.textBefore(text), after = s.textAfter(text);
    if (before.endsWith(mark) && after.startsWith(mark)) {
      value = TextEditingValue(
        text: before.substring(0, before.length - mark.length) + picked + after.substring(mark.length),
        selection: TextSelection(baseOffset: s.start - mark.length, extentOffset: s.end - mark.length),
      );
    } else {
      value = TextEditingValue(
        text: '$before$mark$picked$mark$after',
        selection: TextSelection(baseOffset: s.start + mark.length, extentOffset: s.end + mark.length),
      );
    }
    onEdited?.call();
  }
}

/// The word around [offset] in [text] (letters, digits and ZWNJ), or null
/// when the caret is between words. Marks count as edges, so a bold word is
/// found without its stars.
TextRange? wordAt(String text, int offset) {
  final edge = RegExp(r'[\s.,،؛:!?؟«»()\[\]*=]');
  bool isWord(int i) => i >= 0 && i < text.length && !edge.hasMatch(text[i]);
  var start = offset, end = offset;
  while (isWord(start - 1)) {
    start--;
  }
  while (isWord(end)) {
    end++;
  }
  return start == end ? null : TextRange(start: start, end: end);
}

/// The small rounded label on boxes («تعریف», «نکته» …).
class KitLabel extends StatelessWidget {
  const KitLabel(this.text, {super.key, this.fill = AppColors.whiteSec, this.tone, this.icon});

  final String text;
  final Color fill;

  /// The pastel that colours the label at night; [fill] when null.
  final Color? tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final tone = this.tone ?? fill, ink = Kit.onFill(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
      decoration: BoxDecoration(color: ThemeColor.isDark ? Kit.chipFill(tone) : fill, borderRadius: BorderRadius.circular(100), border: Border.all(color: Kit.outline, width: 1.5)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 15, color: ink), const SizedBox(width: 4)],
        Text(text, style: Kit.style(size: 13, weight: 900, color: ink, height: 1.7)),
      ]),
    );
  }
}

/// A heading with its pastel brush stroke behind it.
class KitHeading extends StatelessWidget {
  const KitHeading({super.key, required this.child, required this.index});

  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: CustomPaint(
        painter: _BrushPainter(Kit.brushes[index % Kit.brushes.length]),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2), child: child),
      ),
    );
  }
}

class _BrushPainter extends CustomPainter {
  _BrushPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final top = h * 0.3, bottom = h * 0.92;
    final path = Path()
      ..moveTo(w * 0.02, top + 2)
      ..cubicTo(w * 0.2, top - 3, w * 0.46, top + 1, w * 0.66, top - 2)
      ..cubicTo(w * 0.86, top - 3, w * 0.95, top - 1, w * 0.985, top + 3)
      ..lineTo(w * 0.97, bottom)
      ..cubicTo(w * 0.76, bottom + 4, w * 0.52, bottom, w * 0.3, bottom + 3)
      ..cubicTo(w * 0.12, bottom + 2, w * 0.05, bottom + 2, w * 0.03, bottom - 1)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_BrushPainter old) => old.color != color;
}

/// The title with the pink squiggle under it.
class KitTitle extends StatelessWidget {
  const KitTitle({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      child,
      const SizedBox(height: 4),
      Align(alignment: AlignmentDirectional.centerStart, child: CustomPaint(size: const Size(120, 12), painter: _SquigglePainter())),
    ]);
  }
}

class _SquigglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Kit.pinkInk
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final path = Path()..moveTo(2, 7);
    for (var x = 2.0; x < size.width - 8; x += 16) {
      path.quadraticBezierTo(x + 4, 1, x + 8, 7);
      path.quadraticBezierTo(x + 12, 13, x + 16, 7);
    }
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_SquigglePainter old) => false;
}

/// A sticky-note box: the frame for definition, tip, trap, formula, summary.
class KitBox extends StatelessWidget {
  const KitBox({super.key, required this.child, this.color = Kit.box, this.label, this.labelFill = AppColors.whiteSec, this.labelIcon, this.stripe = false});

  final Widget child;
  final Color color;
  final String? label;
  final Color labelFill;
  final IconData? labelIcon;

  /// The formula box's pink margin line.
  final bool stripe;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(16), boxShadow: Kit.shadow),
      clipBehavior: Clip.antiAlias,
      child: Stack(children: [
        if (stripe) const PositionedDirectional(top: 0, bottom: 0, end: 22, child: SizedBox(width: 2, child: ColoredBox(color: ThemeColor(0xFFF0B3C4, 0xFF8A5470)))),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (label != null && label!.isNotEmpty) ...[
              Align(alignment: AlignmentDirectional.centerStart, child: KitLabel(label!, fill: labelFill, tone: identical(labelFill, AppColors.whiteSec) ? color : labelFill, icon: labelIcon)),
              const SizedBox(height: 6),
            ],
            child,
          ]),
        ),
      ]),
    );
  }
}

/// The numbered circle of a step.
class KitStepDot extends StatelessWidget {
  const KitStepDot(this.n, {super.key});

  final int n;

  static const fills = [Kit.peach, Kit.blue, Kit.mint, Kit.lilac];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: Kit.chipFill(fills[(n - 1) % 4]), shape: BoxShape.circle, border: Border.all(color: Kit.outline, width: 1.5)),
      child: NText(faNum(n), size: 13, weight: 900, color: Kit.onFill(fills[(n - 1) % 4]), align: TextAlign.center, maxLines: 1),
    );
  }
}

/// The coloured bullet of a list item.
class KitBullet extends StatelessWidget {
  const KitBullet(this.i, {super.key});

  final int i;

  @override
  Widget build(BuildContext context) {
    const fills = [Kit.pink, Kit.blue, Kit.mint];
    return Container(
      width: 12,
      height: 12,
      margin: const EdgeInsets.only(top: 11),
      decoration: BoxDecoration(color: ThemeColor.isDark ? Kit.onFill(fills[i % 3]) : fills[i % 3], shape: BoxShape.circle, border: Border.all(color: Kit.outline, width: 1.3)),
    );
  }
}

/// The ticked box of a summary line.
class KitTick extends StatelessWidget {
  const KitTick({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 20,
      margin: const EdgeInsets.only(top: 7),
      decoration: BoxDecoration(color: Kit.chipFill(Kit.mint), borderRadius: BorderRadius.circular(5), border: Border.all(color: Kit.outline, width: 1.3)),
      child: const Icon(Icons.check_rounded, size: 15, color: Kit.mintInk),
    );
  }
}

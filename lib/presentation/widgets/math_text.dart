import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_math_fork/ast.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_math_fork/tex.dart';
// BuildResult is what a custom node returns; the package hides it from ast.dart.
// ignore: implementation_imports
import 'package:flutter_math_fork/src/ast/syntax_tree.dart' show BuildResult;
import 'package:simo_learn/utils/fonts.dart';

/// Text with formulas typeset the way a textbook prints them.
///
/// Note content marks a formula with dollar signs, and the formula itself is
/// TeX: «سرعت $v = \frac{\Delta x}{\Delta t}$ است». Each formula is drawn by
/// flutter_math (KaTeX fonts and layout: stacked fractions, roots, vector
/// arrows, real subscripts), left to right inside the Persian sentence, with
/// Persian digits in the app's own font, as Iranian textbooks print them.
/// `\$` is a literal dollar sign. A formula that does not parse is shown as
/// its plain text, so a typo never hides a question.
///
/// The sentence is laid out by [_MathFlow], not by a Text with WidgetSpans:
/// Flutter places WidgetSpans of a right-to-left paragraph in visual order, so
/// with two formulas in one line they trade places. Words flow right to left,
/// each formula is one left-to-right block on the text baseline, and a formula
/// too long for a line breaks only between its top-level parts (after `=`,
/// `+`, …), never inside a fraction.
class MathText extends StatelessWidget {
  const MathText(
    this.text, {
    super.key,
    required this.style,
    this.textAlign = TextAlign.right,
    this.maxLines,
    this.overflow = TextOverflow.visible,
  });

  final String text;
  final TextStyle style;
  final TextAlign textAlign;
  final int? maxLines;
  final TextOverflow overflow;

  /// True when [text] holds at least one complete $…$ formula.
  static bool hasMath(String text) => splitMath(text).any((p) => p.math);

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    var space = false, newline = false, group = 0;
    void add(Widget w, {int group = 0, _Role role = _Role.word, double gap = 0}) {
      children.add(_FlowItem(group: group, role: role, gapBefore: gap, spaceBefore: space, newlineBefore: newline, child: w));
      space = false;
      newline = false;
    }

    Widget word(String w, {TextDirection dir = TextDirection.rtl}) =>
        Text(w, style: style, textDirection: dir, softWrap: false, maxLines: 1, textScaler: TextScaler.noScaling);

    for (final part in splitMath(text)) {
      if (!part.math) {
        for (final m in RegExp(r'\n|[ \t]+|[^ \t\n]+').allMatches(part.text)) {
          final t = m[0]!;
          if (t == '\n') {
            newline = true;
          } else if (t.trim().isEmpty) {
            space = true;
          } else {
            add(word(_faDigits(t)));
          }
        }
        continue;
      }
      group++;
      final parsed = parseMath(part.text);
      if (parsed == null) {
        // Not TeX we can draw: show it as plain text, left to right.
        add(word(_faDigits(part.text), dir: TextDirection.ltr));
        continue;
      }
      final size = (style.fontSize ?? 14) * 1.08;
      final mathStyle = TextStyle(fontSize: size, color: style.color);
      final whole = Math(ast: parsed, mathStyle: MathStyle.text, textStyle: mathStyle, textScaleFactor: 1);
      add(Directionality(textDirection: TextDirection.ltr, child: whole), group: group, role: _Role.whole);
      // The same formula in pieces, used only when it is too long for a line.
      // A piece ends with its = or +; TeX's space after that sign is lost in
      // the split, so it comes back as a gap (thick after a relation, medium
      // after an operator).
      // (A second parse: flutter_math caches built widgets on the tree nodes,
      // so the whole formula and its pieces must not share nodes.)
      try {
        final broken = Math(ast: parseMath(part.text), mathStyle: MathStyle.text, textStyle: mathStyle, textScaleFactor: 1).texBreak();
        for (var i = 0; i < broken.parts.length; i++) {
          final gap = i == 0 ? 0.0 : size * (broken.penalties[i - 1] <= 500 ? 5 : 4) / 18;
          add(Directionality(textDirection: TextDirection.ltr, child: broken.parts[i]), group: group, role: _Role.part, gap: gap);
        }
      } catch (_) {
        // Unbreakable: the whole formula is all there is.
      }
    }
    final painter = TextPainter(text: TextSpan(text: ' ', style: style), textDirection: TextDirection.rtl)..layout();
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: _MathFlow(
        spaceWidth: painter.width,
        lineHeight: painter.height,
        textAlign: textAlign,
        maxLines: maxLines,
        children: children,
      ),
    );
  }
}

/// What a child of [_MathFlow] is: a word, a whole formula, or one piece of a
/// formula (pieces replace the whole one when it does not fit a line).
enum _Role { word, whole, part }

/// One child of [_MathFlow]: a word (group 0) or a part of formula [group].
class _FlowItem extends ParentDataWidget<_FlowData> {
  const _FlowItem({
    required this.group,
    required this.role,
    required this.gapBefore,
    required this.spaceBefore,
    required this.newlineBefore,
    required super.child,
  });

  final int group;
  final _Role role;
  final double gapBefore;
  final bool spaceBefore;
  final bool newlineBefore;

  @override
  void applyParentData(RenderObject renderObject) {
    final d = renderObject.parentData! as _FlowData;
    if (d.group != group || d.role != role || d.gapBefore != gapBefore || d.spaceBefore != spaceBefore || d.newlineBefore != newlineBefore) {
      d
        ..group = group
        ..role = role
        ..gapBefore = gapBefore
        ..spaceBefore = spaceBefore
        ..newlineBefore = newlineBefore;
      renderObject.parent?.markNeedsLayout();
    }
  }

  @override
  Type get debugTypicalAncestorWidgetClass => _MathFlow;
}

class _FlowData extends ContainerBoxParentData<RenderBox> {
  int group = 0;
  _Role role = _Role.word;
  double gapBefore = 0;
  bool spaceBefore = false;
  bool newlineBefore = false;
  bool shown = true;
}

class _MathFlow extends MultiChildRenderObjectWidget {
  const _MathFlow({required this.spaceWidth, required this.lineHeight, required this.textAlign, this.maxLines, required super.children});

  final double spaceWidth;
  final double lineHeight;
  final TextAlign textAlign;
  final int? maxLines;

  @override
  _RenderMathFlow createRenderObject(BuildContext context) =>
      _RenderMathFlow(spaceWidth: spaceWidth, lineHeight: lineHeight, textAlign: textAlign, maxLines: maxLines);

  @override
  void updateRenderObject(BuildContext context, _RenderMathFlow renderObject) {
    renderObject
      ..spaceWidth = spaceWidth
      ..lineHeight = lineHeight
      ..textAlign = textAlign
      ..maxLines = maxLines;
  }
}

/// Size and baseline of a child, from a real or a dry layout.
typedef _Measure = (Size, double) Function(RenderBox child);

class _Placed {
  _Placed(this.child, this.size, this.baseline);
  final RenderBox child;
  final Size size;
  final double baseline;
  Offset offset = Offset.zero;
}

class _RenderMathFlow extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _FlowData>, RenderBoxContainerDefaultsMixin<RenderBox, _FlowData> {
  _RenderMathFlow({required double spaceWidth, required double lineHeight, required TextAlign textAlign, int? maxLines})
      : _spaceWidth = spaceWidth,
        _lineHeight = lineHeight,
        _textAlign = textAlign,
        _maxLines = maxLines;

  double _spaceWidth;
  set spaceWidth(double v) {
    if (v == _spaceWidth) return;
    _spaceWidth = v;
    markNeedsLayout();
  }

  double _lineHeight;
  set lineHeight(double v) {
    if (v == _lineHeight) return;
    _lineHeight = v;
    markNeedsLayout();
  }

  TextAlign _textAlign;
  set textAlign(TextAlign v) {
    if (v == _textAlign) return;
    _textAlign = v;
    markNeedsLayout();
  }

  int? _maxLines;
  set maxLines(int? v) {
    if (v == _maxLines) return;
    _maxLines = v;
    markNeedsLayout();
  }

  double _firstBaseline = 0;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FlowData) child.parentData = _FlowData();
  }

  List<RenderBox> get _kids {
    final out = <RenderBox>[];
    var c = firstChild;
    while (c != null) {
      out.add(c);
      c = childAfter(c);
    }
    return out;
  }

  /// Lays the children out in lines; returns the size, the first baseline and
  /// the children that are shown with their offsets.
  (Size, double, List<_Placed>) _flow(double maxWidth, _Measure measure) {
    final kids = _kids;
    final sizes = [for (final k in kids) measure(k)];
    _FlowData data(int i) => kids[i].parentData! as _FlowData;
    double w(int i) => sizes[i].$1.width;

    // Tokens: a word, or a formula (its whole child and its pieces).
    final tokens = <(int, List<int>)>[];
    for (var i = 0; i < kids.length; i++) {
      final d = data(i);
      if (d.role == _Role.part) {
        if (tokens.isNotEmpty && data(tokens.last.$1).group == d.group && d.group != 0) tokens.last.$2.add(i);
        continue;
      }
      tokens.add((i, <int>[]));
    }
    // Units never break inside: tokens glued together without a space.
    final units = <List<(int, List<int>)>>[];
    for (final t in tokens) {
      final d = data(t.$1);
      if (units.isEmpty || d.spaceBefore || d.newlineBefore) {
        units.add([t]);
      } else {
        units.last.add(t);
      }
    }

    final limit = maxWidth.isFinite ? maxWidth : double.infinity;
    // A line is a list of (child, space before it, gap before it).
    final lines = <List<(int, bool, double)>>[[]];
    var used = 0.0;
    void newLine() {
      if (lines.last.isNotEmpty) lines.add([]);
      used = 0;
    }

    for (final unit in units) {
      if (data(unit.first.$1).newlineBefore) newLine();
      final unitWidth = unit.fold(0.0, (s, t) => s + w(t.$1));
      final gap = lines.last.isEmpty ? 0.0 : _spaceWidth;
      if (used + gap + unitWidth > limit + 0.01 && unitWidth <= limit + 0.01) newLine();
      final fits = used + (lines.last.isEmpty ? 0.0 : _spaceWidth) + unitWidth <= limit + 0.01;
      for (var ti = 0; ti < unit.length; ti++) {
        final (i, parts) = unit[ti];
        final spaced = ti == 0 && lines.last.isNotEmpty;
        if (fits || parts.isEmpty || w(i) <= limit - used - (spaced ? _spaceWidth : 0) + 0.01) {
          if (!fits && lines.last.isNotEmpty && used + (spaced ? _spaceWidth : 0) + w(i) > limit + 0.01) newLine();
          final sp = ti == 0 && lines.last.isNotEmpty;
          lines.last.add((i, sp, 0));
          used += (sp ? _spaceWidth : 0) + w(i);
          continue;
        }
        // A formula longer than the room left: its pieces, wrapped between them.
        for (var pi = 0; pi < parts.length; pi++) {
          final p = parts[pi];
          final g = pi == 0 ? 0.0 : data(p).gapBefore;
          final sp = pi == 0 && ti == 0 && lines.last.isNotEmpty;
          final need = (lines.last.isEmpty ? 0.0 : (sp ? _spaceWidth : g)) + w(p);
          if (lines.last.isNotEmpty && used + need > limit + 0.01) newLine();
          final lead = lines.last.isEmpty ? 0.0 : (sp ? _spaceWidth : g);
          lines.last.add((p, sp && lines.last.isNotEmpty, sp ? 0 : (lines.last.isEmpty ? 0 : g)));
          used += lead + w(p);
        }
      }
    }

    final shown = _maxLines == null ? lines : lines.take(_maxLines!).toList();
    final boxWidth = limit.isFinite ? limit : null;
    final placed = <_Placed>[];
    var y = 0.0, maxUsed = 0.0, firstBaseline = 0.0;
    for (var li = 0; li < shown.length; li++) {
      final line = shown[li];
      var ascent = line.isEmpty ? _lineHeight * 0.75 : 0.0, descent = line.isEmpty ? _lineHeight * 0.25 : 0.0;
      for (final (i, _, _) in line) {
        final (size, base) = sizes[i];
        if (base > ascent) ascent = base;
        if (size.height - base > descent) descent = size.height - base;
      }
      // Right to left: words one after another; the pieces of one formula
      // form a block that runs left to right.
      final row = <_Placed>[];
      var x = 0.0;
      var j = 0;
      while (j < line.length) {
        final (i, sp, _) = line[j];
        if (sp) x -= _spaceWidth;
        var k = j;
        if (data(i).role == _Role.part) {
          while (k + 1 < line.length && data(line[k + 1].$1).role == _Role.part && data(line[k + 1].$1).group == data(i).group && !line[k + 1].$2) {
            k++;
          }
        }
        var blockWidth = 0.0;
        for (var b = j; b <= k; b++) {
          blockWidth += (b > j ? line[b].$3 : 0) + w(line[b].$1);
        }
        x -= blockWidth;
        var bx = x;
        for (var b = j; b <= k; b++) {
          final bi = line[b].$1;
          if (b > j) bx += line[b].$3;
          final (size, base) = sizes[bi];
          row.add(_Placed(kids[bi], size, base)..offset = Offset(bx, y + ascent - base));
          bx += size.width;
        }
        j = k + 1;
      }
      final lineWidth = -x;
      if (lineWidth > maxUsed) maxUsed = lineWidth;
      final free = (boxWidth ?? lineWidth) - lineWidth;
      final shift = lineWidth +
          switch (_textAlign) {
            TextAlign.center => free / 2,
            TextAlign.left || TextAlign.end => 0.0,
            _ => free,
          };
      for (final p in row) {
        p.offset = p.offset.translate(shift, 0);
      }
      placed.addAll(row);
      if (li == 0) firstBaseline = ascent;
      y += ascent + descent;
    }
    return (Size(boxWidth ?? maxUsed, y), firstBaseline, placed);
  }

  @override
  void performLayout() {
    final kids = _kids;
    for (final k in kids) {
      k.layout(const BoxConstraints(), parentUsesSize: true);
      (k.parentData! as _FlowData).shown = false;
    }
    final (s, base, placed) = _flow(constraints.maxWidth, (c) => (c.size, c.getDistanceToBaseline(TextBaseline.alphabetic) ?? c.size.height));
    for (final p in placed) {
      final d = p.child.parentData! as _FlowData;
      d
        ..offset = p.offset
        ..shown = true;
    }
    _firstBaseline = base;
    size = constraints.constrain(s);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final (s, _, _) = _flow(constraints.maxWidth, (c) {
      final size = c.getDryLayout(const BoxConstraints());
      return (size, c.getDryBaseline(const BoxConstraints(), TextBaseline.alphabetic) ?? size.height);
    });
    return constraints.constrain(s);
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _kids.fold(0.0, (m, c) => c.getMaxIntrinsicWidth(double.infinity) > m ? c.getMaxIntrinsicWidth(double.infinity) : m);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _kids.fold(0.0, (w, c) => w + c.getMaxIntrinsicWidth(double.infinity) + _spaceWidth);

  @override
  double computeMinIntrinsicHeight(double width) => computeDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) => computeMinIntrinsicHeight(width);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) => _firstBaseline;

  @override
  void paint(PaintingContext context, Offset offset) {
    var c = firstChild;
    while (c != null) {
      final d = c.parentData! as _FlowData;
      if (d.shown) context.paintChild(c, d.offset + offset);
      c = d.nextSibling;
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => defaultHitTestChildren(result, position: position);
}

/// A piece of note text: plain words or the TeX inside one $…$.
class MathPart {
  const MathPart(this.text, this.math);
  final String text;
  final bool math;
}

/// Splits text at unescaped dollar signs, with the server's rules: a formula
/// ends at the next unescaped `$` on the same line; a lone `$` stays text.
List<MathPart> splitMath(String s) {
  if (!s.contains(r'$')) return [MathPart(s, false)];
  final out = <MathPart>[];
  final buf = StringBuffer();
  var i = 0;
  while (i < s.length) {
    final c = s[i];
    if (c == r'\' && i + 1 < s.length && s[i + 1] == r'$') {
      buf.write(r'$');
      i += 2;
      continue;
    }
    if (c != r'$') {
      buf.write(c);
      i++;
      continue;
    }
    var end = -1;
    for (var j = i + 1; j < s.length; j++) {
      if (s[j] == '\n') break;
      if (s[j] == r'$' && s[j - 1] != r'\') {
        end = j;
        break;
      }
    }
    if (end <= i + 1) {
      buf.write(c);
      i++;
      continue;
    }
    if (buf.isNotEmpty) {
      out.add(MathPart(buf.toString(), false));
      buf.clear();
    }
    out.add(MathPart(s.substring(i + 1, end).replaceAll(r'\$', r'$').trim(), true));
    i = end + 1;
  }
  if (buf.isNotEmpty) out.add(MathPart(buf.toString(), false));
  return out;
}

/// Parses TeX into a tree with Persian digits, or null when it is not valid.
SyntaxTree? parseMath(String tex) {
  try {
    // «2.5^2»: TeX puts the exponent on the 5 alone, which would split the
    // number; braces keep 2.5 one number (it prints the same).
    final src = tex.replaceAllMapped(RegExp(r'(?<![\\\w])(\d+\.\d+)'), (m) => '{${m[1]}}');
    final root = TexParser(src, const TexParserSettings(strict: Strict.ignore)).parse();
    return SyntaxTree(greenRoot: _persian(root) as EquationRowNode);
  } catch (_) {
    return null;
  }
}

const _fa = '۰۱۲۳۴۵۶۷۸۹';

String _faDigits(String s) => s.replaceAllMapped(RegExp('[0-9]'), (m) => _fa[m[0]!.codeUnitAt(0) - 48]);

bool _digit(GreenNode n) => n is SymbolNode && n.symbol.length == 1 && '0123456789'.contains(n.symbol);

/// Every run of digits (with a decimal point inside it) becomes one
/// [_FaNumberNode]: Persian digits and «٫» in the app font, as Iranian
/// textbooks print numbers inside formulas.
GreenNode _persian(GreenNode node) {
  if (node is EquationRowNode) {
    final kids = node.children;
    final out = <GreenNode>[];
    var changed = false;
    for (var i = 0; i < kids.length; i++) {
      if (_digit(kids[i])) {
        final run = StringBuffer();
        var j = i;
        while (j < kids.length) {
          final k = kids[j];
          if (_digit(k)) {
            run.write((k as SymbolNode).symbol);
          } else if (k is SymbolNode && k.symbol == '.' && j + 1 < kids.length && _digit(kids[j + 1]) && run.isNotEmpty) {
            run.write('.');
          } else {
            break;
          }
          j++;
        }
        out.add(_FaNumberNode(run.toString(), (kids[i] as SymbolNode).mode));
        changed = true;
        i = j - 1;
        continue;
      }
      final next = _persian(kids[i]);
      if (!identical(next, kids[i])) changed = true;
      out.add(next);
    }
    return changed ? node.updateChildren(out) : node;
  }
  if (_digit(node)) {
    return _FaNumberNode((node as SymbolNode).symbol, node.mode);
  }
  final kids = node.children.toList();
  var changed = false;
  for (var i = 0; i < kids.length; i++) {
    final k = kids[i];
    if (k == null) continue;
    final next = _persian(k);
    if (!identical(next, k)) {
      kids[i] = next;
      changed = true;
    }
  }
  return changed ? node.updateChildren(kids) : node;
}

/// A number drawn in the app font (KaTeX fonts have no Persian digits).
class _FaNumberNode extends LeafNode {
  _FaNumberNode(String digits, this.mode) : text = _faDigits(digits).replaceAll('.', '٫');

  final String text;

  @override
  final Mode mode;

  @override
  AtomType get leftType => AtomType.ord;

  @override
  AtomType get rightType => AtomType.ord;

  @override
  bool shouldRebuildWidget(MathOptions oldOptions, MathOptions newOptions) =>
      oldOptions.color != newOptions.color || oldOptions.sizeMultiplier != newOptions.sizeMultiplier;

  @override
  BuildResult buildWidget(MathOptions options, List<BuildResult?> childBuildResults) => BuildResult(
        options: options,
        widget: Text(
          text,
          textDirection: TextDirection.ltr,
          softWrap: false,
          style: TextStyle(
            fontFamily: AppFonts.iranSansVar,
            fontVariations: AppFonts.fontVariations(500),
            fontSize: 1.0.cssEm.toLpUnder(options),
            height: 1.0,
            color: options.color,
          ),
        ),
      );
}


/// Text for searching and short previews: every $…$ formula as plain Unicode
/// (the server's TeXToPlain, in short), so no TeX command ever shows up.
String plainMath(String text) {
  if (!text.contains(r'$')) return text;
  final b = StringBuffer();
  for (final p in splitMath(text)) {
    b.write(p.math ? _texPlain(p.text) : p.text);
  }
  return b.toString();
}

const _texSymbols = {
  'times': '×', 'cdot': '×', 'approx': '≈', 'simeq': '≈', 'pi': 'π', 'Delta': 'Δ', 'le': '≤', 'leq': '≤', 'ge': '≥',
  'geq': '≥', 'ne': '≠', 'pm': '±', 'circ': '°', 'infty': '∞', 'to': '→', 'theta': 'θ', 'alpha': 'α', 'omega': 'ω',
  'ell': 'ℓ', 'quad': ' ', 'Vert': '‖', 'sin': 'sin', 'cos': 'cos', 'tan': 'tan', ',': ' ', ';': ' ', ' ': ' ',
};
const _sup = {'0': '⁰', '1': '¹', '2': '²', '3': '³', '4': '⁴', '5': '⁵', '6': '⁶', '7': '⁷', '8': '⁸', '9': '⁹', '-': '⁻', '+': '⁺'};
const _sub = {'0': '₀', '1': '₁', '2': '₂', '3': '₃', '4': '₄', '5': '₅', '6': '₆', '7': '₇', '8': '₈', '9': '₉'};

String _texPlain(String tex) {
  final s = tex;
  final out = StringBuffer();
  String arg(int i, void Function(int) next) {
    while (i < s.length && s[i] == ' ') {
      i++;
    }
    if (i >= s.length) {
      next(i);
      return '';
    }
    if (s[i] == '{') {
      var depth = 0;
      for (var j = i; j < s.length; j++) {
        if (s[j] == '{') depth++;
        if (s[j] == '}') {
          depth--;
          if (depth == 0) {
            next(j + 1);
            return s.substring(i + 1, j);
          }
        }
      }
    }
    if (s[i] == r'\') {
      final m = RegExp(r'\\[A-Za-z]+').matchAsPrefix(s, i);
      if (m != null) {
        next(m.end);
        return m[0]!;
      }
    }
    next(i + 1);
    return s[i];
  }

  var i = 0;
  while (i < s.length) {
    final c = s[i];
    if (c == r'\') {
      final m = RegExp(r'\\([A-Za-z]+|.)', dotAll: true).matchAsPrefix(s, i)!;
      final name = m[1]!;
      i = m.end;
      if (name == 'frac' || name == 'dfrac') {
        final a = _texPlain(arg(i, (n) => i = n));
        final d = _texPlain(arg(i, (n) => i = n));
        String wrap(String t) => t.length > 1 && !RegExp(r'^Δ?[\w.]+$').hasMatch(t) ? '($t)' : t;
        out.write(wrap(a));
        out.write('/');
        out.write(wrap(d));
      } else if (name == 'sqrt') {
        final a = _texPlain(arg(i, (n) => i = n));
        out.write(RegExp(r'^[\w.]+$').hasMatch(a) ? '√$a' : '√($a)');
      } else if (const {'mathrm', 'text', 'mathbf', 'vec', 'hat', 'bar', 'left', 'right'}.contains(name)) {
        if (name == 'left' || name == 'right') continue;
        final a = _texPlain(arg(i, (n) => i = n));
        out.write(name == 'hat' && a == 'i' ? 'î' : name == 'hat' && a == 'j' ? 'ĵ' : a);
      } else {
        out.write(_texSymbols[name] ?? (name.length == 1 ? '' : name));
      }
    } else if (c == '^' || c == '_') {
      final a = _texPlain(arg(i + 1, (n) => i = n));
      final table = c == '^' ? _sup : _sub;
      if (a.isNotEmpty && a.split('').every(table.containsKey)) {
        out.write(a.split('').map((x) => table[x]).join());
      } else if (c == '^' && a == '°') {
        out.write('°');
      } else {
        out.write('$c$a');
      }
    } else if (c == '{' || c == '}') {
      i++;
    } else if (c == '-') {
      out.write('−');
      i++;
    } else {
      out.write(c);
      i++;
    }
  }
  return out.toString().replaceAll(RegExp(r'\s+'), ' ').replaceAllMapped(RegExp(r'Δ (?=[A-Za-z(|])'), (_) => 'Δ').trim();
}

/// [text] as inline spans for a Text.rich: words as they are (digits in
/// Persian), each $…$ formula typeset as a left-to-right box on the line. For
/// places that already build their own spans (a card with a blank in it); a
/// plain sentence with formulas should use [MathText], which also breaks lines
/// between the parts of a long formula.
List<InlineSpan> mathSpans(String text, TextStyle style) {
  return [
    for (final part in splitMath(text))
      if (!part.math)
        TextSpan(text: _faDigits(part.text), style: style)
      else
        _formulaSpan(part.text, style),
  ];
}

InlineSpan _formulaSpan(String tex, TextStyle style) {
  final parsed = parseMath(tex);
  if (parsed == null) return TextSpan(text: _faDigits(tex), style: style);
  return WidgetSpan(
    alignment: PlaceholderAlignment.middle,
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Math(ast: parsed, mathStyle: MathStyle.text, textStyle: TextStyle(fontSize: (style.fontSize ?? 14) * 1.08, color: style.color), textScaleFactor: 1),
    ),
  );
}

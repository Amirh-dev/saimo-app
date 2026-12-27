import 'package:simo_learn/presentation/widgets/net_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simo_learn/features/notes/inline_media.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/features/notes/own_quiz.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/chat_format.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/voice_player.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/formula_sheet.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_inline.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/presentation/widgets/math_text.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';

/// The hint an empty block shows: one or two words, nothing more.
class OwnExamples {
  static const lead = 'متن';
  static String text(OwnBlockType t) => switch (t) {
        OwnBlockType.h2 => 'تیتر',
        OwnBlockType.p => 'متن',
        OwnBlockType.def => 'معنی',
        OwnBlockType.key => 'فرمول',
        OwnBlockType.tip => 'نکته',
        OwnBlockType.warn => 'دام تستی',
        _ => '',
      };
  static const term = 'واژه';
  static const keySub = 'توضیح کوتاه';
  static String item(OwnBlockType t, int i) => switch (t) {
        OwnBlockType.steps => 'قدم',
        _ => 'مورد',
      };
  static const colTitles = ['این', 'اون'];
  static const colTexts = ['توضیح', 'توضیح'];
  static const tableHead = ['ستون', 'ستون'];
}

/// One block of an own note, in the published-note look. In edit mode the
/// text is typed right where it shows.
class OwnBlockView extends StatefulWidget {
  const OwnBlockView({
    super.key,
    required this.block,
    required this.editing,
    this.headingIndex = 0,
    this.isLead = false,
    this.onChanged,
    this.onFieldFocus,
    this.onFieldBlur,
    this.onLeave,
    this.selected = false,
    this.onPaste,
    this.onShortcut,
    this.onSlash,
    this.onPickImage,
    this.onRecordVoice,
    this.onBackspaceEmpty,
    this.onNewBlockAfter,
    this.autofocus = false,
    this.quiz,
    this.onQuizTap,
    this.onQuizAnswer,
  });

  final OwnBlock block;
  final bool editing;
  final int headingIndex;

  /// The first text block, drawn as the note's lead line.
  final bool isLead;
  final VoidCallback? onChanged;

  /// A field got focus (or lost it, with null): the screen shows the text
  /// tools for it and marks the block selected.
  final void Function(KitTextController controller)? onFieldFocus;

  /// A field lost focus.
  final void Function(KitTextController controller)? onFieldBlur;

  /// Focus left the block altogether (not just moved from one of its fields
  /// to another): the time to update its cards.
  final VoidCallback? onLeave;

  /// The block being worked on: only then do its small tools (remove an
  /// item, add a row) show.
  final bool selected;

  /// Text with several lines was pasted into this block.
  final void Function(String text)? onPaste;

  /// «- » or «۱. » typed at the start of a text block.
  final void Function(OwnBlockType type)? onShortcut;

  /// An empty text block whose text starts with «/»: what comes after it
  /// (to filter the block types), or null once it doesn't.
  final void Function(String? query)? onSlash;
  final VoidCallback? onPickImage;

  /// A voice block without its recording yet: open the recorder.
  final VoidCallback? onRecordVoice;

  /// Backspace in a field while the whole block is still empty: the block
  /// should go, like an empty line does.
  final VoidCallback? onBackspaceEmpty;

  /// Enter asked for a new text block right after this one (twice at the
  /// end of a text, once in a heading, once in an empty last list item).
  final VoidCallback? onNewBlockAfter;

  /// A block just added: its first field opens with the keyboard.
  final bool autofocus;

  /// «خودت رو بسنج» is on: this block's covered parts and where each one is.
  final List<(QuizItem, QuizMark)>? quiz;

  /// A covered part was tapped open.
  final ValueChanged<String>? onQuizTap;

  /// The student said whether they remembered an opened part.
  final void Function(String id, bool remembered)? onQuizAnswer;

  @override
  State<OwnBlockView> createState() => OwnBlockViewState();
}

class OwnBlockViewState extends State<OwnBlockView> {
  final Map<String, KitTextController> _controllers = {};
  final Map<String, FocusNode> _nodes = {};

  OwnBlock get b => widget.block;

  /// The option tapped in a test block while reading.
  int? _chosen;

  bool _autofocusUsed = false;

  /// True for the first field built, once, when [OwnBlockView.autofocus] is set.
  bool _claimAutofocus() {
    if (!widget.autofocus || _autofocusUsed) return false;
    return _autofocusUsed = true;
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    for (final n in _nodes.values) {
      n.dispose();
    }
    super.dispose();
  }

  KitTextController _c(String key, String value) {
    final c = _controllers.putIfAbsent(key, () => KitTextController(text: value));
    if (c.text != value && !(_nodes[key]?.hasFocus ?? false)) c.text = value;
    return c;
  }

  /// Enter that starts a new text block: twice at the end of a text block,
  /// once in a heading (a heading is one line). The Enters are taken out.
  bool _enterForNewBlock(String key, KitTextController c, String v) {
    if (widget.onNewBlockAfter == null || key != 'text') return false;
    final atEnd = c.selection.isCollapsed && c.selection.baseOffset == v.length;
    final String kept;
    if (b.type == OwnBlockType.p && atEnd && v.endsWith('\n\n') && v.trim().isNotEmpty) {
      kept = v.substring(0, v.length - 2);
    } else if (b.type == OwnBlockType.h2 && v.contains('\n')) {
      kept = v.replaceAll('\n', '');
    } else {
      return false;
    }
    c.value = TextEditingValue(text: kept, selection: TextSelection.collapsed(offset: kept.length));
    b.text = kept;
    widget.onChanged?.call();
    widget.onNewBlockAfter!();
    return true;
  }

  /// The fields in the order they show (filled while building).
  final List<String> _order = [];

  /// Fields that are on screen now, in order.
  List<String> get _shownFields => [
        for (final k in _order)
          if (_nodes[k]?.context != null) k
      ];

  /// One of the block's fields has the keyboard.
  bool get hasFocus => _nodes.values.any((n) => n.hasFocus);

  /// Puts the cursor in the block's first field.
  void focusFirst() {
    final fields = _shownFields;
    if (fields.isNotEmpty) _focusAt(fields.first);
  }

  /// Puts the cursor at the end of the block's last field.
  void focusEnd() {
    final fields = _shownFields;
    if (fields.isNotEmpty) _focusAt(fields.last);
  }

  /// Focuses [key] with the cursor at [offset] (the end when null), once
  /// the next frame has built it.
  void _focusAt(String key, [int? offset]) {
    void go() {
      final c = _controllers[key], n = _nodes[key];
      if (c == null || n == null) return;
      c.selection = TextSelection.collapsed(offset: (offset ?? c.text.length).clamp(0, c.text.length));
      n.requestFocus();
    }

    if (_nodes[key]?.context != null && _controllers.containsKey(key)) {
      go();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) go();
      });
    }
  }

  /// Fields are kept by position: after a list changes, they all refill.
  void _refill(String prefix) {
    final old = [for (final k in _controllers.keys.where((k) => k.startsWith(prefix)).toList()) _controllers.remove(k)!];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final c in old) {
        c.dispose();
      }
    });
  }

  /// Takes item [i] out of a list or a test's options.
  void _dropItem(int i) {
    final right = b.answer;
    setState(() {
      b.items.removeAt(i);
      if (b.type == OwnBlockType.test && right != null) b.answer = right == i ? null : (right > i ? right - 1 : right);
    });
    _refill('item');
    widget.onChanged?.call();
  }

  bool get _isList => b.type == OwnBlockType.steps || b.type == OwnBlockType.ul || b.type == OwnBlockType.summary;

  /// Backspace with the cursor at the very start of field [key]:
  /// - a list item: an empty one goes (its text joins the one above when it
  ///   has some); test options keep at least two;
  /// - a table row left empty goes from its first cell;
  /// - an empty field moves the cursor to the end of the field before it;
  /// - the first field of a block that is all empty: the block goes
  ///   (never a picture or a voice: they'd be lost).
  KeyEventResult _key(String key, KeyEvent event) {
    if (event is KeyUpEvent || event.logicalKey != LogicalKeyboardKey.backspace || !widget.editing) return KeyEventResult.ignored;
    final c = _controllers[key];
    if (c == null || !c.selection.isCollapsed || c.selection.baseOffset > 0) return KeyEventResult.ignored;
    // Held down: it stops at the start, never runs on into other fields.
    if (event is KeyRepeatEvent) return c.text.isEmpty ? KeyEventResult.handled : KeyEventResult.ignored;
    final empty = c.text.isEmpty;
    final item = RegExp(r'^item(\d+)$').firstMatch(key);
    if (item != null) {
      final i = int.parse(item.group(1)!);
      final keep = b.type == OwnBlockType.test ? 2 : 1;
      if (empty && b.items.length > keep) {
        final fields = _shownFields;
        final at = fields.indexOf(key);
        final before = at > 0 ? fields[at - 1] : null;
        _dropItem(i);
        // The field before keeps its key (only later items shift down).
        before != null ? _focusAt(before) : _focusAt('item0', 0);
        return KeyEventResult.handled;
      }
      if (!empty && _isList && i > 0) {
        final before = b.items[i - 1];
        final text = c.text;
        _dropItem(i);
        b.items[i - 1] = before + text;
        _focusAt('item${i - 1}', before.length);
        return KeyEventResult.handled;
      }
    }
    if (!empty) return KeyEventResult.ignored;
    final cell = RegExp(r'^r(\d+):0$').firstMatch(key);
    if (cell != null && b.type == OwnBlockType.table) {
      final row = int.parse(cell.group(1)!);
      if (row > 1 && b.rows.length > 2 && b.rows[row].every((x) => x.trim().isEmpty)) {
        setState(() => b.rows.removeAt(row));
        _refill('r');
        widget.onChanged?.call();
        final cols = b.rows[row - 1].length;
        _focusAt('r${row - 1}:${cols - 1}');
        return KeyEventResult.handled;
      }
    }
    final fields = _shownFields;
    final at = fields.indexOf(key);
    if (at > 0) {
      _focusAt(fields[at - 1]);
      return KeyEventResult.handled;
    }
    if (b.isEmpty && widget.onBackspaceEmpty != null && b.type != OwnBlockType.figure && b.type != OwnBlockType.voice) {
      widget.onBackspaceEmpty!();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  FocusNode _n(String key) => _nodes.putIfAbsent(key, () {
        final node = FocusNode(onKeyEvent: (_, event) => _key(key, event));
        node.addListener(() {
          final c = _controllers[key];
          if (node.hasFocus) {
            if (c != null) widget.onFieldFocus?.call(c);
            return;
          }
          if (c != null) widget.onFieldBlur?.call(c);
          // Moving to another field of the same block isn't leaving it.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !_nodes.values.any((n) => n.hasFocus)) widget.onLeave?.call();
          });
        });
        return node;
      });

  /// Focuses a field (used after a new list item is added).
  void _focus(String key) => WidgetsBinding.instance.addPostFrameCallback((_) => _nodes[key]?.requestFocus());

  Widget _field(
    String key,
    String value,
    ValueChanged<String> set, {
    required TextStyle style,
    String hint = '',
    bool multi = true,
    TextAlign align = TextAlign.right,
    TextInputAction? action,
    VoidCallback? onSubmit,
    bool shortcuts = false,
  }) {
    final controller = _c(key, value);
    _order.add(key);
    controller.onEdited = () {
      set(controller.text);
      widget.onChanged?.call();
    };
    return KitBidiTap(
        // A selected voice or photo shows its own ring, not the text selection.
        child: ListenableBuilder(
            listenable: controller,
            builder: (context, field) => controller.selectedMedia == null
                ? field!
                : TextSelectionTheme(
                    data: TextSelectionTheme.of(context).copyWith(selectionColor: const Color(0x00000000), selectionHandleColor: const Color(0x00000000)),
                    child: field!,
                  ),
            child: TextField(
              controller: controller,
              // The usual strut keeps every line one text line tall; a photo
              // or voice inside needs its line to grow.
              strutStyle: hasInlineMedia(controller.text) ? StrutStyle.disabled : null,
              focusNode: _n(key),
              autofocus: _claimAutofocus(),
              style: style,
              textAlign: align,
              textDirection: TextDirection.rtl,
              // Everything wraps; single-line fields just end on «next».
              maxLines: null,
              minLines: 1,
              keyboardType: multi ? TextInputType.multiline : TextInputType.text,
              textInputAction: action ?? (multi ? TextInputAction.newline : TextInputAction.next),
              onSubmitted: onSubmit == null ? null : (_) => onSubmit(),
              cursorColor: AppColors.primary,
              // Selected text: bold and highlight sit above it, with copy and paste.
              contextMenuBuilder: (context, st) {
                final picked = !st.textEditingValue.selection.isCollapsed;
                void mark(String m) {
                  st.hideToolbar();
                  controller.toggle(m);
                }

                String? name(ContextMenuButtonItem i) => switch (i.type) {
                      ContextMenuButtonType.copy => 'کپی',
                      ContextMenuButtonType.cut => 'برش',
                      ContextMenuButtonType.paste => 'چسباندن',
                      ContextMenuButtonType.selectAll => 'همه',
                      _ => null,
                    };
                return kitSelectionMenu(context, st.contextMenuAnchors, [
                  if (picked) ...[
                    KitMenuButton(
                      key: const ValueKey('menu-bold'),
                      label: 'پررنگ',
                      onTap: () => mark('**'),
                      child: const NText('B', size: 16, weight: 900, color: Colors.white, maxLines: 1),
                    ),
                    KitMenuButton(
                      key: const ValueKey('menu-highlight'),
                      label: 'هایلایت',
                      onTap: () => mark('=='),
                      child: Container(width: 20, height: 14, decoration: BoxDecoration(color: Kit.yellowBrush, borderRadius: BorderRadius.circular(4))),
                    ),
                  ],
                  for (final i in st.contextMenuButtonItems)
                    if (name(i) case final label?) KitMenuButton.text(label, onTap: i.onPressed),
                ]);
              },
              // The line being typed stays above the tools bar on the keyboard.
              scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 110),
              inputFormatters: [
                _PasteSplitter((text) => widget.onPaste?.call(text)),
              ],
              decoration: InputDecoration(
                isDense: true,
                isCollapsed: true,
                border: InputBorder.none,
                // Only while empty: a hint keeps its height even under typed text.
                hintText: controller.text.isEmpty ? hint : null,
                hintMaxLines: 6,
                hintStyle: style.copyWith(color: Kit.ghost),
              ),
              onChanged: (v) {
                if (_enterForNewBlock(key, controller, v)) return;
                if (shortcuts && widget.onShortcut != null) {
                  if (v == '- ' || v == '-‌ ' || v == '• ') {
                    widget.onShortcut!(OwnBlockType.ul);
                    return;
                  }
                  if (RegExp(r'^[1۱][.)] $').hasMatch(v)) {
                    widget.onShortcut!(OwnBlockType.steps);
                    return;
                  }
                  if (v == '# ') {
                    widget.onShortcut!(OwnBlockType.h2);
                    return;
                  }
                }
                if (shortcuts && widget.onSlash != null) {
                  final slash = !v.contains('\n') && v.length <= 16 && (v.startsWith('/') || v.startsWith('／'));
                  widget.onSlash!(slash ? v.substring(1).trim() : null);
                }
                set(v);
                widget.onChanged?.call();
              },
            )));
  }

  /// Read mode, or a field while editing.
  Widget _text(String key, String value, ValueChanged<String> set,
      {required TextStyle style, String hint = '', TextAlign align = TextAlign.right, bool shortcuts = false}) {
    if (!widget.editing) {
      if (key == 'text' && _quizHas(QuizPart.trap)) return _QuizCover(onTap: () => _tapQuiz(QuizPart.trap));
      if (key == 'text' && b.type == OwnBlockType.key && _quizHas(QuizPart.formula)) {
        return _QuizCover(height: 48, onTap: () => _tapQuiz(QuizPart.formula));
      }
      if (key == 'text' && widget.quiz != null && !MathText.hasMath(value) && !hasInlineMedia(value)) {
        return Text.rich(TextSpan(children: _quizSpans(value, style)), textAlign: align, textDirection: TextDirection.rtl);
      }
      return _rich(value, style, align: align);
    }
    final field = _field(key, value, set, style: style, hint: hint, align: align, shortcuts: shortcuts);
    if (!MathText.hasMath(value)) return field;
    // The formulas typed so far, drawn; a tap opens the formula sheet on one.
    // A block that is only a formula has no field: the sheet is its editor.
    final only = RegExp(r'^\$[^$\n]+\$$').hasMatch(value.trim());
    final preview = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => editFormulaIn(context, _c(key, value), preferFirst: true),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: Kit.yellow.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(14)),
        child: _rich(value, style, align: align),
      ),
    );
    if (only) return preview;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [field, const SizedBox(height: 8), preview]);
  }

  /// Read-only text: marks drawn, and formulas typeset when there are any.
  Widget _rich(String value, TextStyle style, {TextAlign align = TextAlign.right}) {
    if (hasInlineMedia(value)) return InlineRich(value, style: style, align: align);
    if (MathText.hasMath(value)) {
      return MathText(value.replaceAll(RegExp(r'\*\*|=='), ''), style: style, textAlign: align);
    }
    return Text.rich(TextSpan(children: kitSpans(value, style)), textAlign: align, textDirection: TextDirection.rtl);
  }

  Widget _items({required Widget Function(int i) marker, TextStyle? style}) {
    final st = style ?? Kit.style();
    final items = b.items.isEmpty ? [''] : b.items;
    if (b.items.isEmpty) b.items = [''];
    final shown = widget.editing ? items : items.where((s) => s.trim().isNotEmpty).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < shown.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            marker(i),
            const SizedBox(width: 10),
            Expanded(
              child: widget.editing
                  ? _field(
                      'item$i',
                      shown[i],
                      (v) => b.items[i] = v,
                      style: st,
                      hint: OwnExamples.item(b.type, i),
                      multi: false,
                      action: TextInputAction.next,
                      onSubmit: () {
                        // Enter in an empty last item leaves the list.
                        if (i == b.items.length - 1 && i > 0 && b.items[i].trim().isEmpty && widget.onNewBlockAfter != null) {
                          _dropItem(i);
                          widget.onNewBlockAfter!();
                          return;
                        }
                        setState(() => b.items.insert(i + 1, ''));
                        widget.onChanged?.call();
                        _focus('item${i + 1}');
                      },
                    )
                  : _rich(shown[i], st),
            ),
            if (widget.editing && widget.selected && b.items.length > 1)
              Semantics(
                button: true,
                label: 'پاک کردن این مورد',
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    FocusManager.instance.primaryFocus?.unfocus();
                    _dropItem(i);
                  },
                  // A 44 point target around a small, quiet glyph.
                  child: const SizedBox(width: 40, height: 44, child: Icon(Icons.close_rounded, size: 17, color: Color(0xFF9A9AA3))),
                ),
              ),
          ]),
        ),
      if (widget.editing && widget.selected)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () {
              setState(() => b.items.add(''));
              widget.onChanged?.call();
              _focus('item${b.items.length - 1}');
            },
            icon: const Icon(Icons.add_rounded, size: 16, color: AppColors.gray),
            label: const NText('یکی دیگه', size: 12, weight: 700, color: AppColors.gray),
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    _order.clear();
    final quiz = widget.quiz;
    if (quiz == null || widget.editing || quiz.isEmpty) return _body();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _body(),
      for (final (item, mark) in quiz)
        if (mark == QuizMark.open)
          _QuizAsk(
            phrase: item.part == QuizPart.highlight ? item.phrase : null,
            onAnswer: (remembered) => widget.onQuizAnswer?.call(item.id, remembered),
          )
        else if (mark == QuizMark.forgot)
          _QuizForgot(phrase: item.part == QuizPart.highlight ? item.phrase : null),
    ]);
  }

  // ---------------------------------------------------------------- quiz

  /// The part of kind [part] of this block is still covered.
  bool _quizHas(QuizPart part) => widget.quiz?.any((q) => q.$1.part == part && q.$2 == QuizMark.hidden) ?? false;

  void _tapQuiz(QuizPart part) {
    final item = widget.quiz?.where((q) => q.$1.part == part).firstOrNull?.$1;
    if (item != null) widget.onQuizTap?.call(item.id);
  }

  /// [kitSpans], with the covered highlights drawn as covers of their size.
  List<InlineSpan> _quizSpans(String text, TextStyle base) {
    final marks = {
      for (final (item, mark) in widget.quiz!)
        if (item.part == QuizPart.highlight) item.index: (item, mark)
    };
    final out = <InlineSpan>[];
    final re = RegExp(r'\*\*(.+?)\*\*|==(.+?)==');
    var at = 0;
    var k = 0;
    for (final m in re.allMatches(text)) {
      if (m.start > at) out.add(TextSpan(text: text.substring(at, m.start), style: base));
      if (m.group(1) != null) {
        out.add(TextSpan(text: m.group(1), style: base.copyWith(fontVariations: AppFonts.fontVariations(900))));
      } else {
        final q = marks[k];
        if (q != null && q.$2 == QuizMark.hidden) {
          out.add(WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: _QuizWord(text: m.group(2)!, style: base, onTap: () => widget.onQuizTap?.call(q.$1.id)),
          ));
        } else {
          out.add(TextSpan(
              text: m.group(2), style: base.copyWith(fontVariations: AppFonts.fontVariations(800), background: Paint()..color = const ThemeColor(0xFFFFEFA8, 0xFF7A5A1E))));
        }
        k++;
      }
      at = m.end;
    }
    if (at < text.length) out.add(TextSpan(text: text.substring(at), style: base));
    return out;
  }

  Widget _body() {
    final edit = widget.editing;
    switch (b.type) {
      case OwnBlockType.h2:
        return KitHeading(
          index: widget.headingIndex,
          child: _text('text', b.text, (v) => b.text = v, style: Kit.style(size: 20, weight: 1000, height: 1.6), hint: OwnExamples.text(b.type)),
        );
      case OwnBlockType.p:
        return _text('text', b.text, (v) => b.text = v,
            style: widget.isLead ? Kit.style(size: 15.5, weight: 500, color: Kit.muted) : Kit.style(),
            hint: widget.isLead ? OwnExamples.lead : OwnExamples.text(b.type),
            shortcuts: true);
      case OwnBlockType.def:
        final termStyle = Kit.style(weight: 900);
        return KitBox(
          label: b.label.isEmpty ? Kit.defaultLabel(b.type) : b.label,
          labelFill: Kit.lilac,
          child: edit
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _field('term', b.term, (v) => b.term = v, style: termStyle, hint: OwnExamples.term, multi: false),
                  _field('text', b.text, (v) => b.text = v, style: Kit.style(), hint: OwnExamples.text(b.type)),
                ])
              : _quizHas(QuizPart.meaning)
                  ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text(b.term, style: termStyle, textDirection: TextDirection.rtl),
                      const SizedBox(height: 6),
                      _QuizCover(onTap: () => _tapQuiz(QuizPart.meaning)),
                    ])
                  : hasInlineMedia(b.text)
                      ? InlineRich('**${b.term.trim()}** ${b.text}', style: Kit.style())
                      : MathText.hasMath(b.text)
                          ? MathText('${b.term} ${b.text}', style: Kit.style())
                          : Text.rich(
                              TextSpan(children: [TextSpan(text: '${b.term} ', style: termStyle), ...kitSpans(b.text, Kit.style())]),
                              textDirection: TextDirection.rtl,
                            ),
        );
      case OwnBlockType.key:
        return KitBox(
          stripe: true,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _text('text', b.text, (v) => b.text = v,
                style: Kit.style(size: 19, weight: 1000, height: 1.8), hint: OwnExamples.text(b.type), align: TextAlign.center),
            if (edit || b.sub.trim().isNotEmpty) ...[
              const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: _Dashed()),
              _text('sub', b.sub, (v) => b.sub = v,
                  style: Kit.style(size: 13, color: Kit.muted, height: 1.7), hint: OwnExamples.keySub, align: TextAlign.center),
            ],
          ]),
        );
      case OwnBlockType.tip:
        return KitBox(
          color: Kit.blue,
          label: b.label.isEmpty ? Kit.defaultLabel(b.type) : b.label,
          child: _text('text', b.text, (v) => b.text = v, style: Kit.style(), hint: OwnExamples.text(b.type)),
        );
      case OwnBlockType.warn:
        return KitBox(
          color: Kit.pink,
          label: b.label.isEmpty ? Kit.defaultLabel(b.type) : b.label,
          labelIcon: Icons.warning_amber_rounded,
          child: _text('text', b.text, (v) => b.text = v, style: Kit.style(), hint: OwnExamples.text(b.type)),
        );
      case OwnBlockType.steps:
        return _items(marker: (i) => KitStepDot(i + 1));
      case OwnBlockType.ul:
        return _items(marker: (i) => KitBullet(i));
      case OwnBlockType.summary:
        return KitBox(
            label: b.label.isEmpty ? Kit.defaultLabel(b.type) : b.label,
            labelIcon: Icons.check_rounded,
            labelFill: Kit.mint,
            child: _items(marker: (_) => const KitTick()));
      case OwnBlockType.figure:
        return _figure();
      case OwnBlockType.table:
        return _table();
      case OwnBlockType.compare:
        return _compare();
      case OwnBlockType.voice:
        return _voice();
      case OwnBlockType.test:
        return _test();
    }
  }

  Widget _voice() {
    final player = ChatVoicePlayer.instance;
    final id = 'own-${b.id}';
    final Widget sound = b.audio.isEmpty
        ? GestureDetector(
            onTap: widget.editing ? widget.onRecordVoice : null,
            child: Container(
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: Kit.peach.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(14)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.mic_none_rounded, size: 24, color: Kit.ink),
                const SizedBox(width: 6),
                Text('بزن تا ضبط کنی', style: Kit.style(size: 13.5, weight: 800, height: 1.5)),
              ]),
            ),
          )
        : ListenableBuilder(
            listenable: player,
            builder: (context, _) {
              final current = player.isCurrent(id);
              final total = (current ? player.duration : null) ?? Duration(seconds: b.secs);
              final played = current && total.inMilliseconds > 0 ? (player.position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0) : 0.0;
              final started = current && (player.playing || player.position > Duration.zero);
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Semantics(
                    button: true,
                    label: current && player.playing ? 'مکث' : 'پخش ویس',
                    child: GestureDetector(
                      key: const ValueKey('own-voice-play'),
                      onTap: () => player.toggleUrl(id, ownMediaUrl(b.audio), durationMs: b.secs * 1000, markHeard: false).catchError((Object _) {
                        if (context.mounted) showReToast(context, 'ویس پخش نشد. اینترنتت رو چک کن.', ReToastType.error);
                      }),
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: const BoxDecoration(color: ThemeColor(0xFF2B2A33, 0xFF3B4571), shape: BoxShape.circle),
                        child: current && player.loading
                            ? const Padding(padding: EdgeInsets.all(13), child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                            : Icon(current && player.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 26),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 34,
                      child: CustomPaint(painter: VoiceWavePainter(values: b.wave, played: played, playedColor: Kit.ink, restColor: Kit.ghost)),
                    ),
                  ),
                ]),
                const SizedBox(height: 6),
                Row(children: [
                  Text(started ? '${voiceTimeLabel(player.position)} از ${voiceTimeLabel(total)}' : voiceTimeLabel(total),
                      style: Kit.style(size: 12.5, weight: 700, color: Kit.muted, height: 1.5)),
                  const Spacer(),
                  if (started)
                    GestureDetector(
                      onTap: player.cycleSpeed,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                        decoration: BoxDecoration(color: const ThemeColor(0xFFF1F0F5, 0xFF141930), borderRadius: BorderRadius.circular(100)),
                        child: Text('×${faDigits(player.speed.toString().replaceAll('.0', '').replaceAll('.', '٫'))}',
                            style: Kit.style(size: 12, weight: 900, height: 1.5)),
                      ),
                    ),
                ]),
              ]);
            },
          );
    return KitBox(
      label: 'ویس',
      labelFill: Kit.peach,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        sound,
        if (widget.editing || b.text.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          _text('text', b.text, (v) => b.text = v, style: Kit.style(size: 14, weight: 700), hint: 'یه خط بنویس این ویس درباره‌ی چیه'),
        ],
      ]),
    );
  }

  Widget _test() {
    final edit = widget.editing;
    if (b.items.isEmpty) b.items = ['', '', '', ''];
    final right = b.answer;
    final chosen = _chosen;
    final small = Kit.style(size: 12.5, weight: 700, color: Kit.muted, height: 1.6);
    Widget optionRow(int i) {
      final text = b.items[i];
      if (edit) {
        final isRight = right == i;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Semantics(
              button: true,
              selected: isRight,
              label: 'گزینه‌ی ${faDigits('${i + 1}')} جواب درسته',
              child: GestureDetector(
                key: ValueKey('own-test-right-$i'),
                onTap: () {
                  setState(() => b.answer = i);
                  widget.onChanged?.call();
                },
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isRight ? const ThemeColor(0xFF1C9A62, 0xFF1FA468) : AppColors.whiteSec,
                    border: Border.all(color: isRight ? const ThemeColor(0xFF1C9A62, 0xFF1FA468) : Kit.ghost, width: 2),
                  ),
                  child: isRight ? const Icon(Icons.check_rounded, size: 16, color: Colors.white) : null,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(color: isRight ? Kit.mint : const ThemeColor(0xFFF3F2F7, 0xFF141930), borderRadius: BorderRadius.circular(14)),
                child: _field('item$i', text, (v) => b.items[i] = v,
                    style: Kit.style(weight: 800), hint: 'گزینه‌ی ${faDigits('${i + 1}')}', multi: false, action: TextInputAction.next),
              ),
            ),
            if (widget.selected && b.items.length > 2)
              Semantics(
                button: true,
                label: 'حذف گزینه',
                child: GestureDetector(
                  onTap: () {
                    FocusManager.instance.primaryFocus?.unfocus();
                    _dropItem(i);
                  },
                  child: const Padding(padding: EdgeInsetsDirectional.only(start: 6), child: Icon(Icons.close_rounded, size: 18, color: Kit.ghost)),
                ),
              ),
          ]),
        );
      }
      // Reading: tap an option to answer; then the right one turns green
      // and a wrong pick red.
      final answered = chosen != null && right != null;
      final isRight = answered && i == right;
      final isWrong = answered && i == chosen && i != right;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: GestureDetector(
          key: ValueKey('own-test-option-$i'),
          onTap: right == null || answered ? null : () => setState(() => _chosen = i),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isRight ? Kit.mint : (isWrong ? Kit.pink : const ThemeColor(0xFFF3F2F7, 0xFF141930)),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isRight ? const ThemeColor(0xFF1C9A62, 0xFF1FA468) : (isWrong ? const ThemeColor(0xFFD6457A, 0xFFC93F72) : AppColors.whiteSec),
                ),
                child: Text(faDigits('${i + 1}'), style: Kit.style(size: 12.5, weight: 900, height: 1.4, color: isRight || isWrong ? Colors.white : Kit.ink)),
              ),
              const SizedBox(width: 10),
              Expanded(child: _rich(text, Kit.style(weight: isRight ? 900 : 700))),
              if (isRight) const Icon(Icons.check_rounded, size: 18, color: Kit.mintInk),
              if (isWrong) Text('جواب تو', style: Kit.style(size: 12.5, weight: 900, color: Kit.pinkInk, height: 1.5)),
            ]),
          ),
        ),
      );
    }

    final shown = [
      for (var i = 0; i < b.items.length; i++)
        if (edit || b.items[i].trim().isNotEmpty) i
    ];
    final showWorked = !edit && b.sub.trim().isNotEmpty && (chosen != null || right == null);
    return Container(
      decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(16), boxShadow: Kit.shadow),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const KitLabel('تست', fill: Kit.blue),
          const SizedBox(width: 8),
          if (edit)
            Expanded(child: _field('label', b.label, (v) => b.label = v, style: small, hint: 'منبع، مثلاً کنکور ۱۴۰۲', multi: false))
          else if (b.label.trim().isNotEmpty)
            Expanded(child: Text(b.label.trim(), style: small, maxLines: 1, overflow: TextOverflow.ellipsis)),
        ]),
        const SizedBox(height: 10),
        _text('text', b.text, (v) => b.text = v, style: Kit.style(size: 15.5, weight: 900, height: 1.8), hint: 'صورت سوال'),
        const SizedBox(height: 10),
        if (edit) ...[
          Text(right == null ? 'دایره‌ی کنار جواب درست رو بزن' : 'گزینه‌ها', style: small),
          const SizedBox(height: 6),
        ],
        for (final i in shown) optionRow(i),
        if (edit && widget.selected && b.items.length < 6)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () {
                setState(() => b.items.add(''));
                widget.onChanged?.call();
                _focus('item${b.items.length - 1}');
              },
              icon: const Icon(Icons.add_rounded, size: 18, color: Kit.muted),
              label: Text('گزینه', style: Kit.style(size: 13, weight: 800, color: Kit.muted)),
            ),
          ),
        if (edit) ...[
          const SizedBox(height: 4),
          Text('پاسخ تشریحی، اگه خواستی', style: small),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(color: const ThemeColor(0xFFF3F2F7, 0xFF141930), borderRadius: BorderRadius.circular(14)),
            child: _text('sub', b.sub, (v) => b.sub = v, style: Kit.style(size: 14), hint: 'راه حل'),
          ),
        ] else if (showWorked) ...[
          const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: _Dashed()),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('پاسخ: ', style: Kit.style(size: 14, weight: 900)),
            Expanded(child: _rich(b.sub, Kit.style(size: 14, color: Kit.muted))),
          ]),
        ],
      ]),
    );
  }

  Widget _figure() {
    final url = b.image.isEmpty ? null : b.pictureUrl;
    final Widget picture = b.image.isEmpty
        ? GestureDetector(
            onTap: widget.editing ? widget.onPickImage : null,
            child: Container(
              height: 150,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Kit.blue, Kit.lilac]),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.add_photo_alternate_outlined, size: 30, color: Kit.ink),
                const SizedBox(height: 6),
                Text('عکس جزوه کلاس یا کتاب رو بذار', style: Kit.style(size: 13, weight: 800, height: 1.5)),
              ]),
            ),
          )
        : ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: url == null ? const SizedBox(height: 150, child: ColoredBox(color: Kit.blue)) : NetImage(url, fit: BoxFit.fitWidth),
          );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(16), boxShadow: Kit.shadow),
        child: picture,
      ),
      if (widget.editing || b.sub.trim().isNotEmpty) ...[
        const SizedBox(height: 6),
        _text('sub', b.sub, (v) => b.sub = v, style: Kit.style(size: 13, color: Kit.muted, height: 1.7), hint: 'زیرنویس عکس', align: TextAlign.center),
      ],
    ]);
  }

  Widget _table() {
    if (b.rows.isEmpty)
      b.rows = [
        ['', ''],
        ['', '']
      ];
    final cols = b.rows.fold<int>(0, (m, r) => r.length > m ? r.length : m);
    return Container(
      decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(16), boxShadow: Kit.shadow),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Table(
          border: const TableBorder(verticalInside: BorderSide(color: ThemeColor(0xFFDEDEE4, 0xFF2A3152)), horizontalInside: BorderSide(color: ThemeColor(0xFFDEDEE4, 0xFF2A3152))),
          children: [
            for (var r = 0; r < b.rows.length; r++)
              TableRow(
                decoration: BoxDecoration(color: r == 0 ? Kit.blue : (r.isEven ? const ThemeColor(0xFFF8F8FC, 0xFF141930) : AppColors.whiteSec)),
                children: [
                  for (var c = 0; c < cols; c++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      child: _text(
                        'r$r:$c',
                        c < b.rows[r].length ? b.rows[r][c] : '',
                        (v) {
                          while (b.rows[r].length <= c) {
                            b.rows[r].add('');
                          }
                          b.rows[r][c] = v;
                        },
                        style: Kit.style(size: 14, weight: r == 0 || c == 0 ? 900 : 500, height: 1.7),
                        hint: r == 0 ? (c < 2 ? OwnExamples.tableHead[c] : 'ستون') : '…',
                      ),
                    ),
                ],
              ),
          ],
        ),
        if (widget.editing && widget.selected)
          Row(children: [
            TextButton.icon(
              onPressed: () {
                setState(() => b.rows.add(List.filled(cols, '', growable: true)));
                widget.onChanged?.call();
              },
              icon: const Icon(Icons.add_rounded, size: 16, color: AppColors.gray),
              label: const NText('سطر', size: 12, weight: 700, color: AppColors.gray),
            ),
            if (cols < 4)
              TextButton.icon(
                onPressed: () {
                  setState(() {
                    for (final r in b.rows) {
                      r.add('');
                    }
                  });
                  widget.onChanged?.call();
                },
                icon: const Icon(Icons.add_rounded, size: 16, color: AppColors.gray),
                label: const NText('ستون', size: 12, weight: 700, color: AppColors.gray),
              ),
          ]),
      ]),
    );
  }

  Widget _compare() {
    if (b.cols.length < 2) b.cols = [OwnCol(), OwnCol()];
    const fills = [Kit.mint, Kit.lilac];
    const inks = [Kit.mintInk, Kit.lilacInk];
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (var i = 0; i < 2; i++) ...[
        if (i > 0) const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(color: fills[i], borderRadius: BorderRadius.circular(16), boxShadow: Kit.shadow),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _text('t$i', b.cols[i].title, (v) => b.cols[i].title = v,
                  style: Kit.style(size: 15, weight: 1000, color: inks[i], height: 1.7), hint: OwnExamples.colTitles[i]),
              _text('x$i', b.cols[i].text, (v) => b.cols[i].text = v, style: Kit.style(size: 14, height: 1.8), hint: OwnExamples.colTexts[i]),
            ]),
          ),
        ),
      ],
    ]);
  }
}

class _Dashed extends StatelessWidget {
  const _Dashed();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final n = (c.maxWidth / 8).floor();
      return Row(children: [
        for (var i = 0; i < n; i++) Expanded(child: Container(height: 1.2, margin: const EdgeInsets.symmetric(horizontal: 2), color: const ThemeColor(0xFFC9C9D0, 0xFF2A3152))),
      ]);
    });
  }
}

/// Catches text with several lines pasted into a field and hands it to the
/// screen, which splits it into blocks.
class _PasteSplitter extends TextInputFormatter {
  _PasteSplitter(this.onPaste);

  final void Function(String text) onPaste;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final added = newValue.text.length - oldValue.text.length;
    if (added < 2) return newValue;
    final start = oldValue.selection.start < 0 ? oldValue.text.length : oldValue.selection.start;
    final end = start + added + (oldValue.selection.end - oldValue.selection.start);
    if (end > newValue.text.length || start > end) return newValue;
    final inserted = newValue.text.substring(start, end);
    if ('\n'.allMatches(inserted).length < 2) return newValue;
    WidgetsBinding.instance.addPostFrameCallback((_) => onPaste(inserted));
    return oldValue;
  }
}

// ---------------------------------------------------------------- quiz pieces

const _coverFill = ThemeColor(0xFFE4E6EE, 0xFF2A3152);
const _coverEdge = ThemeColor(0xFFCDD1DD, 0xFF273973);
const _coverInk = ThemeColor(0xFF5F6475, 0xFFB4BAD4);

/// A covered part: tap to see it.
class _QuizCover extends StatelessWidget {
  const _QuizCover({required this.onTap, this.height = 42});

  final VoidCallback onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      container: true,
      label: 'پوشیده؛ بزن تا ببینی',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          height: height,
          decoration: BoxDecoration(color: _coverFill, borderRadius: BorderRadius.circular(10), border: Border.all(color: _coverEdge, width: 1.2)),
          child: const Center(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.touch_app_outlined, size: 16, color: _coverInk),
              SizedBox(width: 4),
              NText('بزن تا ببینی', size: 12.5, weight: 900, color: _coverInk, maxLines: 1),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A covered highlight inside a line, as wide as its words.
class _QuizWord extends StatelessWidget {
  const _QuizWord({required this.text, required this.style, required this.onTap});

  final String text;
  final TextStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      container: true,
      label: 'جای خالی؛ بزن تا ببینی',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(color: _coverFill, borderRadius: BorderRadius.circular(7), border: Border.all(color: _coverEdge)),
          child: Text(text, style: style.copyWith(color: Colors.transparent, height: 1.5), textDirection: TextDirection.rtl),
        ),
      ),
    );
  }
}

/// Under an opened part: did you remember it?
class _QuizAsk extends StatelessWidget {
  const _QuizAsk({required this.onAnswer, this.phrase});

  final ValueChanged<bool> onAnswer;
  final String? phrase;

  @override
  Widget build(BuildContext context) {
    Widget pill(String label, IconData icon, bool remembered) => Semantics(
          button: true,
          child: GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              onAnswer(remembered);
            },
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration:
                  BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(100), border: Border.all(color: const ThemeColor(0xFFDADDE3, 0xFF2A3152), width: 1.5)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: 16, color: AppColors.black1),
                const SizedBox(width: 5),
                NText(label, size: 13, weight: 900, maxLines: 1),
              ]),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        if (phrase != null) NText('«$phrase»', size: 13, weight: 900, maxLines: 1),
        pill('یادم بود', Icons.check_rounded, true),
        pill('یادم نبود', Icons.close_rounded, false),
      ]),
    );
  }
}

/// Under a part the student didn't remember.
class _QuizForgot extends StatelessWidget {
  const _QuizForgot({this.phrase});

  final String? phrase;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(children: [
        const Icon(Icons.close_rounded, size: 15, color: AppColors.gray),
        const SizedBox(width: 4),
        Expanded(
          child: NText(phrase == null ? 'یادت نبود؛ آخر کار می‌تونی بفرستیش تو جعبه' : '«$phrase» یادت نبود',
              size: 12, weight: 800, color: AppColors.gray, maxLines: 2),
        ),
      ]),
    );
  }
}

/// One button of the menu over selected text.
/// The dark menu over selected text, in the editor and while reading: above
/// the selection, or below it when there is no room up top.
Widget kitSelectionMenu(BuildContext context, TextSelectionToolbarAnchors anchors, List<Widget> buttons) {
  final above = MediaQuery.paddingOf(context).top + 8;
  final shift = Offset(8, above);
  final fitsAbove = anchors.primaryAnchor.dy - 8 - above >= 44;
  return Padding(
    padding: EdgeInsets.fromLTRB(8, above, 8, 8),
    child: CustomSingleChildLayout(
      delegate: TextSelectionToolbarLayoutDelegate(
        anchorAbove: anchors.primaryAnchor - shift - const Offset(0, 8),
        anchorBelow: (anchors.secondaryAnchor ?? anchors.primaryAnchor) - shift + const Offset(0, 8),
        fitsAbove: fitsAbove,
      ),
      child: Material(
        color: AppColors.inverse,
        elevation: 8,
        shadowColor: const Color(0x5523232B),
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.rtl, children: buttons),
        ),
      ),
    ),
  );
}

class KitMenuButton extends StatelessWidget {
  const KitMenuButton({super.key, required this.label, required this.onTap, required this.child, this.color});

  /// A button that is only its [label]; [color] fills it (the main action).
  KitMenuButton.text(this.label, {super.key, required this.onTap, this.color}) : child = NText(label, size: 13, weight: 800, color: Colors.white, maxLines: 1);

  final String label;
  final VoidCallback? onTap;
  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          color: color,
          height: 44,
          constraints: const BoxConstraints(minWidth: 44),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Center(widthFactor: 1, child: child),
        ),
      ),
    );
  }
}

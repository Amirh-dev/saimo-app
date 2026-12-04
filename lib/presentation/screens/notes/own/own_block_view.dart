import 'package:simo_learn/presentation/widgets/net_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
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
    this.autofocus = false,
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

  /// A block just added: its first field opens with the keyboard.
  final bool autofocus;

  @override
  State<OwnBlockView> createState() => _OwnBlockViewState();
}

class _OwnBlockViewState extends State<OwnBlockView> {
  final Map<String, KitTextController> _controllers = {};
  final Map<String, FocusNode> _nodes = {};

  OwnBlock get b => widget.block;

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

  FocusNode _n(String key) => _nodes.putIfAbsent(key, () {
        final node = FocusNode();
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
    controller.onEdited = () {
      set(controller.text);
      widget.onChanged?.call();
    };
    return TextField(
      controller: controller,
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
    );
  }

  /// Read mode, or a field while editing.
  Widget _text(String key, String value, ValueChanged<String> set,
      {required TextStyle style, String hint = '', TextAlign align = TextAlign.right, bool shortcuts = false}) {
    if (!widget.editing) {
      return Text.rich(TextSpan(children: kitSpans(value, style)), textAlign: align, textDirection: TextDirection.rtl);
    }
    return _field(key, value, set, style: style, hint: hint, align: align, shortcuts: shortcuts);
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
                        setState(() => b.items.insert(i + 1, ''));
                        widget.onChanged?.call();
                        _focus('item${i + 1}');
                      },
                    )
                  : Text.rich(TextSpan(children: kitSpans(shown[i], st)), textDirection: TextDirection.rtl),
            ),
            if (widget.editing && widget.selected && b.items.length > 1)
              Semantics(
                button: true,
                label: 'پاک کردن این مورد',
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    // Fields are kept by position: let them all refill.
                    FocusManager.instance.primaryFocus?.unfocus();
                    setState(() => b.items.removeAt(i));
                    final old = [for (final k in _controllers.keys.where((k) => k.startsWith('item')).toList()) _controllers.remove(k)!];
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      for (final c in old) {
                        c.dispose();
                      }
                    });
                    widget.onChanged?.call();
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
  Widget build(BuildContext context) => _body();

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
    }
  }

  Widget _figure() {
    final url = b.imageUrl;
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
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: Kit.shadow),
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
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: Kit.shadow),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Table(
          border: const TableBorder(verticalInside: BorderSide(color: Color(0xFFDEDEE4)), horizontalInside: BorderSide(color: Color(0xFFDEDEE4))),
          children: [
            for (var r = 0; r < b.rows.length; r++)
              TableRow(
                decoration: BoxDecoration(color: r == 0 ? Kit.blue : (r.isEven ? const Color(0xFFF8F8FC) : Colors.white)),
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
        for (var i = 0; i < n; i++) Expanded(child: Container(height: 1.2, margin: const EdgeInsets.symmetric(horizontal: 2), color: const Color(0xFFC9C9D0))),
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

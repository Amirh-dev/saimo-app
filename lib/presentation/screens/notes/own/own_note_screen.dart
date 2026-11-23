import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_card_formats.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/notes/notes_tab.dart' show openReview;
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_block_view.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_sheets.dart';
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';

/// The blocks a new note starts with: empty, so each shows its example.
List<OwnBlock> starterBlocks() => [OwnBlock(type: OwnBlockType.p), OwnBlock(type: OwnBlockType.def), OwnBlock(type: OwnBlockType.p)];

/// Ready-made block sets, offered while the note is still untouched.
const kOwnTemplates = <(String, Color, List<OwnBlockType>)>[
  ('خلاصه درس', Kit.blue, [OwnBlockType.p, OwnBlockType.h2, OwnBlockType.def, OwnBlockType.tip, OwnBlockType.summary]),
  ('فرمول‌ها', Kit.yellow, [OwnBlockType.p, OwnBlockType.h2, OwnBlockType.key, OwnBlockType.key, OwnBlockType.warn]),
  ('لغت و معنی', Kit.lilac, [OwnBlockType.p, OwnBlockType.def, OwnBlockType.def, OwnBlockType.def, OwnBlockType.warn]),
  ('دام‌های تستی', Kit.pink, [OwnBlockType.p, OwnBlockType.warn, OwnBlockType.warn, OwnBlockType.summary]),
];

/// A student's own note: «جزوه» to read and write it block by block, and
/// «فلش‌کارت‌ها» for the cards made from its blocks.
class OwnNoteScreen extends StatefulWidget {
  const OwnNoteScreen({super.key, required this.noteId, this.startEditing = false, this.initial});

  final String noteId;
  final bool startEditing;

  /// The note when the caller already has it (just created, or tests).
  final OwnNote? initial;

  @override
  State<OwnNoteScreen> createState() => _OwnNoteScreenState();
}

enum _Save { saved, saving, failed }

class _OwnNoteScreenState extends State<OwnNoteScreen> {
  OwnNote? _note;
  bool _failed = false;
  late bool _editing = widget.startEditing;
  int _tab = 0;
  String? _selected;
  KitTextController? _field;
  _Save _save = _Save.saved;
  Timer? _saveTimer;
  final Set<String> _resets = {};
  final Set<String> _dismissed = {};
  String? _suggest;
  final Map<String, GlobalKey> _keys = {};
  final _title = KitTextController();
  final _scroll = ScrollController();

  // Choosing words to hide.
  OwnBlock? _picking;
  CardFormat? _pickFormat;
  final List<String> _picked = [];

  @override
  void initState() {
    super.initState();
    final given = widget.initial;
    if (given != null) {
      _note = given;
      _title.text = given.title;
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    if (_saveTimer?.isActive ?? false) {
      _saveTimer!.cancel();
      unawaited(_flush());
    }
    _title.dispose();
    _scroll.dispose();
    NotesStore.instance.changed();
    super.dispose();
  }

  Future<void> _load() async {
    final repo = NotesStore.instance.own;
    if (repo == null) return;
    setState(() => _failed = false);
    try {
      final n = await repo.open(widget.noteId);
      if (!mounted) return;
      setState(() {
        _note = n;
        _title.text = n.title;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  // ---------------------------------------------------------------- saving

  void _changed() {
    setState(() => _save = _Save.saving);
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 1200), _flush);
  }

  Future<void> _flush() async {
    final note = _note, repo = NotesStore.instance.own;
    if (note == null || repo == null) return;
    final title = _title.text.trim();
    if (title.isNotEmpty) note.title = title;
    final resets = _resets.toList();
    try {
      await repo.save(note, reset: resets);
      _resets.removeAll(resets);
      if (mounted) setState(() => _save = _Save.saved);
    } catch (_) {
      if (mounted) setState(() => _save = _Save.failed);
    }
  }

  // ---------------------------------------------------------------- blocks

  List<OwnBlock> get _blocks => _note!.blocks;

  String _heading(OwnBlock b) => headingBefore(_blocks, b);

  GlobalKey _keyFor(String id) => _keys.putIfAbsent(id, GlobalKey.new);

  void _jumpTo(String id) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[id]?.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 350), alignment: 0.2, curve: Curves.easeOutCubic);
    });
  }

  Future<void> _addBlock({int? at}) async {
    final type = await showAddBlockSheet(context);
    if (type == null || !mounted) return;
    var block = OwnBlock.empty(type);
    if (type == OwnBlockType.figure) {
      final picked = await _pickImage();
      if (picked == null) return;
      block = OwnBlock(type: type, image: picked.key, imageUrl: picked.url);
    }
    final index = at ?? (_selected == null ? _blocks.length : _blocks.indexWhere((b) => b.id == _selected) + 1);
    setState(() {
      _blocks.insert(index.clamp(0, _blocks.length), block);
      _selected = block.id;
    });
    _jumpTo(block.id);
    _changed();
  }

  Future<({String key, String url})?> _pickImage() async {
    final repo = NotesStore.instance.own;
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
    if (file == null || repo == null) return null;
    try {
      return await repo.uploadImage(await file.readAsBytes());
    } catch (e) {
      if (mounted) showReToast(context, '$e', ReToastType.error);
      return null;
    }
  }

  void _move(OwnBlock b, int step) {
    final i = _blocks.indexOf(b), j = i + step;
    if (i < 0 || j < 0 || j >= _blocks.length) return;
    HapticFeedback.selectionClick();
    setState(() {
      _blocks.removeAt(i);
      _blocks.insert(j, b);
    });
    _jumpTo(b.id);
    _changed();
  }

  void _delete(OwnBlock b) {
    final i = _blocks.indexOf(b);
    if (i < 0) return;
    setState(() {
      _blocks.removeAt(i);
      _selected = null;
    });
    _changed();
    final cards = b.cards.length;
    _snack(
      '${b.type.label} پاک شد',
      cards > 0 ? '${faNum(cards)} کارتش هم از جعبه رفت' : null,
      'برگردون',
      () {
        setState(() => _blocks.insert(i.clamp(0, _blocks.length), b));
        _changed();
      },
    );
  }

  /// A dark bar at the bottom with one action, instead of «مطمئنی؟».
  void _snack(String title, String? sub, String action, VoidCallback onAction) {
    final m = ScaffoldMessenger.of(context);
    m.hideCurrentSnackBar();
    m.showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.black1,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      duration: const Duration(seconds: 5),
      content: Directionality(
        textDirection: TextDirection.rtl,
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              NText(title, size: 13, weight: 800, color: Colors.white),
              if (sub != null) NText(sub, size: 11, weight: 600, color: const Color(0xFFB9B9C2)),
            ]),
          ),
          TextButton(
            onPressed: () {
              m.hideCurrentSnackBar();
              onAction();
            },
            child: NText(action, size: 13.5, weight: 900, color: const Color(0xFFFF8A6B)),
          ),
        ]),
      ),
    ));
  }

  /// Types a block can turn into while keeping what's written.
  List<OwnBlockType> _convertible(OwnBlock b) {
    const text = [OwnBlockType.p, OwnBlockType.h2, OwnBlockType.tip, OwnBlockType.warn, OwnBlockType.key, OwnBlockType.def];
    const lists = [OwnBlockType.steps, OwnBlockType.ul, OwnBlockType.summary];
    if (text.contains(b.type) || lists.contains(b.type)) return [...text, ...lists].where((t) => t != b.type).toList();
    return const [];
  }

  void _convert(OwnBlock b, OwnBlockType to) {
    final fromList = b.type.hasItems, toList = to.hasItems;
    if (fromList && !toList) {
      b.text = b.items.where((s) => s.trim().isNotEmpty).join('\n');
      b.items = [];
    } else if (!fromList && toList) {
      final source = b.type == OwnBlockType.def && b.term.isNotEmpty ? '${b.term}: ${b.text}' : b.text;
      b.items = source.split('\n').where((s) => s.trim().isNotEmpty).toList();
      if (b.items.isEmpty) b.items = ['', ''];
      b.text = '';
    }
    if (b.type == OwnBlockType.def && to != OwnBlockType.def && !toList && b.term.isNotEmpty) {
      b.text = '**${b.term}** ${b.text}';
      b.term = '';
    }
    setState(() {
      b.type = to;
      b.cards = rebuildCards(b, heading: _heading(b)).where((c) => formatByKey(to, c.format) != null).toList();
    });
    _changed();
  }

  Future<void> _chooseType(OwnBlock b) async {
    final options = _convertible(b);
    if (options.isEmpty) return;
    final to = await showModalBottomSheet<OwnBlockType>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const NText('بشه چی؟', size: 18, weight: 1000),
              const NText('نوشته‌هات می‌مونن؛ فقط شکلش عوض میشه.', size: 12.5, weight: 600, color: AppColors.gray),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final t in options)
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(t),
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(100)),
                      child: Center(widthFactor: 1, child: NText(t.label, size: 14, weight: 800, maxLines: 1)),
                    ),
                  ),
              ]),
            ]),
          ),
        ),
      ),
    );
    if (to != null) _convert(b, to);
  }

  // ---------------------------------------------------------------- cards

  Future<void> _makeCards(OwnBlock b) async {
    if (b.type == OwnBlockType.h2) return;
    if (b.isEmpty) {
      showReToast(context, 'اول یه چیزی توش بنویس.', ReToastType.info);
      return;
    }
    FocusScope.of(context).unfocus();
    final choice = await showCardFormatSheet(context, b, heading: _heading(b));
    if (choice == null || !mounted) return;
    final f = choice.format;
    switch (f.input) {
      case FormatInput.pick:
        setState(() {
          _picking = b;
          _pickFormat = f;
          _picked
            ..clear()
            ..addAll(b.cards.where((c) => c.format == f.key).map((c) => c.param));
        });
        _jumpTo(b.id);
      case FormatInput.boxes:
        if (b.imageUrl == null) return;
        final prior = b.cards.where((c) => c.format == f.key).firstOrNull?.masks ?? const <ReviewMask>[];
        final boxes = await Navigator.of(context).push<List<ReviewMask>>(MaterialPageRoute(builder: (_) => BoxDrawScreen(imageUrl: b.imageUrl!, initial: prior)));
        if (boxes == null || !mounted) return;
        _setCards(b, f, makeCards(b, f, boxes: boxes));
      case FormatInput.question:
        _setCards(b, f, [...b.cards.where((c) => c.format == f.key), ...makeCards(b, f, question: choice.question)], replace: false);
      case FormatInput.none:
        _setCards(b, f, makeCards(b, f, heading: _heading(b)));
    }
  }

  void _setCards(OwnBlock b, CardFormat f, List<OwnCard> cards, {bool replace = true}) {
    setState(() {
      b.cards = [...b.cards.where((c) => c.format != f.key), ...cards];
      if (!replace) b.cards = {for (final c in b.cards) c.id: c}.values.toList();
      _suggest = null;
    });
    HapticFeedback.mediumImpact();
    _changed();
    showReToast(context, cards.length > 1 ? '${faNum(cards.length)} کارت رفت تو جعبه.' : 'کارتش رفت تو جعبه.', ReToastType.success);
  }

  /// «جای خالی» in the text tools: the selected words become a blank right
  /// away; with nothing selected, the student taps words instead.
  void _blankFromSelection(OwnBlock b, KitTextController field) {
    final f = formatsFor(b.type).firstWhere((f) => f.input == FormatInput.pick);
    final sel = field.selection;
    final picked = sel.isValid && !sel.isCollapsed ? plainText(sel.textInside(field.text)) : '';
    FocusScope.of(context).unfocus();
    if (picked.isNotEmpty && pickText(b).contains(picked)) {
      final kept = b.cards.where((c) => c.format == f.key).map((c) => c.param).toList();
      _setCards(b, f, makeCards(b, f, picks: {...kept, picked}.toList()));
      return;
    }
    setState(() {
      _picking = b;
      _pickFormat = f;
      _picked
        ..clear()
        ..addAll(b.cards.where((c) => c.format == f.key).map((c) => c.param));
    });
  }

  void _finishPicking() {
    final b = _picking, f = _pickFormat;
    if (b == null || f == null) return;
    setState(() => _picking = null);
    _setCards(b, f, makeCards(b, f, picks: _picked));
  }

  /// A field of [b] lost focus: its cards follow the new text, and a block
  /// worth a card offers «کارتش کنم؟».
  Future<void> _blockEdited(OwnBlock b) async {
    if (!_blocks.contains(b)) return;
    final before = {for (final c in b.cards) c.id: c.answer};
    final rebuilt = rebuildCards(b, heading: _heading(b));
    final changed = [for (final c in rebuilt) if (before[c.id] != null && answerChanged(before[c.id]!, c.answer)) c];
    setState(() => b.cards = rebuilt);
    if (changed.isNotEmpty && mounted) {
      final again = await askStartOver(context, before: before[changed.first.id]!, after: changed.first.answer);
      if (again) _resets.addAll(changed.map((c) => c.id));
    }
    final f = formatsFor(b.type).firstOrNull;
    if (_picking == null && b.cards.isEmpty && !b.isEmpty && f != null && !_dismissed.contains(b.id) && b.type != OwnBlockType.p) {
      setState(() => _suggest = b.id);
    }
    _changed();
  }

  Future<void> _acceptSuggestion(OwnBlock b) async {
    final f = formatsFor(b.type).first;
    if (f.input == FormatInput.none && makeCards(b, f, heading: _heading(b)).isNotEmpty) {
      _setCards(b, f, makeCards(b, f, heading: _heading(b)));
    } else {
      setState(() => _suggest = null);
      await _makeCards(b);
    }
  }

  // ---------------------------------------------------------------- paste

  void _pasted(OwnBlock b, String text) {
    final made = blocksFromPaste(text);
    if (made.isEmpty) return;
    final i = _blocks.indexOf(b);
    final replaced = b.isEmpty && b.type == OwnBlockType.p;
    setState(() {
      if (replaced) _blocks.removeAt(i);
      _blocks.insertAll(replaced ? i : i + 1, made);
    });
    _changed();
    final lists = made.where((m) => m.type != OwnBlockType.p).length;
    _snack(
      'متنی که چسبوندی ${faNum(made.length)} بلاک شد',
      lists > 0 ? 'فهرست و مراحل رو خودم تشخیص دادم' : null,
      'یکی کن',
      () {
        setState(() {
          for (final m in made) {
            _blocks.remove(m);
          }
          final one = OwnBlock(type: OwnBlockType.p, text: text.trim());
          _blocks.insert((replaced ? i : i + 1).clamp(0, _blocks.length), one);
        });
        _changed();
      },
    );
  }

  void _shortcut(OwnBlock b, OwnBlockType to) {
    setState(() {
      b.type = to;
      b.text = '';
      b.items = [''];
    });
    _changed();
  }

  // ---------------------------------------------------------------- template

  bool get _untouched => _blocks.every((b) => b.isEmpty && b.cards.isEmpty);

  void _useTemplate(List<OwnBlockType> types) {
    setState(() => _note!.blocks = [for (final t in types) OwnBlock.empty(t)]);
    _changed();
  }

  // ---------------------------------------------------------------- sections

  void _moveSection(int from, int to) {
    final sections = sectionsOf(_blocks);
    if (from == to || from >= sections.length) return;
    final s = sections[from];
    final chunk = _blocks.sublist(s.start, s.end);
    _blocks.removeRange(s.start, s.end);
    final rest = sectionsOf(_blocks);
    final at = to >= rest.length ? _blocks.length : rest[to].start;
    setState(() => _blocks.insertAll(at, chunk));
    _changed();
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final note = _note;
    return Scaffold(
      backgroundColor: _tab == 0 ? Kit.paper : AppColors.gray1,
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          bottom: false,
          child: _failed
              ? NMessage(title: 'جزوه باز نشد', body: 'اینترنتت رو چک کن.', action: 'دوباره امتحان کن', onAction: _load)
              : note == null
                  ? const Center(child: ReDotsLoader(color: AppColors.black1))
                  : Stack(children: [
                      Positioned.fill(
                        child: Column(children: [
                          _top(note),
                          _segment(note),
                          Expanded(child: _tab == 0 ? _noteTab(note) : _cardsTab(note)),
                        ]),
                      ),
                      ..._bottom(note),
                    ]),
        ),
      ),
    );
  }

  Widget _top(OwnNote note) {
    final status = switch (_save) {
      _Save.saved => 'ذخیره شد',
      _Save.saving => 'داره ذخیره میشه…',
      _Save.failed => 'ذخیره نشد؛ دوباره امتحان می‌کنم',
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Row(children: [
        if (!_editing) ...[
          NRoundButton(label: 'برگشت', icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).maybePop()),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            NText(_editing ? 'ویرایش جزوه' : note.title, size: 15, weight: 900, maxLines: 1),
            Row(children: [
              Icon(_save == _Save.failed ? Icons.cloud_off_rounded : Icons.check_rounded, size: 13, color: _save == _Save.failed ? kWrongInk : kRightInk),
              const SizedBox(width: 3),
              NText(status, size: 11.5, weight: 700, color: AppColors.gray, maxLines: 1),
            ]),
          ]),
        ),
        if (_editing && _tab == 0) ...[
          IconButton(
            tooltip: 'بخش‌ها',
            onPressed: () => showSectionsSheet(context, blocks: _blocks, onJump: (i) => _jumpTo(_blocks[i].id), onMove: _moveSection),
            icon: const Icon(Icons.format_list_bulleted_rounded, color: AppColors.black1),
          ),
          GestureDetector(
            onTap: () {
              FocusScope.of(context).unfocus();
              setState(() {
                _editing = false;
                _selected = null;
                _picking = null;
              });
              _saveTimer?.cancel();
              _flush();
            },
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.black1, borderRadius: BorderRadius.circular(100)),
              child: const NText('تموم شد', size: 13, weight: 900, color: Colors.white, maxLines: 1),
            ),
          ),
        ],
      ]),
    );
  }

  Widget _segment(OwnNote note) {
    Widget tab(int i, Widget icon, String label, {int? count}) => Expanded(
          child: GestureDetector(
            onTap: () {
              FocusScope.of(context).unfocus();
              setState(() => _tab = i);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 42,
              decoration: BoxDecoration(color: _tab == i ? AppColors.black1 : Colors.transparent, borderRadius: BorderRadius.circular(100)),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                IconTheme(data: IconThemeData(color: _tab == i ? Colors.white : AppColors.gray, size: 18), child: icon),
                const SizedBox(width: 6),
                NText(label, size: 13.5, weight: 800, color: _tab == i ? Colors.white : AppColors.gray, maxLines: 1),
                if (count != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    constraints: const BoxConstraints(minWidth: 22),
                    height: 22,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: _tab == i ? const Color(0x2BFFFFFF) : AppColors.gray1, borderRadius: BorderRadius.circular(100)),
                    child: NText(faNum(count), size: 12, weight: 900, color: _tab == i ? Colors.white : AppColors.black1, maxLines: 1),
                  ),
                ],
              ]),
            ),
          ),
        );
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(100), boxShadow: notesSoftShadow),
      child: Row(children: [
        tab(0, const Icon(Icons.description_outlined), 'جزوه'),
        tab(1, BoxIcon(size: 18, color: _tab == 1 ? Colors.white : AppColors.gray), 'فلش‌کارت‌ها', count: note.cards),
      ]),
    );
  }

  Widget _noteTab(OwnNote note) {
    var headings = 0;
    final firstText = _blocks.indexWhere((b) => b.type == OwnBlockType.p);
    final children = <Widget>[];
    for (var i = 0; i < _blocks.length; i++) {
      final b = _blocks[i];
      if (!_editing && b.isEmpty) continue;
      final hIndex = b.type == OwnBlockType.h2 ? headings++ : 0;
      children.add(KeyedSubtree(
        key: ValueKey(b.id),
        child: _blockTile(b, i, hIndex, isLead: i == firstText && i <= 1),
      ));
    }
    final header = Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: KitTitle(
        child: _editing
            ? TextField(
                controller: _title,
                textDirection: TextDirection.rtl,
                style: Kit.style(size: 27, weight: 1000, height: 1.5),
                maxLength: 80,
                decoration: InputDecoration(border: InputBorder.none, isCollapsed: true, counterText: '', hintText: 'اسم جزوه‌ت', hintStyle: Kit.style(size: 27, weight: 1000, color: Kit.ghost, height: 1.5)),
                onChanged: (_) => _changed(),
              )
            : Text(note.title, style: Kit.style(size: 27, weight: 1000, height: 1.5)),
      ),
    );
    final templates = _editing && _untouched
        ? Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const NText('یا با یه قالب آماده شروع کن', size: 12, weight: 800, color: AppColors.gray),
              const SizedBox(height: 8),
              Wrap(spacing: 7, runSpacing: 7, children: [
                for (final (name, color, types) in kOwnTemplates)
                  GestureDetector(
                    onTap: () => _useTemplate(types),
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.symmetric(horizontal: 13),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(100), border: Border.all(color: AppColors.gray2, width: 1.5)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
                        const SizedBox(width: 6),
                        NText(name, size: 12.5, weight: 800, maxLines: 1),
                      ]),
                    ),
                  ),
              ]),
            ]),
          )
        : const SizedBox.shrink();
    final padding = EdgeInsets.fromLTRB(18, 14, 18, _editing ? 160 : 120);
    return KitPaper(
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () {
          FocusScope.of(context).unfocus();
          setState(() => _selected = null);
        },
        // One list for editing and for picking words, so the place stays.
        child: _editing
            ? ReorderableListView(
                scrollController: _scroll,
                padding: padding,
                header: header,
                footer: templates,
                buildDefaultDragHandles: false,
                proxyDecorator: (child, _, a) => AnimatedBuilder(
                  animation: a,
                  child: child,
                  builder: (context, child) => Transform.rotate(
                    angle: -0.025 * a.value,
                    child: Material(color: Colors.transparent, elevation: 14 * a.value, shadowColor: const Color(0x5523232B), child: child),
                  ),
                ),
                onReorderItem: (from, to) {
                  HapticFeedback.mediumImpact();
                  setState(() {
                    final b = _blocks.removeAt(from);
                    _blocks.insert(to.clamp(0, _blocks.length), b);
                  });
                  _changed();
                },
                children: children,
              )
            : ListView(controller: _scroll, padding: padding, children: [header, ...children, templates]),
      ),
    );
  }

  Widget _blockTile(OwnBlock b, int index, int headingIndex, {required bool isLead}) {
    final selected = _editing && _selected == b.id;
    final view = OwnBlockView(
      key: _keyFor(b.id),
      block: b,
      editing: _editing && _picking == null,
      headingIndex: headingIndex,
      isLead: isLead,
      picking: identical(_picking, b),
      picked: identical(_picking, b) ? _picked.toSet() : const {},
      onPickWord: (w) => setState(() => _picked.contains(w) ? _picked.remove(w) : _picked.add(w)),
      onChanged: _changed,
      onFieldFocus: (c) {
        if (c != null) {
          setState(() {
            _field = c;
            _selected = b.id;
            _suggest = null;
          });
        } else {
          setState(() => _field = null);
          _blockEdited(b);
        }
      },
      onPaste: (text) => _pasted(b, text),
      onShortcut: (t) => _shortcut(b, t),
      onPickImage: () async {
        final p = await _pickImage();
        if (p == null) return;
        setState(() => (b
          ..image = p.key
          ..imageUrl = p.url));
        _changed();
      },
    );
    final marked = b.cards.isNotEmpty
        ? Stack(clipBehavior: Clip.none, children: [
            view,
            PositionedDirectional(
              top: -10,
              end: 2,
              child: Container(
                height: 24,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(color: kRightSoft, borderRadius: BorderRadius.circular(100), border: Border.all(color: Colors.white, width: 1.5)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const BoxIcon(size: 13, color: kRightInk),
                  const SizedBox(width: 3),
                  NText('${faNum(b.cards.length)} کارت', size: 11, weight: 900, color: kRightInk, maxLines: 1),
                ]),
              ),
            ),
          ])
        : view;
    Widget tile = Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(
            child: GestureDetector(
              onTap: _editing ? () => setState(() => _selected = b.id) : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: selected ? AppColors.secondary : Colors.transparent, width: 2),
                ),
                child: marked,
              ),
            ),
          ),
          if (_editing && _picking == null)
            ReorderableDragStartListener(
              index: index,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 2),
                child: Icon(Icons.drag_indicator_rounded, size: 20, color: selected ? AppColors.secondary : const Color(0xFFB5B5BD)),
              ),
            ),
        ]),
        if (_suggest == b.id && _picking == null) ...[
          const SizedBox(height: 4),
          _Suggestion(
            block: b,
            onYes: () => _acceptSuggestion(b),
            onNo: () => setState(() {
              _dismissed.add(b.id);
              _suggest = null;
            }),
          ),
        ],
      ]),
    );
    if (_editing && _picking == null) tile = ReorderableDelayedDragStartListener(index: index, child: tile);
    return tile;
  }

  List<Widget> _bottom(OwnNote note) {
    if (_tab == 1) {
      final due = NotesStore.instance.box.notes.where((n) => n.noteId == note.id).fold<int>(0, (s, n) => s + n.due);
      return [
        if (due > 0)
          Positioned(
            left: 0,
            right: 0,
            bottom: 28,
            child: Center(
              child: _Fab(
                icon: const Directionality(textDirection: TextDirection.ltr, child: Icon(Icons.play_arrow_rounded, color: Colors.white)),
                label: '${faNum(due)} کارت امروز',
                onTap: () async {
                  await _flush();
                  if (mounted) await openReview(context, noteId: note.id);
                },
              ),
            ),
          ),
      ];
    }
    if (_picking != null) {
      return [
        Positioned(
          left: 16,
          right: 16,
          bottom: 24,
          child: Container(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 10, 10),
            decoration: BoxDecoration(color: AppColors.black1, borderRadius: BorderRadius.circular(22)),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  NText(_picked.isEmpty ? 'روی کلمه‌ها بزن' : '${faNum(_picked.length)} جای خالی', size: 13, weight: 800, color: Colors.white, maxLines: 1),
                  const NText('هر کدوم یه کارت جدا میشه', size: 11, weight: 600, color: Color(0xFFB9B9C2), maxLines: 1),
                ]),
              ),
              TextButton(onPressed: () => setState(() => _picking = null), child: const NText('بی‌خیال', size: 12.5, weight: 800, color: Color(0xFFB9B9C2))),
              GestureDetector(
                onTap: _picked.isEmpty ? null : _finishPicking,
                child: Container(
                  height: 42,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: _picked.isEmpty ? const Color(0x33FFFFFF) : AppColors.primary, borderRadius: BorderRadius.circular(100)),
                  child: NText(_picked.length > 1 ? '${faNum(_picked.length)} کارت بساز' : 'کارتش کن', size: 13.5, weight: 900, color: Colors.white, maxLines: 1),
                ),
              ),
            ]),
          ),
        ),
      ];
    }
    if (!_editing) {
      return [
        Positioned(
          left: 0,
          right: 0,
          bottom: 28,
          child: Center(child: _Fab(icon: const Icon(Icons.edit_outlined, color: Colors.white), label: 'ویرایش', onTap: () => setState(() => _editing = true))),
        ),
      ];
    }
    final field = _field;
    if (field != null) {
      // Writing: the text tools sit above the keyboard.
      final b = _blocks.where((x) => x.id == _selected).firstOrNull;
      return [
        Positioned(
          left: 0,
          right: 0,
          bottom: MediaQuery.viewInsetsOf(context).bottom,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFEEEFF3)))),
            child: Row(children: [
              _Tool(child: const NText('B', size: 15, weight: 1000), onTap: () => field.toggle('**')),
              _Tool(child: const Icon(Icons.border_color_outlined, size: 17, color: Color(0xFFB58A00)), onTap: () => field.toggle('==')),
              if (b != null && formatsFor(b.type).any((f) => f.input == FormatInput.pick))
                _Tool(
                  onTap: () => _blankFromSelection(b, field),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.space_bar_rounded, size: 17, color: AppColors.black1),
                    SizedBox(width: 4),
                    NText('جای خالی', size: 12.5, weight: 800, maxLines: 1),
                  ]),
                ),
              if (b != null && b.type != OwnBlockType.h2)
                _Tool(
                  background: kRightSoft,
                  onTap: () => _makeCards(b),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [
                    BoxIcon(size: 16, color: kRightInk),
                    SizedBox(width: 5),
                    NText('کارتش کن', size: 12.5, weight: 800, color: kRightInk, maxLines: 1),
                  ]),
                ),
              const Spacer(),
              _Tool(background: AppColors.black1, onTap: () => FocusScope.of(context).unfocus(), child: const Icon(Icons.check_rounded, size: 18, color: Colors.white)),
            ]),
          ),
        ),
      ];
    }
    final selected = _blocks.where((x) => x.id == _selected).firstOrNull;
    if (selected != null) {
      // A block is selected: its tools sit at the bottom, under the thumb.
      final i = _blocks.indexOf(selected);
      return [
        Positioned(
          left: 12,
          right: 12,
          bottom: 22,
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppColors.black1,
              borderRadius: BorderRadius.circular(22),
              boxShadow: const [BoxShadow(color: Color(0x4D23232B), blurRadius: 26, offset: Offset(0, 12))],
            ),
            child: Row(children: [
              _CtxButton(icon: const Icon(Icons.arrow_upward_rounded), label: 'بالا', onTap: i > 0 ? () => _move(selected, -1) : null),
              _CtxButton(icon: const Icon(Icons.arrow_downward_rounded), label: 'پایین', onTap: i < _blocks.length - 1 ? () => _move(selected, 1) : null),
              _CtxButton(icon: const Icon(Icons.swap_horiz_rounded), label: 'نوع', onTap: _convertible(selected).isEmpty ? null : () => _chooseType(selected)),
              if (selected.type != OwnBlockType.h2)
                _CtxButton(icon: const BoxIcon(size: 19, color: Color(0xFF7BE3AB)), label: 'کارت', highlight: true, onTap: () => _makeCards(selected)),
              _CtxButton(icon: const Icon(Icons.add_rounded), label: 'بعدش', onTap: () => _addBlock(at: i + 1)),
              _CtxButton(icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFFF9B9B)), label: 'پاک', color: const Color(0xFFFF9B9B), onTap: () => _delete(selected)),
            ]),
          ),
        ),
      ];
    }
    return [
      Positioned(
        left: 0,
        right: 0,
        bottom: 28,
        child: Center(child: _Fab(icon: const Icon(Icons.add_rounded, color: Colors.white), label: 'بلاک تازه', onTap: _addBlock)),
      ),
    ];
  }

  Widget _cardsTab(OwnNote note) {
    final rows = <(OwnBlock, OwnCard)>[for (final b in _blocks) for (final c in b.cards) (b, c)];
    final box = NotesStore.instance.box;
    final mine = box.notes.where((n) => n.noteId == note.id).toList();
    final inBox = mine.fold<int>(0, (s, n) => s + n.total);
    final due = mine.fold<int>(0, (s, n) => s + n.due);
    const tags = {
      OwnBlockType.def: (Kit.lilac, Kit.lilacInk),
      OwnBlockType.key: (Kit.yellow, Kit.yellowInk),
      OwnBlockType.steps: (Kit.peach, Color(0xFFD0662A)),
      OwnBlockType.tip: (Kit.blue, Kit.blueInk),
      OwnBlockType.warn: (Kit.pink, Kit.pinkInk),
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 120),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: const Color(0xFFFDFDFE), borderRadius: BorderRadius.circular(28), border: Border.all(color: const Color(0xFFEEEFF3))),
          child: Row(children: [
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(18)),
              child: const BoxIcon(size: 30),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  NText(faNum(inBox > 0 ? inBox : note.cards), size: 24, weight: 1000, maxLines: 1),
                  const SizedBox(width: 5),
                  const Padding(padding: EdgeInsets.only(bottom: 4), child: NText('کارت تو جعبه', size: 13, weight: 800, color: Color(0xFF4A4A52), maxLines: 1)),
                ]),
                NText(due > 0 ? '${faNum(due)} تاش امروز نوبت مروره' : 'امروز کارتی از این جزوه نیست', size: 12, weight: 700, color: AppColors.gray, maxLines: 1),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        NText(rows.isEmpty ? 'هنوز کارتی نساختی' : 'کارت‌ها از بلاک‌های جزوه ساخته میشن؛ بزنی میری سر همون بلاک', size: 12, weight: 800, color: AppColors.gray),
        const SizedBox(height: 10),
        if (rows.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
            child: const NText('تو جزوه روی هر بلاک بزن و «کارت» رو انتخاب کن؛ کارتش خودش میاد این‌جا و تو جعبه لایتنر.', size: 13, weight: 600, color: AppColors.gray, height: 1.8),
          ),
        for (final (b, c) in rows) ...[
          GestureDetector(
            onTap: () {
              setState(() {
                _tab = 0;
                _editing = true;
                _selected = b.id;
              });
              _jumpTo(b.id);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: notesSoftShadow),
              child: Row(children: [
                Container(
                  width: 40,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: (tags[b.type] ?? (Kit.mint, Kit.mintInk)).$1, borderRadius: BorderRadius.circular(12)),
                  child: c.kind == ReviewKind.cloze
                      ? Icon(Icons.space_bar_rounded, size: 18, color: (tags[b.type] ?? (Kit.mint, Kit.mintInk)).$2)
                      : NText(b.type.label, size: 10.5, weight: 900, color: (tags[b.type] ?? (Kit.mint, Kit.mintInk)).$2, align: TextAlign.center, maxLines: 1),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    NText(c.question.replaceAll('\n', ' '), size: 13.5, weight: 700, maxLines: 1),
                    NText(formatByKey(b.type, c.format)?.label ?? b.type.label, size: 11, weight: 700, color: AppColors.gray, maxLines: 1),
                  ]),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _Suggestion extends StatelessWidget {
  const _Suggestion({required this.block, required this.onYes, required this.onNo});

  final OwnBlock block;
  final VoidCallback onYes;
  final VoidCallback onNo;

  @override
  Widget build(BuildContext context) {
    final f = formatsFor(block.type).firstOrNull;
    final sample = f == null || f.input != FormatInput.none ? null : makeCards(block, f).firstOrNull;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 6, 8),
      decoration: BoxDecoration(color: kRightSoft, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        const BoxIcon(size: 18, color: kRightInk),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const NText('کارتش کنم؟', size: 12.5, weight: 900, color: kRightInk),
            NText(sample != null ? 'بعداً تو جعبه لایتنر ازت می‌پرسیم «${sample.question.split('\n').first}»' : 'هر روز به موقع ازت می‌پرسیم تا یادت بمونه.',
                size: 11, weight: 600, color: const Color(0xFF3D8F63), maxLines: 2),
          ]),
        ),
        GestureDetector(
          onTap: onYes,
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(100)),
            child: const NText('آره', size: 12.5, weight: 900, color: kRightInk, maxLines: 1),
          ),
        ),
        IconButton(onPressed: onNo, icon: const Icon(Icons.close_rounded, size: 18, color: Color(0xFF6FB48E)), tooltip: 'نه'),
      ]),
    );
  }
}

class _Fab extends StatelessWidget {
  const _Fab({required this.icon, required this.label, required this.onTap});

  final Widget icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 54,
          padding: const EdgeInsetsDirectional.fromSTEB(22, 0, 24, 0),
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(100),
            boxShadow: const [BoxShadow(color: Color(0x55F14922), blurRadius: 24, offset: Offset(0, 12))],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            IconTheme(data: const IconThemeData(size: 20, color: Colors.white), child: icon),
            const SizedBox(width: 8),
            NText(label, size: 15, weight: 900, color: Colors.white, maxLines: 1),
          ]),
        ),
      ),
    );
  }
}

class _CtxButton extends StatelessWidget {
  const _CtxButton({required this.icon, required this.label, this.onTap, this.highlight = false, this.color});

  final Widget icon;
  final String label;
  final VoidCallback? onTap;
  final bool highlight;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fg = onTap == null ? const Color(0x55FFFFFF) : (color ?? (highlight ? const Color(0xFF7BE3AB) : Colors.white));
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 52,
          decoration: BoxDecoration(color: highlight ? const Color(0x2E1AC56A) : Colors.transparent, borderRadius: BorderRadius.circular(16)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconTheme(data: IconThemeData(size: 19, color: fg), child: icon),
            const SizedBox(height: 2),
            NText(label, size: 10.5, weight: 800, color: fg, align: TextAlign.center, maxLines: 1),
          ]),
        ),
      ),
    );
  }
}

class _Tool extends StatelessWidget {
  const _Tool({required this.child, required this.onTap, this.background = AppColors.gray1});

  final Widget child;
  final VoidCallback onTap;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 40,
          constraints: const BoxConstraints(minWidth: 40),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(100)),
          child: child,
        ),
      ),
    );
  }
}

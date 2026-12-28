import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/notes/card_limits.dart';
import 'package:simo_learn/features/notes/notes_cache.dart';
import 'package:simo_learn/features/notes/notes_models.dart' show ReviewKind;
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_auto_cards.dart';
import 'package:simo_learn/features/notes/own_card_formats.dart';
import 'package:simo_learn/features/notes/reading_spots.dart';
import 'package:simo_learn/features/notes/inline_media.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/features/notes/own_quiz.dart';
import 'package:simo_learn/presentation/screens/goals/goal_widgets.dart' show Pressable;
import 'package:simo_learn/presentation/screens/notes/card_limit_sheet.dart';
import 'package:simo_learn/presentation/screens/notes/free_card_sheet.dart' show FreeCardKind;
import 'package:simo_learn/presentation/screens/notes/notes_tab.dart' show openReview;
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/formula_sheet.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_block_view.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_inline.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_reorder_screen.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_sheets.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_voice_sheet.dart';
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';

/// A new note starts with only its title and one empty text block.
List<OwnBlock> starterBlocks() => [OwnBlock(type: OwnBlockType.p)];

/// A student's own note: «جزوه» to read and write it block by block, and
/// «فلش‌کارت‌ها» for the cards made from its blocks.
class OwnNoteScreen extends StatefulWidget {
  const OwnNoteScreen({super.key, required this.noteId, this.startEditing = false, this.initial, this.listed, this.jumpTo, this.jumpToCard, this.reviewing});

  final String noteId;
  final bool startEditing;

  /// The note when the caller already has it (just created, or tests).
  final OwnNote? initial;

  /// The shelf's entry (no blocks): when it was saved tells whether the copy
  /// kept on the phone is current, so it opens without asking the server.
  final OwnNote? listed;

  /// A block to open the note at (from search), blinking for a moment.
  final String? jumpTo;

  /// Like [jumpTo], for the block that made this card (from a review).
  final String? jumpToCard;

  /// Opened from the review of this card: its question stays at the bottom,
  /// with the way back.
  final String? reviewing;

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
  final Map<String, GlobalKey> _keys = {};
  final _title = KitTextController();
  final _scroll = ScrollController();

  /// A block just added from the end row or a gap: opens with the keyboard.
  String? _autofocusId;
  Timer? _autofocusTimer;

  // Saving: one request at a time; a failed one is tried again, and the
  // note is kept on the phone meanwhile.
  bool _saving = false;
  bool _saveAgain = false;
  int _retries = 0;
  Timer? _retryTimer;

  /// While an undo card is up for a delete, saving waits: the server would
  /// otherwise drop the cards and their review history.
  int _holds = 0;

  /// The keyboard bar shows block types (after its «+»).
  static const double _toolsBarHeight = 59;
  bool _heldSave = false;

  // Undo / redo: the whole note after each pause in changes.
  final List<String> _undo = [];
  final List<String> _redo = [];
  String? _snap;
  Timer? _snapTimer;
  final Map<String, String> _imageUrls = {};

  /// The card toggle's one-time hint: shown until it's understood (or the
  /// toggle is used), and only under the first toggle in the note.
  bool _toggleHint = false;

  /// A block just opened from the flashcards tab, outlined for a moment.
  String? _flash;
  Timer? _flashTimer;
  String? _hintFor;

  /// The block whose card button was just turned on: a small bar under it
  /// says so and offers another kind of card, for a few seconds.
  String? _madeFor;
  Timer? _madeTimer;

  /// Text selected while reading a block (for «جای خالیش کن»).
  String _selection = '';
  // New key: students who saw the corner-mark hint still learn the swipe.
  static const _hintKey = 'own_card_swipe_hint_seen';

  /// The empty text block showing the «/» menu, and what was typed after «/».
  String? _slashFor;
  String _slashQuery = '';

  /// The cards' places in the box (null until loaded, or on older servers),
  /// and the flashcards tab's filter: all, today, hard.
  Map<String, OwnCardState>? _states;
  int _filter = 0;

  /// Self-made cards allowed without premium, by kind (empty: no limits),
  /// and the note's cards the server had at the last save, which those
  /// counts include (null until the first answer).
  Map<String, FreeCardLimit> _limits = const {};
  Set<String>? _savedCards;

  /// Voices and pictures: the limits, and how many the student keeps in
  /// their other notes (the server's count less this note's).
  Map<String, FreeCardLimit> _mediaLimits = const {};
  Map<String, int> _mediaElsewhere = const {};

  /// Media blocks as last saved, kept when the server refuses new ones.
  Set<String>? _savedMedia;

  /// «خودت رو بسنج»: the covered parts while it's on (null when off), and
  /// where each one is.
  List<QuizItem>? _quiz;
  final Map<String, QuizMark> _quizMarks = {};

  @override
  void initState() {
    super.initState();
    NotesStore.instance.addListener(_storeChanged);
    NotesStore.instance.openOwnNotes.add(widget.noteId);
    unawaited(ReadingSpots.instance.load().then((_) {
      if (!mounted) return;
      ReadingSpots.instance.opened(widget.noteId);
      _maybeSpot();
    }));
    final given = widget.initial;
    if (given != null) {
      _note = given;
      _title.text = given.title;
      _snapNow();
      _noteShown();
    } else {
      _load();
    }
    _loadHint();
    _loadLimits();
  }

  /// The note is on the screen: go to its place, or be ready to write.
  void _noteShown() {
    _maybeJump();
    _maybeSpot();
    if (!_editing) return;
    // A topic only named so far. The empty text block isn't saved by itself:
    // leaving without writing keeps it «not written yet».
    if (_blocks.isEmpty) {
      _note!.blocks = starterBlocks();
      _unwritten = _title.text.trim();
    }
    _answersBefore ??= _answers();
    if (_blocks.any((b) => b.cards.isNotEmpty)) unawaited(_loadStates());
    final only = _blocks.length == 1 ? _blocks.first : null;
    if (only != null && only.type == OwnBlockType.p && only.isEmpty) _takeKeyboard(only);
  }

  /// The title of a topic opened to write with nothing written yet; null for
  /// every other note, and from the first change on.
  String? _unwritten;

  bool get _nothingWritten => _unwritten != null && _title.text.trim() == _unwritten && _blocks.every((b) => b.isEmpty);

  Timer? _keyboardTimer;

  /// The keyboard for [b], once it is built and again after the page (or a
  /// closing sheet) has settled.
  void _takeKeyboard(OwnBlock b, {bool atEnd = false}) {
    void take() {
      if (!mounted || !_editing || !_blocks.contains(b)) return;
      final state = _keyFor(b.id).currentState;
      if (state is OwnBlockViewState && !state.hasFocus) atEnd ? state.focusEnd() : state.focusFirst();
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => take());
    _keyboardTimer?.cancel();
    _keyboardTimer = Timer(const Duration(milliseconds: 350), take);
  }

  /// Every card's answer when writing began; «تمام» asks once about the ones
  /// that say something else now.
  Map<String, String>? _answersBefore;

  Map<String, String> _answers() => {
        for (final b in _blocks)
          for (final c in b.cards) c.id: c.answer
      };

  // ---------------------------------------------------------------- card limits

  Set<String> _cardIds() => {for (final b in _note?.blocks ?? const <OwnBlock>[]) ...b.cards.map((c) => c.id)};

  Future<void> _loadLimits() async {
    try {
      final limits = await NotesStore.instance.repository?.freeCardLimits();
      if (!mounted || limits == null) return;
      _limits = limits;
      _savedCards ??= _cardIds();
    } catch (_) {
      // The server checks anyway.
    }
    await _loadMediaLimits();
  }

  // ---------------------------------------------------------------- voice and picture limits

  /// Headings and plain text are never counted; every other block is.
  static bool _countedType(OwnBlockType t) => t != OwnBlockType.p && t != OwnBlockType.h2;

  /// What [b] itself counts toward, as the server counts it.
  static List<OwnMediaKind> _blockMedia(OwnBlock b) => [
        if (_countedType(b.type)) OwnMediaKind.block,
        if (b.type == OwnBlockType.voice && b.audio.isNotEmpty) OwnMediaKind.voice,
        if (b.type == OwnBlockType.figure && b.image.isNotEmpty) OwnMediaKind.image,
      ];

  static OwnMediaKind _inlineKind(InlineMedia m) => m is InlineVoice ? OwnMediaKind.voice : OwnMediaKind.image;

  /// What is counted: blocks by their id, voices and photos inside text by
  /// «m:» and their key.
  Set<String> _mediaIds() => {
        for (final b in _blocks) ...[
          if (_blockMedia(b).isNotEmpty) b.id,
          for (final m in b.inlineMedia) 'm:${m.key}',
        ],
      };

  /// The counts of [blocks]; with [only], just what it names.
  Map<String, int> _mediaHere(Iterable<OwnBlock> blocks, {Set<String>? only}) {
    final out = <String, int>{};
    void add(OwnMediaKind k) => out[k.serverKind] = (out[k.serverKind] ?? 0) + 1;
    for (final b in blocks) {
      if (only == null || only.contains(b.id)) _blockMedia(b).forEach(add);
      for (final m in b.inlineMedia) {
        if (only == null || only.contains('m:${m.key}')) add(_inlineKind(m));
      }
    }
    return out;
  }

  /// How many more counted blocks fit; null without a limit.
  int? _blocksLeft() {
    final limit = _mediaLimits[OwnMediaKind.block.serverKind]?.limit;
    if (limit == null) return null;
    final have = (_mediaElsewhere[OwnMediaKind.block.serverKind] ?? 0) + (_mediaHere(_blocks)[OwnMediaKind.block.serverKind] ?? 0);
    return math.max(0, limit - have);
  }

  /// Whether one more [type] block fits (always for headings and text);
  /// [replacing] is the block it takes the place of, if any.
  bool _roomForBlock(OwnBlockType type, {OwnBlock? replacing}) {
    if (!_countedType(type)) return true;
    if (replacing != null && _countedType(replacing.type)) return true;
    return _roomForMedia(OwnMediaKind.block);
  }

  Future<void> _loadMediaLimits() async {
    try {
      final limits = await NotesStore.instance.repository?.ownMediaLimits();
      if (!mounted || limits == null) return;
      // The server counted this note as last saved.
      final saved = _savedMedia ?? _mediaIds();
      final here = _mediaHere(_blocks, only: saved);
      _mediaLimits = limits;
      _mediaElsewhere = {for (final e in limits.entries) e.key: (e.value.used - (here[e.key] ?? 0)).clamp(0, 1 << 30)};
      _savedMedia ??= saved;
    } catch (_) {
      // The server checks anyway.
    }
  }

  /// Whether one more [kind] fits; if not the lock shows.
  bool _roomForMedia(OwnMediaKind kind) {
    final limit = _mediaLimits[kind.serverKind]?.limit;
    if (limit == null) return true;
    final have = (_mediaElsewhere[kind.serverKind] ?? 0) + (_mediaHere(_blocks)[kind.serverKind] ?? 0);
    if (have < limit) return true;
    showMediaLimitSheet(context, kind: kind, limit: limit);
    return false;
  }

  /// The server refused voices or pictures this phone thought would fit:
  /// the ones added since the last save come out, the rest saves.
  Future<void> _overMediaLimit(Object error) async {
    final saved = _savedMedia ?? const <String>{};
    final said = error.toString();
    final kind = said.contains('block')
        ? OwnMediaKind.block
        : said.contains('voice')
            ? OwnMediaKind.voice
            : OwnMediaKind.image;
    setState(() {
      _blocks.removeWhere((b) => _blockMedia(b).contains(kind) && !saved.contains(b.id));
      // Voices or photos put in the text since then come out of it.
      String strip(String t) => t.replaceAllMapped(inlineMediaRe, (m) {
            final media = inlineMediaIn(m[0]!).firstOrNull;
            return media != null && _inlineKind(media) == kind && !saved.contains('m:${media.key}') ? '' : m[0]!;
          });
      for (final b in _blocks) {
        b
          ..text = strip(b.text)
          ..term = strip(b.term)
          ..sub = strip(b.sub)
          ..items = b.items.map(strip).toList()
          ..rows = [for (final r in b.rows) r.map(strip).toList()];
        for (final c in b.cols) {
          c.text = strip(c.text);
        }
      }
    });
    await _loadMediaLimits();
    if (!mounted) return;
    _changed();
    await showMediaLimitSheet(context, kind: kind, limit: _mediaLimits[kind.serverKind]?.limit ?? 10);
  }

  /// The limits with the note's cards not saved yet counted as made.
  Map<String, FreeCardLimit> _limitsNow() {
    final saved = _savedCards ?? _cardIds();
    final pending = <String, int>{};
    for (final b in _note?.blocks ?? const <OwnBlock>[]) {
      for (final c in b.cards) {
        if (!saved.contains(c.id)) pending[c.kind.name] = (pending[c.kind.name] ?? 0) + 1;
      }
    }
    return {for (final e in _limits.entries) e.key: e.value.plus(pending[e.key] ?? 0)};
  }

  /// Whether [cards] (some may be in the note already) fit what the student
  /// may still make; if not the lock shows and nothing should be added.
  bool _roomFor(Iterable<OwnCard> cards) {
    if (_limits.isEmpty) return true;
    final have = _cardIds();
    final wanted = <String, int>{};
    for (final c in cards) {
      if (!have.contains(c.id)) wanted[c.kind.name] = (wanted[c.kind.name] ?? 0) + 1;
    }
    final now = _limitsNow();
    for (final k in FreeCardKind.values) {
      final n = wanted[k.serverKind] ?? 0;
      final left = now[k.serverKind]?.left;
      if (n > 0 && left != null && n > left) {
        showCardLimitSheet(context, kind: k, limits: now, wanted: n, together: false);
        return false;
      }
    }
    return true;
  }

  /// The server refused the save over the limit (this phone's count was
  /// behind): the cards added since the last save come out, the rest saves.
  Future<void> _overLimit() async {
    final saved = _savedCards ?? const <String>{};
    FreeCardKind? kind;
    var taken = 0;
    setState(() {
      for (final b in _blocks) {
        for (final c in b.cards.where((c) => !saved.contains(c.id))) {
          kind ??= FreeCardKind.values.where((k) => k.serverKind == c.kind.name).firstOrNull;
          taken++;
        }
        b.cards = [
          for (final c in b.cards)
            if (saved.contains(c.id)) c
        ];
      }
    });
    await _loadLimits();
    if (!mounted) return;
    _changed();
    if (taken > 0) {
      await showCardLimitSheet(context, kind: kind ?? FreeCardKind.question, limits: _limitsNow(), wanted: taken, together: false);
    }
  }

  Future<void> _loadHint() async {
    try {
      final seen = (await SharedPreferences.getInstance()).getBool(_hintKey) ?? false;
      if (!seen && mounted) setState(() => _toggleHint = true);
    } catch (_) {
      // No storage: no hint.
    }
  }

  void _hintSeen() {
    if (!_toggleHint) return;
    setState(() => _toggleHint = false);
    SharedPreferences.getInstance().then((p) => p.setBool(_hintKey, true)).ignore();
  }

  bool get _offline => NotesStore.instance.offline;

  void _storeChanged() {
    if (mounted) setState(() {});
  }

  void _startEditing() {
    setState(() => _editing = true);
    _answersBefore = _answers();
    if (_answersBefore!.isNotEmpty) unawaited(_loadStates());
  }

  /// Two taps on a block while reading: write right there.
  void _editBlock(OwnBlock b) {
    if (_editing || _quiz != null || !_blocks.contains(b)) return;
    HapticFeedback.selectionClick();
    _startEditing();
    setState(() => _selected = b.id);
    _jumpTo(b.id);
    _takeKeyboard(b, atEnd: true);
  }

  @override
  void dispose() {
    // Leaving commits whatever an undo card was holding back.
    _holds = 0;
    _retryTimer?.cancel();
    _snapTimer?.cancel();
    if ((_saveTimer?.isActive ?? false) || _heldSave || _save == _Save.failed) {
      _saveTimer?.cancel();
      unawaited(_flush());
    }
    _autofocusTimer?.cancel();
    _keyboardTimer?.cancel();
    _flashTimer?.cancel();
    _madeTimer?.cancel();
    NotesStore.instance.openOwnNotes.remove(widget.noteId);
    NotesStore.instance.removeListener(_storeChanged);
    _title.dispose();
    _scroll.dispose();
    NotesStore.instance.changed();
    super.dispose();
  }

  /// The kept copy shows at once. It's asked for again only when the shelf
  /// says the note changed since (written on another phone, say).
  Future<void> _load() async {
    final repo = NotesStore.instance.own;
    if (repo == null) return;
    setState(() => _failed = false);
    await NotesCache.instance.open();
    final kept = OwnNotesRepository.cached(widget.noteId);
    if (kept != null && mounted && _note == null) {
      setState(() {
        _note = kept;
        _title.text = kept.title;
      });
      _snapNow();
      _noteShown();
    }
    // Changes made on this phone that never reached the server win: send them.
    if (kept != null && OwnNotesRepository.hasDraft(widget.noteId)) {
      unawaited(_flush());
      return;
    }
    final listed = widget.listed?.updatedAt ?? '';
    if (kept != null && listed.isNotEmpty && kept.updatedAt == listed) return;
    try {
      final n = await repo.open(widget.noteId);
      NotesStore.instance.reportResult(null);
      // Don't swap the note under someone already changing it.
      if (!mounted || (_note != null && (_editing || _save != _Save.saved))) return;
      setState(() {
        _note = n;
        _title.text = n.title;
      });
      _snapNow();
      _noteShown();
    } catch (error) {
      NotesStore.instance.reportResult(error);
      if (mounted && _note == null) setState(() => _failed = true);
    }
  }

  // ---------------------------------------------------------------- saving

  void _changed() {
    if (_nothingWritten) {
      setState(() {});
      return;
    }
    _unwritten = null;
    setState(() => _save = _Save.saving);
    final note = _note;
    if (note != null) {
      final title = _title.text.trim();
      if (title.isNotEmpty) note.title = title;
      OwnNotesRepository.keepDraft(note);
    }
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 1200), _flush);
    _snapTimer?.cancel();
    _snapTimer = Timer(const Duration(milliseconds: 700), _commitSnap);
  }

  Future<void> _flush() async {
    _saveTimer?.cancel();
    _retryTimer?.cancel();
    final note = _note, repo = NotesStore.instance.own;
    if (note == null || repo == null || _nothingWritten) return;
    if (_holds > 0) {
      _heldSave = true;
      return;
    }
    if (_saving) {
      _saveAgain = true;
      return;
    }
    _saving = true;
    _heldSave = false;
    final title = _title.text.trim();
    if (title.isNotEmpty) note.title = title;
    final resets = _resets.toList();
    final sentCards = _cardIds();
    final sentMedia = _mediaIds();
    try {
      await repo.save(note, reset: resets);
      _resets.removeAll(resets);
      _savedMedia = sentMedia;
      // New cards went in: the server's counts moved.
      final before = _savedCards;
      _savedCards = sentCards;
      if (before != null && sentCards.difference(before).isNotEmpty) unawaited(_loadLimits());
      _retries = 0;
      NotesStore.instance.reportResult(null);
      if (mounted && !_saveAgain && !(_saveTimer?.isActive ?? false)) setState(() => _save = _Save.saved);
    } catch (error) {
      if (isFreeCardLimitError(error) && mounted) {
        _saving = false;
        await _overLimit();
        return;
      }
      if (isFreeMediaLimitError(error) && mounted) {
        _saving = false;
        await _overMediaLimit(error);
        return;
      }
      NotesStore.instance.reportResult(error);
      if (mounted) {
        setState(() => _save = _Save.failed);
        // 3, 6, 12, 24, then every 30 seconds.
        _retryTimer = Timer(Duration(seconds: math.min(30, 3 << math.min(_retries, 4))), _flush);
        _retries++;
      }
    } finally {
      _saving = false;
      if (_saveAgain) {
        _saveAgain = false;
        unawaited(_flush());
      }
    }
  }

  void _hold() => _holds++;

  void _release() {
    if (_holds > 0) _holds--;
    if (_holds == 0 && _heldSave) {
      _heldSave = false;
      unawaited(_flush());
    }
  }

  // ---------------------------------------------------------------- undo

  String _state() => jsonEncode({
        't': _title.text,
        'b': [for (final b in _blocks) b.toJson()],
      });

  void _rememberImages() {
    for (final b in _blocks) {
      if (b.image.isNotEmpty && b.imageUrl != null) _imageUrls[b.image] = b.imageUrl!;
    }
  }

  /// The note as it is now is where undo starts.
  void _snapNow() {
    _snapTimer?.cancel();
    if (_note == null) return;
    _snap = _state();
    _rememberImages();
  }

  /// After a pause in changes: one undo step.
  void _commitSnap() {
    _snapTimer?.cancel();
    if (_note == null) return;
    final now = _state();
    if (_snap != null && now != _snap) {
      _undo.add(_snap!);
      if (_undo.length > 80) _undo.removeAt(0);
      _redo.clear();
    }
    _snap = now;
    _rememberImages();
    if (mounted) setState(() {});
  }

  void _restore(String state) {
    FocusScope.of(context).unfocus();
    final j = jsonDecode(state) as Map<String, dynamic>;
    setState(() {
      _note!.blocks = [
        for (final m in (j['b'] as List)) OwnBlock.fromJson(m as Map<String, dynamic>)..imageUrl = _imageUrls[(m['image'] as String?) ?? ''],
      ];
      _title.text = j['t'] as String? ?? '';
      _selected = null;
      _field = null;
    });
    _snap = state;
    HapticFeedback.selectionClick();
    _changed();
  }

  void _undoStep() {
    _commitSnap();
    if (_undo.isEmpty) return;
    _redo.add(_snap!);
    _restore(_undo.removeLast());
  }

  void _redoStep() {
    _commitSnap();
    if (_redo.isEmpty) return;
    _undo.add(_snap!);
    _restore(_redo.removeLast());
  }

  // ---------------------------------------------------------------- blocks

  List<OwnBlock> get _blocks => _note!.blocks;

  String _heading(OwnBlock b) => headingBefore(_blocks, b);

  GlobalKey _keyFor(String id) => _keys.putIfAbsent(id, GlobalKey.new);

  void _jumpTo(String id) => WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBlock(id, 0));

  /// The list builds blocks only near the screen: a block far away is found
  /// by going through the note from the top a screen at a time.
  void _scrollToBlock(String id, int tries) {
    if (!mounted) return;
    final ctx = _keys[id]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 350), alignment: 0.2, curve: Curves.easeOutCubic);
      return;
    }
    if (tries > 60 || !_scroll.hasClients) return;
    final p = _scroll.position;
    if (tries == 0) {
      _scroll.jumpTo(0);
    } else {
      if (p.pixels >= p.maxScrollExtent) return;
      _scroll.jumpTo(math.min(p.maxScrollExtent, p.pixels + p.viewportDimension * 0.8));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBlock(id, tries + 1));
  }

  bool _jumped = false;

  /// Where the student stopped reading last time: the note opens there, with
  /// an orange dot beside that block (null: from the start).
  String? _spot;
  bool _spotDone = false;

  void _maybeSpot() {
    if (_spotDone || _note == null || widget.jumpTo != null || widget.jumpToCard != null || _editing) return;
    _spotDone = true;
    final id = ReadingSpots.instance.spot(widget.noteId);
    final b = id == null ? null : _blocks.where((b) => b.id == id && !b.isEmpty).firstOrNull;
    if (b == null) return;
    setState(() => _spot = b.id);
    _jumpTo(b.id);
  }

  /// Reading: the block at the top of the screen is remembered when the
  /// scrolling stops; back at the start, nothing is.
  void _rememberSpot() {
    if (_editing || _tab != 0 || _quiz != null || !_scroll.hasClients || _note == null) return;
    if (_scroll.position.pixels < 60) {
      ReadingSpots.instance.setSpot(widget.noteId, null);
      return;
    }
    for (final b in _blocks) {
      final ctx = _keys[b.id]?.currentContext;
      final box = ctx?.findRenderObject();
      if (ctx == null || box is! RenderBox || !box.hasSize) continue;
      final view = Scrollable.maybeOf(ctx)?.context.findRenderObject();
      if (view is! RenderBox) return;
      final top = box.localToGlobal(Offset.zero, ancestor: view).dy;
      if (top + box.size.height > 24) {
        ReadingSpots.instance.setSpot(widget.noteId, b.id);
        return;
      }
    }
  }

  /// Opened from search: show the block once the note is there.
  void _maybeJump() {
    final id = widget.jumpTo, card = widget.jumpToCard;
    if ((id == null && card == null) || _jumped || _note == null) return;
    final b = _blocks.where((b) => id != null ? b.id == id : b.cards.any((c) => c.id == card)).firstOrNull;
    if (b == null) return;
    _jumped = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _openBlock(b);
    });
  }

  Future<void> _addBlock({int? at}) async {
    final type = await showAddBlockSheet(context);
    if (type == null || !mounted) return;
    await _insertBlock(type, at: at);
  }

  /// Adds a [type] block at [at] (or after the selected one, or at the end).
  Future<void> _insertBlock(OwnBlockType type, {int? at}) async {
    var block = OwnBlock.empty(type);
    if (!_roomForBlock(type)) return;
    if (type == OwnBlockType.figure && !_roomForMedia(OwnMediaKind.image)) return;
    if (type == OwnBlockType.voice && !_roomForMedia(OwnMediaKind.voice)) return;
    if (type == OwnBlockType.figure) {
      final picked = await _pickImage();
      if (picked == null) return;
      block = OwnBlock(type: type, image: picked.key, imageUrl: picked.url);
    } else if (type == OwnBlockType.voice) {
      final v = await showOwnVoiceSheet(context);
      if (v == null || !mounted) return;
      block = OwnBlock(type: type, audio: v.key, secs: v.secs, wave: v.wave);
    }
    final index = at ?? (_selected == null ? _blocks.length : _blocks.indexWhere((b) => b.id == _selected) + 1);
    setState(() {
      _blocks.insert(index.clamp(0, _blocks.length), block);
      _selected = block.id;
      if (type != OwnBlockType.figure && type != OwnBlockType.voice) _autofocusId = block.id;
    });
    // Only the first build of the new block takes the keyboard.
    _autofocusTimer?.cancel();
    _autofocusTimer = Timer(const Duration(milliseconds: 600), () => _autofocusId = null);
    _jumpTo(block.id);
    _changed();
    // Autofocus is skipped while another field has the keyboard, so the new
    // block asks for it once built, and again after a closing sheet.
    if (type != OwnBlockType.figure && type != OwnBlockType.voice) {
      void take() {
        if (!mounted || !_blocks.contains(block)) return;
        final state = _keyFor(block.id).currentState;
        if (state is OwnBlockViewState && !state.hasFocus) state.focusFirst();
      }

      WidgetsBinding.instance.addPostFrameCallback((_) {
        take();
        Timer(const Duration(milliseconds: 350), take);
      });
    }
  }

  /// «بیشتر…»: every type, in the big sheet.
  Future<void> _insertMore(int at) async {
    final type = await showAddBlockSheet(context);
    if (type == null || !mounted) return;
    await _insertBlock(type, at: at);
  }

  Future<({String key, String url})?> _pickImage() async {
    final repo = NotesStore.instance.own;
    final source = await showImageSourceSheet(context);
    if (source == null) return null;
    final file = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 85);
    if (file == null || repo == null) return null;
    try {
      final up = await repo.uploadImage(await file.readAsBytes());
      _imageUrls[up.key] = up.url;
      return up;
    } catch (e) {
      if (mounted) showReToast(context, '$e', ReToastType.error);
      return null;
    }
  }

  void _delete(OwnBlock b) {
    final i = _blocks.indexOf(b);
    if (i < 0) return;
    setState(() {
      _blocks.removeAt(i);
      _selected = null;
    });
    HapticFeedback.mediumImpact();
    // No undo card: the top bar's undo brings it back. Its cards wait a
    // little before the save, so an undo right after keeps their history
    // even on servers that drop the cards of deleted blocks.
    if (b.cards.isNotEmpty) {
      _hold();
      Timer(_deleteGrace, _release);
    }
    // One undo step for the delete alone.
    _commitSnap();
    _changed();
  }

  /// How long a deleted block's cards hold the save back.
  static const _deleteGrace = Duration(seconds: 6);

  /// The block handle (or «این بلاک» on the keyboard bar): its menu.
  Future<void> _blockMenu(OwnBlock b) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _selected = b.id;
      _slashFor = null;
    });
    final i = _blocks.indexOf(b);
    if (i < 0) return;
    final action = await showBlockMenuSheet(context, b, canUp: i > 0, canDown: i < _blocks.length - 1);
    if (!mounted || action == null) return;
    switch (action) {
      case BlockAction.addAfter:
        await _addBlock(at: _blocks.indexOf(b) + 1);
      case BlockAction.duplicate:
        _duplicate(b);
      case BlockAction.up:
        _move(b, -1);
      case BlockAction.down:
        _move(b, 1);
      case BlockAction.copy:
        await _copy(_plain(b));
      case BlockAction.delete:
        _delete(b);
      case BlockAction.cards:
        _openCards();
      case BlockAction.sections:
        _openSections();
      case BlockAction.reorder:
        await _reorder();
    }
  }

  /// Backspace in an empty block: it goes, and the cursor moves to the end
  /// of the block before it (or after it, for the first one).
  void _backspaceDelete(OwnBlock b) {
    final i = _blocks.indexOf(b);
    if (i < 0 || _blocks.length < 2) return;
    final near = [..._blocks.sublist(0, i).reversed, ..._blocks.sublist(i + 1)].where((x) => x.type != OwnBlockType.figure && x.type != OwnBlockType.voice).firstOrNull;
    _delete(b);
    if (near == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = _keyFor(near.id).currentState;
      if (state is OwnBlockViewState) state.focusEnd();
    });
  }

  void _move(OwnBlock b, int by) {
    final i = _blocks.indexOf(b);
    final to = i + by;
    if (i < 0 || to < 0 || to >= _blocks.length) return;
    HapticFeedback.selectionClick();
    setState(() {
      _blocks.removeAt(i);
      _blocks.insert(to, b);
      _selected = b.id;
    });
    _changed();
    _jumpTo(b.id);
  }

  /// A copy right under it, without its cards.
  void _duplicate(OwnBlock b) {
    if (!_roomForBlock(b.type)) return;
    if (b.type == OwnBlockType.figure && b.image.isNotEmpty && !_roomForMedia(OwnMediaKind.image)) return;
    if (b.type == OwnBlockType.voice && b.audio.isNotEmpty && !_roomForMedia(OwnMediaKind.voice)) return;
    final json = b.toJson()
      ..remove('id')
      ..remove('cards');
    final copy = OwnBlock.fromJson(json)..imageUrl = b.imageUrl;
    final i = _blocks.indexOf(b);
    setState(() {
      _blocks.insert(i + 1, copy);
      _selected = copy.id;
    });
    _changed();
    _jumpTo(copy.id);
  }

  /// Takes one card out of the box; the undo card can bring it back with its
  /// review history, so saving waits for it.
  void _removeCard(OwnBlock b, OwnCard c) {
    final i = b.cards.indexOf(c);
    if (i < 0) return;
    setState(() => b.cards.removeAt(i));
    _changed();
    _hold();
    _snack('کارت از جعبه رفت', null, 'برگردون', () {
      if (mounted) {
        setState(() => b.cards.insert(i.clamp(0, b.cards.length), c));
        _changed();
      }
      _release();
    }, onClosed: _release);
  }

  Future<void> _reword(OwnBlock b, OwnCard c) async {
    final q = await showRewordSheet(context, c);
    if (q == null || !mounted) return;
    setState(() {
      final i = b.cards.indexWhere((x) => x.id == c.id);
      if (i < 0) return;
      if (q.isEmpty) {
        // Back to the made-up question: rebuild it from the block.
        b.cards[i] = OwnCard(id: c.id, format: c.format, kind: c.kind, param: c.param, front: c.front, back: c.back, image: c.image);
        b.cards = rebuildCards(b, heading: _heading(b));
      } else {
        b.cards[i] = c.withAsk(q);
      }
    });
    _changed();
  }

  /// A dark bar at the bottom with one action, instead of «مطمئنی؟».
  void _snack(String title, String? sub, String action, VoidCallback onAction, {VoidCallback? onClosed}) =>
      showUndoBar(context, title: title, sub: sub, action: action, onAction: onAction, onClosed: onClosed);

  // ---------------------------------------------------------------- cards

  Future<void> _makeCards(OwnBlock b, {Set<int>? words}) async {
    if (b.type == OwnBlockType.h2) return;
    if (b.isEmpty) {
      showReToast(context, 'اول یه چیزی توش بنویس.', ReToastType.info);
      return;
    }
    FocusScope.of(context).unfocus();
    final removed = <String>{};
    _hideMade();
    final choice = await showCardFormatSheet(context, b, heading: _heading(b), removed: removed, words: words, limits: _limitsNow());
    if (!mounted) return;
    if (removed.isNotEmpty) {
      setState(() => b.cards.removeWhere((c) => removed.contains(c.id)));
      _changed();
      if (choice == null) {
        showReToast(context, removed.length > 1 ? '${faNum(removed.length)} کارت از جعبه رفت.' : 'کارتش از جعبه رفت.', ReToastType.info);
      }
    }
    if (choice == null) return;
    final f = choice.format;
    switch (f.input) {
      // Every kind is filled in on the sheet; here it only becomes cards.
      case FormatInput.pick:
        _setCards(b, f, makeCards(b, f, picks: choice.picks, together: choice.together));
      case FormatInput.boxes:
        _setCards(b, f, makeCards(b, f, boxes: choice.boxes, together: choice.together));
      case FormatInput.question:
        _setCards(b, f, [...b.cards.where((c) => c.format == f.key), ...makeCards(b, f, question: choice.question)], replace: false);
      case FormatInput.none:
        _setCards(b, f, makeCards(b, f, heading: _heading(b)));
    }
  }

  bool _setCards(OwnBlock b, CardFormat f, List<OwnCard> cards, {bool replace = true, bool quiet = false}) {
    if (!_roomFor(cards)) return false;
    setState(() {
      b.cards = [...b.cards.where((c) => c.format != f.key), ...cards];
      if (!replace) b.cards = {for (final c in b.cards) c.id: c}.values.toList();
    });
    HapticFeedback.mediumImpact();
    _changed();
    if (!quiet) showReToast(context, cards.length > 1 ? '${faNum(cards.length)} کارت رفت تو جعبه.' : 'کارتش رفت تو جعبه.', ReToastType.success);
    return true;
  }

  /// The bar under a block whose card was just made with one tap.
  void _showMade(OwnBlock b) {
    _madeTimer?.cancel();
    setState(() => _madeFor = b.id);
    _madeTimer = Timer(const Duration(seconds: 6), _hideMade);
  }

  void _hideMade() {
    _madeTimer?.cancel();
    if (_madeFor != null && mounted) setState(() => _madeFor = null);
  }

  /// «جای خالیش کن» on text selected while reading [b]: the card sheet opens
  /// on «جای خالی» with those words chosen.
  void _blankFromSelection(OwnBlock b) {
    final words = selectedWords(pickText(b), _selection);
    if (words.isEmpty) {
      showReToast(context, 'این قسمت تو متن بلاک نیست؛ از خود متن انتخاب کن.', ReToastType.info);
      return;
    }
    _hintSeen();
    _makeCards(b, words: words);
  }

  /// A field of [b] lost focus: its cards follow the new text.
  void _blockEdited(OwnBlock b) {
    if (!_blocks.contains(b)) return;
    setState(() => b.cards = rebuildCards(b, heading: _heading(b)));
    _changed();
  }

  /// After «تمام»: the cards whose answer says something else now, asked
  /// about together. Those never moved up the box have nothing to lose, so
  /// they are left out; small typing fixes don't count.
  Future<void> _askStartOver() async {
    final before = _answersBefore;
    _answersBefore = null;
    if (before == null || _note == null) return;
    final changed = [
      for (final b in _blocks)
        for (final c in b.cards)
          if (before[c.id] case final old? when answerChanged(old, c.answer)) c
    ];
    if (changed.isEmpty) return;
    if (_states == null) await _loadStates();
    final states = _states;
    if (!mounted || _editing || states == null) return;
    final asked = [
      for (final c in changed)
        if ((states[c.id]?.level ?? 1) > 1) (id: c.id, title: c.question, level: states[c.id]!.level)
    ];
    if (asked.isEmpty) return;
    final again = await showStartOverSheet(context, asked);
    if (!mounted || again == null || again.isEmpty) return;
    _resets.addAll(again);
    _changed();
    unawaited(_flush());
  }

  /// Can this block become a card at all?
  bool _cardable(OwnBlock b) => b.type != OwnBlockType.h2 && usableFormats(b, heading: _heading(b)).isNotEmpty;

  /// «کارتش کن» under a block: its usual card straight away when that needs
  /// nothing more, otherwise the card sheet to choose how.
  Future<void> _quickCard(OwnBlock b) async {
    if (b.isEmpty) {
      showReToast(context, 'اول یه چیزی توش بنویس.', ReToastType.info);
      return;
    }
    final usable = usableFormats(b, heading: _heading(b));
    if (usable.isEmpty) return;
    final f = usable.first;
    final made = f.input == FormatInput.none ? makeCards(b, f, heading: _heading(b)) : const <OwnCard>[];
    if (made.isNotEmpty) {
      FocusScope.of(context).unfocus();
      if (_setCards(b, f, made, quiet: true)) _showMade(b);
    } else {
      await _makeCards(b);
    }
  }

  /// A block swiped to the left while reading: into the Leitner box with its
  /// usual card; one that has cards already says so.
  Future<void> _swipeCard(OwnBlock b) async {
    _hintSeen();
    if (b.cards.isNotEmpty) {
      showReToast(context, 'این بخش از قبل در جعبهٔ لایتنر است.', ReToastType.info);
      return;
    }
    await _quickCard(b);
  }

  /// The toggle under a block: on makes its usual card, off takes all its
  /// cards out (with «برگردون», which keeps their review history).
  Future<void> _toggleCards(OwnBlock b) async {
    _hintSeen();
    if (b.cards.isEmpty) {
      await _quickCard(b);
      return;
    }
    // Several cards (and their review history) never go with one tap: the
    // sheet lists them, each with its own «از جعبه درش بیار».
    if (b.cards.length > 1) {
      await _makeCards(b);
      return;
    }
    _hideMade();
    final gone = [...b.cards];
    setState(() => b.cards = []);
    _changed();
    _hold();
    _snack(gone.length > 1 ? '${faNum(gone.length)} کارتش از جعبه رفت' : 'کارتش از جعبه رفت', null, 'برگردون', () {
      if (mounted) {
        setState(() => b.cards = gone);
        _changed();
      }
      _release();
    }, onClosed: _release);
  }

  /// A block's card count: to the flashcards tab.
  void _openCards() {
    FocusScope.of(context).unfocus();
    setState(() {
      _tab = 1;
      _slashFor = null;
    });
    _loadStates();
  }

  // ---------------------------------------------------------------- paste

  void _pasted(OwnBlock b, String text) {
    var made = blocksFromPaste(text);
    if (made.isEmpty) return;
    // Without room for more lists (free limit), they come in as plain text.
    final room = _blocksLeft();
    if (room != null) {
      var left = room;
      made = [
        for (final m in made)
          if (_countedType(m.type) && left-- <= 0) OwnBlock(type: OwnBlockType.p, text: m.items.join('\n')) else m,
      ];
    }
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

  /// «- », «۱. », «# » or a choice from the «/» menu: the empty block
  /// becomes a fresh one of that type, ready to type in.
  Future<void> _replaceWith(OwnBlock b, OwnBlockType to) async {
    final i = _blocks.indexOf(b);
    if (i < 0) return;
    setState(() => _slashFor = null);
    if (!_roomForBlock(to, replacing: b)) return;
    if (to == OwnBlockType.figure || to == OwnBlockType.voice) {
      if (!_roomForMedia(to == OwnBlockType.voice ? OwnMediaKind.voice : OwnMediaKind.image)) return;
      setState(() => _blocks.removeAt(i));
      await _insertBlock(to, at: i);
      return;
    }
    final fresh = OwnBlock.empty(to);
    setState(() {
      _blocks[i] = fresh;
      _selected = fresh.id;
      _autofocusId = fresh.id;
    });
    _autofocusTimer?.cancel();
    _autofocusTimer = Timer(const Duration(milliseconds: 600), () => _autofocusId = null);
    HapticFeedback.selectionClick();
    _changed();
  }

  void _slash(OwnBlock b, String? query) {
    if (query == null) {
      if (_slashFor == b.id) setState(() => _slashFor = null);
      return;
    }
    setState(() {
      _slashFor = b.id;
      _slashQuery = query;
    });
  }

  // ---------------------------------------------------------------- copy

  /// A block as plain text, for the clipboard.
  String _plain(OwnBlock b) {
    final parts = <String>[
      if (b.term.trim().isNotEmpty) '${b.term.trim()}:',
      if (b.text.trim().isNotEmpty) b.text.trim(),
      for (final (i, it) in b.items.where((x) => x.trim().isNotEmpty).indexed) b.type == OwnBlockType.steps ? '${faNum(i + 1)}. ${it.trim()}' : '- ${it.trim()}',
      for (final r in b.rows) r.join(' | '),
      for (final c in b.cols) [c.title, c.text].where((x) => x.trim().isNotEmpty).join(': '),
      if (b.sub.trim().isNotEmpty) b.sub.trim(),
    ];
    return plainText(parts.join(b.type == OwnBlockType.def ? ' ' : '\n'));
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) showReToast(context, 'کپی شد.', ReToastType.success);
  }

  // ---------------------------------------------------------------- card states

  Future<void> _loadStates() async {
    final repo = NotesStore.instance.own;
    if (repo == null || _offline) return;
    try {
      final states = await repo.cardStates(widget.noteId);
      if (mounted) setState(() => _states = states);
    } catch (_) {
      // An older server: the tab shows no filters.
    }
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

  // ---------------------------------------------------------------- quiz

  void _startQuiz() {
    final items = quizItems(_blocks);
    if (items.isEmpty) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _quiz = items;
      _quizMarks.clear();
      _selected = null;
    });
    // The end tells the cards asked today from the ones asked later.
    if (_blocks.any((b) => b.cards.isNotEmpty)) unawaited(_loadStates());
  }

  void _leaveQuiz() => setState(() {
        _quiz = null;
        _quizMarks.clear();
      });

  /// «تموم شد»: how it went, and cards from what wasn't remembered.
  Future<void> _endQuiz() async {
    final items = _quiz;
    if (items == null) return;
    final answered = items.where((q) => _quizMarks[q.id] == QuizMark.remembered || _quizMarks[q.id] == QuizMark.forgot).toList();
    if (answered.isEmpty) {
      _leaveQuiz();
      return;
    }
    final forgot = answered.where((q) => _quizMarks[q.id] == QuizMark.forgot).toList();
    OwnBlock? blockOf(QuizItem q) => _blocks.where((b) => b.id == q.blockId).firstOrNull;
    // The cards of [q] already in the box (empty: it has none yet).
    List<OwnCard> kept(QuizItem q, OwnBlock b) => [
          for (final c in quizCards(q, b, heading: _heading(b)))
            if (b.cards.any((x) => x.id == c.id)) c
        ];
    ForgotPlace place(QuizItem q, OwnBlock b) {
      final cards = kept(q, b);
      if (cards.isEmpty) return ForgotPlace.none;
      final states = _states;
      return states != null && cards.every((c) => states[c.id]?.due ?? true) ? ForgotPlace.today : ForgotPlace.later;
    }

    final picked = await showQuizResultSheet(
      context,
      remembered: answered.length - forgot.length,
      answered: answered.length,
      forgot: [
        for (final q in forgot)
          if (blockOf(q) case final b?) (id: q.id, title: quizItemTitle(q, b, heading: _heading(b)), place: place(q, b)),
      ],
    );
    if (!mounted || picked == null) return;
    _leaveQuiz();
    if (picked.isEmpty) return;
    final back = <String>{};
    final next = <OwnBlock, List<OwnCard>>{};
    for (final q in forgot.where((q) => picked.contains(q.id))) {
      final b = blockOf(q);
      if (b == null) continue;
      back.addAll(kept(q, b).map((c) => c.id));
      // Several items of one block add up.
      final fresh = quizCards(q, b, heading: _heading(b));
      next[b] = {
        for (final c in [...?next[b], ...withQuizCards(b, fresh)]) c.id: c
      }.values.toList();
    }
    if (!_roomFor(next.values.expand((c) => c))) return;
    setState(() {
      for (final MapEntry(key: b, value: cards) in next.entries) {
        b.cards = cards;
      }
    });
    HapticFeedback.mediumImpact();
    _changed();
    if (back.isNotEmpty) {
      try {
        await NotesStore.instance.own!.reviewToday(widget.noteId, back.toList());
        NotesStore.instance.changed();
        unawaited(_loadStates());
      } catch (_) {
        if (mounted) showReToast(context, 'برگرداندن کارت‌ها به مرور امروز ناموفق بود. دوباره امتحان کنید.', ReToastType.error);
        return;
      }
    }
    if (!mounted) return;
    showReToast(context, '${faNum(picked.length)} کارت به مرور اضافه شد.', ReToastType.success);
  }

  /// «ساخت کارت از این جزوه»: several blocks at once, each with its usual
  /// kind of card.
  Future<void> _pickBlocks(List<AutoCards> options) async {
    final picked = await showBlockPickSheet(context, options);
    if (!mounted || picked == null || picked.isEmpty) return;
    final chosen = options.where((o) => picked.contains(o.block.id) && _blocks.contains(o.block)).toList();
    final cards = [for (final o in chosen) ...o.cards];
    if (cards.isEmpty || !_roomFor(cards)) return;
    setState(() {
      for (final o in chosen) {
        o.block.cards = [...o.block.cards, ...o.cards];
      }
    });
    HapticFeedback.mediumImpact();
    _changed();
    showReToast(context, '${faNum(cards.length)} کارت به جعبهٔ شما اضافه شد.', ReToastType.success);
  }

  Widget _quizProgress() {
    final total = _quiz!.length;
    final done = _quiz!.where((q) => _quizMarks[q.id] == QuizMark.remembered || _quizMarks[q.id] == QuizMark.forgot).length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Row(children: [
        NText('${faNum(done)} از ${faNum(total)}', size: 12.5, weight: 900, maxLines: 1),
        const SizedBox(width: 10),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: total == 0 ? 0 : done / total),
              duration: const Duration(milliseconds: 250),
              builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 8, backgroundColor: const ThemeColor(0xFFE9E9EF, 0xFF2A3152), color: AppColors.black1),
            ),
          ),
        ),
      ]),
    );
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final note = _note;
    final theme = Theme.of(context);
    return Theme(
      // Text handles and selection in the app's orange, like the cursor.
      data: theme.copyWith(
        textSelectionTheme: theme.textSelectionTheme.copyWith(
          cursorColor: AppColors.primary,
          selectionColor: const Color(0x55FFB599),
          selectionHandleColor: AppColors.primary,
        ),
      ),
      // Back while writing ends writing (like the ✓), it does not leave the note.
      child: PopScope(
        canPop: !(_editing && _tab == 0),
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _editing) _finishWriting();
        },
        child: Scaffold(
          backgroundColor: Kit.paper,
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
                              // Writing is one page: the switch to the cards shows only when reading
                              // (or after a block's card count opened the cards, to get back).
                              if (_quiz != null) _quizProgress() else if (!_editing || _tab != 0) _segment(note),
                              // While typing the page ends above the tools bar, not under it.
                              Expanded(
                                child: Padding(
                                  padding: EdgeInsets.only(bottom: _field != null ? _toolsBarHeight : 0),
                                  child: _tab == 0 ? _noteTab(note) : _cardsTab(note),
                                ),
                              ),
                            ]),
                          ),
                          ..._bottom(note),
                        ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _top(OwnNote note) {
    final (IconData? icon, String status, Color color) = switch (_save) {
      _Save.saved => (Icons.check_rounded, 'ذخیره شد', kRightInk),
      _Save.saving => (null, 'ذخیره…', AppColors.gray),
      _Save.failed => (Icons.cloud_off_rounded, 'فقط رو گوشیت', Kit.yellowInk),
    };
    final writing = _editing && _tab == 0;
    final statusLine = Semantics(
      liveRegion: true,
      child: Row(children: [
        if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 3)],
        Flexible(child: NText(status, size: 11.5, weight: 700, color: color, maxLines: 1)),
      ]),
    );
    // Writing: the right-hand button (where «برگشت» sits when reading) is
    // «تمام», in orange: it ends writing. The page's title is right under
    // the bar, so the bar says what is going on instead.
    if (writing) return _writingTop(statusLine);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Row(children: [
        NRoundButton(label: 'برگشت', icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).maybePop()),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            NText(note.title, size: 15, weight: 900, maxLines: 1),
            statusLine,
          ]),
        ),
        if (_quiz != null)
          Semantics(
            button: true,
            container: true,
            child: Pressable(
              onTap: _leaveQuiz,
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: AppColors.whiteSec,
                  borderRadius: BorderRadius.circular(100),
                  border: Border.all(color: const ThemeColor(0xFFDDDDE6, 0xFF2A3152), width: 1.5),
                ),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.close_rounded, size: 17, color: AppColors.black1),
                  SizedBox(width: 6),
                  NText('بیرون', size: 13, weight: 900, maxLines: 1),
                ]),
              ),
            ),
          )
        else if (!_editing && _tab == 0)
          Semantics(
            button: true,
            container: true,
            child: Pressable(
              onTap: _startEditing,
              child: Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.whiteSec,
                  borderRadius: BorderRadius.circular(100),
                  border: Border.all(color: const ThemeColor(0xFFDDDDE6, 0xFF2A3152), width: 1.5),
                ),
                child: const Icon(Icons.edit_outlined, size: 20, color: AppColors.black1, semanticLabel: 'ویرایش'),
              ),
            ),
          ),
      ]),
    );
  }

  void _finishWriting() {
    // The block being typed in hasn't been left yet: its cards follow now.
    final at = _blocks.where((b) => b.id == _selected).firstOrNull;
    if (at != null && at.cards.isNotEmpty) at.cards = rebuildCards(at, heading: _heading(at));
    FocusScope.of(context).unfocus();
    setState(() {
      _editing = false;
      _selected = null;
      _slashFor = null;
    });
    _saveTimer?.cancel();
    _flush();
    unawaited(_askStartOver());
  }

  Widget _writingTop(Widget statusLine) {
    final canUndo = _undo.isNotEmpty || (_snapTimer?.isActive ?? false);
    final canRedo = _redo.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Row(children: [
        Semantics(
          button: true,
          container: true,
          label: 'تمام؛ بیرون رفتن از نوشتن',
          excludeSemantics: true,
          child: Pressable(
            key: const ValueKey('own-done'),
            onTap: _finishWriting,
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: Color(0xFFB8361A), offset: Offset(0, 3))],
              ),
              child: const Icon(Icons.check_rounded, size: 24, color: Colors.white),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const NText('در حال نوشتن', size: 14, weight: 900, maxLines: 1),
            statusLine,
          ]),
        ),
        // Undo and redo together in one pill: the usable one dark, the
        // other a gray that still reads. Right to left like the page.
        Container(
          height: 44,
          decoration: BoxDecoration(color: const ThemeColor(0xFFF2F2F6, 0xFF141930), borderRadius: BorderRadius.circular(100)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
              tooltip: 'یه قدم برگرد',
              constraints: const BoxConstraints(minWidth: 42, minHeight: 44),
              padding: EdgeInsets.zero,
              onPressed: canUndo ? _undoStep : null,
              icon: Icon(Icons.undo_rounded, size: 21, color: canUndo ? AppColors.black1 : const ThemeColor(0xFFB9BBC7, 0xFF5B6384)),
            ),
            Container(width: 1, height: 20, color: const ThemeColor(0xFFDDDEE6, 0xFF2A3152)),
            IconButton(
              tooltip: 'دوباره',
              constraints: const BoxConstraints(minWidth: 42, minHeight: 44),
              padding: EdgeInsets.zero,
              onPressed: canRedo ? _redoStep : null,
              icon: Icon(Icons.redo_rounded, size: 21, color: canRedo ? AppColors.black1 : const ThemeColor(0xFFB9BBC7, 0xFF5B6384)),
            ),
          ]),
        ),
      ]),
    );
  }

  /// «مرتب کردن»: every block as one line, to drag around. Moves apply
  /// at once, each one an undo step.
  Future<void> _reorder() async {
    setState(() {
      _selected = null;
      _slashFor = null;
    });
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => OwnReorderScreen(
        blocks: _blocks,
        plain: _plain,
        onMoved: () {
          _commitSnap();
          _changed();
          if (mounted) setState(() {});
        },
      ),
    ));
  }

  void _openSections() {
    final at = _blocks.indexWhere((b) => b.id == _selected);
    final sections = sectionsOf(_blocks);
    final current = at < 0 ? null : sections.indexWhere((x) => at >= x.start && at < x.end);
    showSectionsSheet(
      context,
      blocks: _blocks,
      current: current,
      onJump: (i) {
        setState(() => _selected = _blocks[i].id);
        _jumpTo(_blocks[i].id);
      },
      onMove: _moveSection,
      onAdd: () => _insertBlock(OwnBlockType.h2, at: _blocks.length),
    );
  }

  Widget _segment(OwnNote note) {
    Widget tab(int i, Widget icon, String label, {int? count}) => Expanded(
          child: GestureDetector(
            onTap: () {
              FocusScope.of(context).unfocus();
              setState(() {
                _tab = i;
                _slashFor = null;
              });
              if (i == 1) _loadStates();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 42,
              decoration: BoxDecoration(color: _tab == i ? AppColors.inverse : Colors.transparent, borderRadius: BorderRadius.circular(100)),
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
      decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(100), boxShadow: notesSoftShadow),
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
    _hintFor = _toggleHint && !_editing ? _blocks.where((b) => _cardable(b) && !b.isEmpty).firstOrNull?.id : null;
    for (var i = 0; i < _blocks.length; i++) {
      final b = _blocks[i];
      if (!_editing && b.isEmpty) continue;
      final hIndex = b.type == OwnBlockType.h2 ? headings++ : 0;
      children.add(KeyedSubtree(
        key: ValueKey(b.id),
        child: _blockTile(b, i, hIndex, isLead: i == firstText && i <= 1 && _blocks.length > 2),
      ));
    }
    final header = Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: KitTitle(
        child: _editing
            ? KitBidiTap(
                child: TextField(
                controller: _title,
                textDirection: TextDirection.rtl,
                style: Kit.style(size: 27, weight: 1000, height: 1.5),
                maxLength: 80,
                decoration:
                    InputDecoration(border: InputBorder.none, isCollapsed: true, counterText: '', hintText: 'عنوان', hintStyle: Kit.style(size: 27, weight: 1000, color: Kit.ghost, height: 1.5)),
                onChanged: (_) => _changed(),
              ))
            : Text(note.title, style: Kit.style(size: 27, weight: 1000, height: 1.5)),
      ),
    );
    final padding = EdgeInsets.fromLTRB(18, 14, 18, _editing ? 160 : 120);
    return KitPaper(
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () {
          FocusScope.of(context).unfocus();
          setState(() {
            _selected = null;
            _slashFor = null;
          });
        },
        // One list for editing and for picking words, so the place stays.
        child: _editing
            ? ReorderableListView(
                scrollController: _scroll,
                padding: padding,
                header: header,
                buildDefaultDragHandles: false,
                footer: _NextBlockRow(
                  onWrite: () => _insertBlock(OwnBlockType.p, at: _blocks.length),
                  onMore: () => _insertMore(_blocks.length),
                ),
                proxyDecorator: (child, _, a) => AnimatedBuilder(
                  animation: a,
                  child: child,
                  builder: (context, child) => Transform.rotate(
                    angle: -0.025 * a.value,
                    child: Material(color: Colors.transparent, elevation: 14 * a.value, shadowColor: const Color(0x5523232B), child: child),
                  ),
                ),
                // A lifted block takes no typing; its field lets go of the keyboard.
                onReorderStart: (_) => FocusScope.of(context).unfocus(),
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
            : NotificationListener<ScrollEndNotification>(
                onNotification: (_) {
                  _rememberSpot();
                  return false;
                },
                child: ListView(controller: _scroll, padding: padding, children: [header, ...children]),
              ),
      ),
    );
  }

  /// Blocks whose own taps do something (a picture, a voice, a test).
  static const _noDoubleTap = {OwnBlockType.figure, OwnBlockType.voice, OwnBlockType.test};

  Widget _blockTile(OwnBlock b, int index, int headingIndex, {required bool isLead}) {
    final selected = _editing && _selected == b.id;
    final working = _editing;
    final typing = selected && _field != null;
    final view = OwnBlockView(
      key: _keyFor(b.id),
      block: b,
      editing: working,
      headingIndex: headingIndex,
      isLead: isLead,
      autofocus: _autofocusId == b.id,
      selected: selected,
      onChanged: _changed,
      onFieldFocus: (c) => setState(() {
        _field = c;
        _selected = b.id;
      }),
      onFieldBlur: (c) {
        if (identical(_field, c)) {
          setState(() {
            _field = null;
          });
        }
      },
      onLeave: () {
        if (_slashFor == b.id) setState(() => _slashFor = null);
        _blockEdited(b);
      },
      quiz: _quiz == null ? null : [for (final q in _quiz!.where((q) => q.blockId == b.id)) (q, _quizMarks[q.id] ?? QuizMark.hidden)],
      onQuizTap: (id) => setState(() => _quizMarks[id] = QuizMark.open),
      onQuizAnswer: (id, remembered) => setState(() => _quizMarks[id] = remembered ? QuizMark.remembered : QuizMark.forgot),
      onPaste: (text) => _pasted(b, text),
      onBackspaceEmpty: _blocks.length > 1 ? () => _backspaceDelete(b) : null,
      onNewBlockAfter: () => _insertBlock(OwnBlockType.p, at: _blocks.indexOf(b) + 1),
      onShortcut: (t) => _replaceWith(b, t),
      onSlash: b.type == OwnBlockType.p ? (q) => _slash(b, q) : null,
      onPickImage: () async {
        if (!_roomForMedia(OwnMediaKind.image)) return;
        final p = await _pickImage();
        if (p == null) return;
        setState(() => (b
          ..image = p.key
          ..imageUrl = p.url));
        _changed();
      },
      onRecordVoice: () async {
        if (!_roomForMedia(OwnMediaKind.voice)) return;
        final v = await showOwnVoiceSheet(context);
        if (v == null || !mounted) return;
        setState(() => (b
          ..audio = v.key
          ..secs = v.secs
          ..wave = v.wave));
        _changed();
      },
    );
    final reading = !_editing && _quiz == null;
    final pill = reading && _cardable(b) && !b.isEmpty;
    // Reading: text of a block that can hide words is selectable, with
    // «جای خالیش کن» in the menu over it.
    final content = reading && !_noDoubleTap.contains(b.type) ? _DoubleTap(onDoubleTap: () => _editBlock(b), child: view) : view;
    final Widget body = reading && usableFormats(b).any((f) => f.input == FormatInput.pick)
        ? SelectionArea(
            onSelectionChanged: (c) => _selection = c?.plainText ?? '',
            contextMenuBuilder: (context, st) => kitSelectionMenu(context, st.contextMenuAnchors, [
              KitMenuButton.text('جای خالیش کن', color: AppColors.primary, onTap: () {
                st.hideToolbar();
                _blankFromSelection(b);
              }),
              for (final i in st.contextMenuButtonItems)
                if (i.type == ContextMenuButtonType.copy) KitMenuButton.text('کپی', onTap: i.onPressed),
            ]),
            child: content,
          )
        : content;
    // Writing: every other block has a faint dashed outline with its kind
    // on the edge, so each one's start and end show.
    final faint = working && !selected && _flash != b.id;
    final stack = Stack(clipBehavior: Clip.none, children: [
      Padding(
        // Reading: room under the block for its card mark.
        padding: EdgeInsets.only(bottom: pill ? 10 : 0),
        child: CustomPaint(
          key: faint ? ValueKey('faint-block-${b.id}') : null,
          foregroundPainter: faint ? _FaintOutline(b.type.label) : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: selected || _flash == b.id ? AppColors.primary : Colors.transparent, width: 2),
            ),
            child: body,
          ),
        ),
      ),
      // Where the student stopped reading last time.
      if (!_editing && _spot == b.id)
        PositionedDirectional(
          start: -12,
          top: 14,
          child: Container(
            key: const ValueKey('reading-spot'),
            width: 11,
            height: 11,
            decoration: BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
              border: Border.all(color: Kit.paper, width: 2.5),
            ),
          ),
        ),
      // Reading: the block's cards, small in its lower left corner (where a
      // right-to-left line leaves room), never a column of its own. Only a
      // block already in the box has one; a swipe to the left puts it there.
      if (pill && b.cards.isNotEmpty)
        PositionedDirectional(
          end: 0,
          bottom: 0,
          child: _CardMark(
            key: ValueKey('card-mark-${b.id}'),
            count: b.cards.length,
            onTap: () => b.cards.isEmpty ? _toggleCards(b) : _makeCards(b),
            onLongPress: () => _makeCards(b),
          ),
        ),
    ]);
    final Widget row = working
        // Writing: a column on the left for the handle of the block being
        // worked on (tap = menu, hold and drag = move).
        ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: GestureDetector(onTap: () => setState(() => _selected = b.id), child: stack)),
            SizedBox(width: 38, child: selected ? _BlockGrip(index: index, onTap: () => _blockMenu(b)) : null),
          ])
        // Reading: swiped to the left, the block goes into the Leitner box.
        : pill
            ? _SwipeToCard(
                key: ValueKey('swipe-card-${b.id}'),
                inBox: b.cards.isNotEmpty,
                demo: _hintFor == b.id,
                onSwiped: () => _swipeCard(b),
                child: stack,
              )
            : stack;
    Widget tile = Padding(
      padding: EdgeInsets.only(bottom: pill ? 4 : 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Cards are only made while reading, with the button beside the block.
        row,
        if (pill && _hintFor == b.id) _ToggleHint(onOk: _hintSeen),
        if (pill && _madeFor == b.id && b.cards.isNotEmpty)
          _MadeBar(
            format: formatByKey(b.type, b.cards.first.format)?.label ?? '',
            onChange: usableFormats(b, heading: _heading(b)).length > 1 ? () => _makeCards(b) : null,
          ),
        // Writing shows no card labels: the count is in the handle's menu.
        if (_slashFor == b.id && working)
          _SlashMenu(
            query: _slashQuery,
            onPick: (t) => _replaceWith(b, t),
          ),
      ]),
    );
    // Long press drags the block, except in the block being typed in: there
    // it selects text and pastes.
    if (working && !typing) tile = ReorderableDelayedDragStartListener(index: index, child: tile);
    return tile;
  }

  /// «ویس»: records one and puts it where the caret is.
  Future<void> _putVoice(KitTextController field) async {
    if (!_roomForMedia(OwnMediaKind.voice)) return;
    final v = await showOwnVoiceSheet(context);
    if (v == null || !mounted) return;
    field.putMedia(InlineVoice(v.key, secs: v.secs, wave: v.wave));
  }

  /// «عکس»: picks one and puts it where the caret is, small inside the line.
  Future<void> _putPhoto(KitTextController field) async {
    if (!_roomForMedia(OwnMediaKind.image)) return;
    final p = await _pickImage();
    if (p == null || !mounted) return;
    field.putMedia(InlinePhoto(p.key));
  }

  /// The bar while a voice or photo in the text is selected.
  Widget _mediaBar(KitTextController field, TextRange range, InlineMedia media) {
    Widget choice(String key, String text, bool on, VoidCallback onTap) => _Tool(
          key: ValueKey(key),
          background: on ? AppColors.inverse : AppColors.gray1,
          onTap: onTap,
          child: NText(text, size: 12.5, weight: 900, color: on ? Colors.white : AppColors.black1, maxLines: 1),
        );
    return Row(children: [
      if (media is InlinePhoto) ...[
        choice('photo-inline', 'داخل متن', !media.block, () => field.setMedia(range, media.withBlock(false))),
        choice('photo-block', 'بلاک', media.block, () => field.setMedia(range, media.withBlock(true))),
        _Tool(
          label: 'دیدن عکس',
          onTap: () => showPhotoViewer(context, ownMediaUrl(media.key)),
          child: const Icon(Icons.open_in_full_rounded, size: 19, color: AppColors.black1),
        ),
      ] else if (media is InlineVoice)
        SizedBox(height: 44, child: Center(child: InlineVoiceChip(voice: media))),
      const Spacer(),
      _Tool(
        key: const ValueKey('media-delete'),
        label: media is InlineVoice ? 'حذف ویس' : 'حذف عکس',
        onTap: () {
          HapticFeedback.selectionClick();
          field.setMedia(range, null);
        },
        child: const NText('حذف', size: 12.5, weight: 900, color: AppColors.errorColor, maxLines: 1),
      ),
    ]);
  }

  /// Back from the review: the note may have been changed in a second copy
  /// of this page, opened from one of its cards.
  void _afterReview() {
    NotesStore.instance.openOwnNotes.add(widget.noteId);
    final kept = OwnNotesRepository.cached(widget.noteId), note = _note;
    unawaited(_loadStates());
    if (kept == null || note == null || _editing || _save != _Save.saved || kept.updatedAt == note.updatedAt) return;
    setState(() {
      _note = kept;
      _title.text = kept.title;
    });
    _undo.clear();
    _redo.clear();
    _savedCards = _cardIds();
    _savedMedia = _mediaIds();
    _snapNow();
  }

  List<Widget> _bottom(OwnNote note) {
    final reviewing = widget.reviewing;
    if (reviewing != null && !_editing && _quiz == null) {
      return [
        Positioned(
          left: 16,
          right: 16,
          bottom: 16 + MediaQuery.paddingOf(context).bottom,
          child: _BackToReview(question: reviewing, onTap: () => Navigator.of(context).maybePop()),
        ),
      ];
    }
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
                  if (_offline) {
                    showReToast(context, 'مرور به اینترنت نیاز دارد؛ وقتی وصل شد، بزنید.', ReToastType.info);
                    return;
                  }
                  await _flush();
                  if (!mounted) return;
                  await openReview(context, noteId: note.id);
                  if (mounted) _afterReview();
                },
              ),
            ),
          ),
      ];
    }
    // Reading: «ویرایش» is in the top bar, where «تموم شد» shows later.
    // The bottom has «خودت رو بسنج», or its «تموم شد» while it's on.
    if (!_editing) {
      final on = _quiz != null;
      if (!on && quizItems(_blocks).isEmpty) return const [];
      return [
        Positioned(
          left: 0,
          right: 0,
          bottom: 28,
          child: Center(
            child: _QuizButton(on: on, onTap: on ? _endQuiz : _startQuiz),
          ),
        ),
      ];
    }
    final field = _field;
    if (field != null) {
      // Writing: «+» (a block under this one), formula, voice and photo on
      // the right, the block menu and closing the keyboard on the left. Bold
      // and highlight are on the menu over selected text, as in other
      // editors. Cards are made while reading. With a voice or photo
      // selected, the bar holds what can be done with it.
      final current = _blocks.where((x) => x.id == _selected).firstOrNull;
      final row = _AfterBuild(
        listenable: field,
        builder: (context) {
          final picked = field.selectedMedia;
          if (picked != null) return _mediaBar(field, picked.range, picked.media);
          return Row(children: [
            if (current != null)
              _Tool(
                label: 'بلاک تازه زیر این',
                background: AppColors.primary,
                onTap: () {
                  HapticFeedback.selectionClick();
                  _insertMore(_blocks.indexOf(current) + 1);
                },
                child: const Icon(Icons.add_rounded, size: 24, color: Colors.white),
              ),
            _Tool(
              key: const ValueKey('tool-formula'),
              label: 'فرمول',
              onTap: () => editFormulaIn(context, field),
              // Σ never mirrors.
              child: const Directionality(textDirection: TextDirection.ltr, child: Icon(Icons.functions_rounded, size: 21, color: AppColors.black1)),
            ),
            _Tool(
              key: const ValueKey('tool-voice'),
              label: 'ویس، همین‌جای متن',
              onTap: () => _putVoice(field),
              child: const Icon(Icons.mic_none_rounded, size: 21, color: AppColors.black1),
            ),
            _Tool(
              key: const ValueKey('tool-photo'),
              label: 'عکس، همین‌جای متن',
              onTap: () => _putPhoto(field),
              child: const Icon(Icons.image_outlined, size: 21, color: AppColors.black1),
            ),
            const Spacer(),
            if (current != null)
              _Tool(
                label: 'این بلاک',
                onTap: () => _blockMenu(current),
                child: const Icon(Icons.more_vert_rounded, size: 22, color: AppColors.black1),
              ),
            _Tool(label: 'بستن کیبورد', background: AppColors.inverse, onTap: () => FocusScope.of(context).unfocus(), child: const Icon(Icons.keyboard_hide_outlined, size: 20, color: Colors.white)),
          ]);
        },
      );
      return [
        Positioned(
          left: 0,
          right: 0,
          // The page already ends at the keyboard (the scaffold makes room).
          bottom: 0,
          child: Container(
            height: _toolsBarHeight,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: const BoxDecoration(color: AppColors.whiteSec, border: Border(top: BorderSide(color: ThemeColor(0xFFEEEFF3, 0xFF2A3152)))),
            child: row,
          ),
        ),
      ];
    }
    // Not typing: a block's tools are in its handle's menu; adding is the
    // row after the last block.
    return const [];
  }

  Widget _cardsTab(OwnNote note) {
    final states = _states;
    // A card the box doesn't know yet was just made: it's asked today.
    bool due(OwnCard c) => states?[c.id]?.due ?? true;
    bool hard(OwnCard c) => states?[c.id]?.hard ?? false;
    final sections = sectionsOf(_blocks);
    final all = <(String, OwnBlock, OwnCard)>[
      for (final sec in sections)
        for (final b in _blocks.sublist(sec.start, sec.end))
          for (final c in b.cards) (sections.length > 1 || _blocks.any((x) => x.type == OwnBlockType.h2) ? sec.title : '', b, c)
    ];
    final today = all.where((r) => due(r.$3)).length;
    final hardCount = all.where((r) => hard(r.$3)).length;
    final shown = switch (states == null ? 0 : _filter) {
      1 => all.where((r) => due(r.$3)).toList(),
      2 => all.where((r) => hard(r.$3)).toList(),
      _ => all,
    };
    final children = <Widget>[];
    final without = blocksWithoutCards(_blocks);
    if (without.isNotEmpty) {
      children.add(_MakeCardsRow(count: without.length, onTap: () => _pickBlocks(without)));
      children.add(const SizedBox(height: 14));
    }
    if (all.isEmpty) {
      children.add(Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(22), boxShadow: notesSoftShadow),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          NText('هنوز کارتی نساخته‌اید', size: 15, weight: 900),
          SizedBox(height: 4),
          NText('هنگام خواندن جزوه، هر بخش را به چپ بکشید تا به جعبهٔ شما اضافه شود.', size: 13, weight: 600, color: AppColors.gray, height: 1.8),
        ]),
      ));
    } else {
      if (states != null) {
        Widget chip(int i, String label, int n) {
          final on = _filter == i;
          return Semantics(
            button: true,
            selected: on,
            container: true,
            child: GestureDetector(
              onTap: () => setState(() => _filter = i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(color: on ? AppColors.inverse : AppColors.whiteSec, borderRadius: BorderRadius.circular(100)),
                child: Center(widthFactor: 1, child: NText('$label ${faNum(n)}', size: 13.5, weight: 900, color: on ? Colors.white : AppColors.black1, maxLines: 1)),
              ),
            ),
          );
        }

        children.add(Wrap(spacing: 8, runSpacing: 8, children: [
          chip(0, 'همه', all.length),
          chip(1, 'امروز', today),
          chip(2, 'سخت‌ها', hardCount),
        ]));
        children.add(const SizedBox(height: 8));
      }
      if (shown.isEmpty) {
        children.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: NText(_filter == 1 ? 'امروز کارتی از این جزوه نوبتش نیست.' : 'کارت سختی نداری. آفرین!', size: 13.5, weight: 700, color: AppColors.gray, align: TextAlign.center),
        ));
      }
      String? last;
      for (final (title, b, c) in shown) {
        if (title.isNotEmpty && title != last) {
          children.add(Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
            child: NText(title, size: 15, weight: 1000, color: const ThemeColor(0xFF6B6B74, 0xFFA5ACCB), maxLines: 1),
          ));
        } else {
          children.add(const SizedBox(height: 10));
        }
        last = title;
        children.add(_CardTile(
          block: b,
          card: c,
          due: states != null && due(c),
          onMore: () => _cardMenu(b, c),
        ));
      }
    }
    return KitPaper(
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 120), children: children),
    );
  }

  /// From a card to the block it came from, in the note.
  /// The note stays as it was (reading, or writing); the block blinks orange.
  void _openBlock(OwnBlock b) {
    setState(() {
      _tab = 0;
      if (_editing) _selected = b.id;
      _flash = b.id;
    });
    _flashTimer?.cancel();
    _flashTimer = Timer(Duration(milliseconds: widget.reviewing == null ? 1600 : 4000), () {
      if (mounted) setState(() => _flash = null);
    });
    _jumpTo(b.id);
  }

  Future<void> _cardMenu(OwnBlock b, OwnCard c) async {
    final choice = await showCardMenuSheet(context, canReword: c.canReword);
    if (!mounted || choice == null) return;
    switch (choice) {
      case 0:
        _openBlock(b);
      case 1:
        await _reword(b, c);
      case 2:
        _removeCard(b, c);
    }
  }
}

/// Beside a block (left of its top), while reading: the Leitner box button, white
/// when the block has no cards, green when it is in the flashcards (and the
/// box). A long press picks another kind of card.
/// A block's cards, small in its lower left corner: a faint dashed card
/// when it has none (a tap makes its usual card), a little pile with the
/// count when it has some (a tap lists them).
/// Rebuilds when [listenable] changes, but never in the middle of a build
/// (a field's controller can change while the page builds).
class _AfterBuild extends StatefulWidget {
  const _AfterBuild({required this.listenable, required this.builder});

  final Listenable listenable;
  final WidgetBuilder builder;

  @override
  State<_AfterBuild> createState() => _AfterBuildState();
}

class _AfterBuildState extends State<_AfterBuild> {
  bool _queued = false;

  @override
  void initState() {
    super.initState();
    widget.listenable.addListener(_changed);
  }

  @override
  void didUpdateWidget(_AfterBuild old) {
    super.didUpdateWidget(old);
    if (old.listenable != widget.listenable) {
      old.listenable.removeListener(_changed);
      widget.listenable.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (_queued) return;
    _queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _queued = false;
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

/// Two quick taps on [child]. It only listens, so single taps, selecting
/// text and swipes inside keep working with no delay.
class _DoubleTap extends StatefulWidget {
  const _DoubleTap({required this.onDoubleTap, required this.child});

  final VoidCallback onDoubleTap;
  final Widget child;

  @override
  State<_DoubleTap> createState() => _DoubleTapState();
}

class _DoubleTapState extends State<_DoubleTap> {
  Offset? _down, _first;
  Timer? _wait;

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  void _up(PointerUpEvent e) {
    final down = _down, first = _first;
    _down = null;
    // Moved: a scroll or a swipe.
    if (down == null || (e.position - down).distance > 18) return;
    _wait?.cancel();
    if (first != null && (e.position - first).distance < 60) {
      _first = null;
      widget.onDoubleTap();
      return;
    }
    _first = e.position;
    _wait = Timer(const Duration(milliseconds: 300), () => _first = null);
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (e) => _down = e.position,
        onPointerCancel: (_) => _down = null,
        onPointerUp: _up,
        child: widget.child,
      );
}

/// At the bottom of a note opened from a review: the card's question and the
/// way back to it.
class _BackToReview extends StatelessWidget {
  const _BackToReview({required this.question, required this.onTap});

  final String question;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: 'برگشت به مرور، $question',
      excludeSemantics: true,
      child: Pressable(
        key: const ValueKey('back-to-review'),
        onTap: onTap,
        child: Container(
          height: 56,
          padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 0),
          decoration: BoxDecoration(
            color: AppColors.inverse,
            borderRadius: BorderRadius.circular(100),
            boxShadow: const [BoxShadow(color: Color(0x3323232B), blurRadius: 20, offset: Offset(0, 8))],
          ),
          child: Row(children: [
            const Icon(Icons.style_outlined, size: 20, color: Color(0xFFFFB599)),
            const SizedBox(width: 10),
            Expanded(child: NText(question, size: 13, weight: 700, color: Colors.white, maxLines: 1)),
            const SizedBox(width: 12),
            const NText('برگشت به مرور', size: 13.5, weight: 900, color: Color(0xFFFFB599), maxLines: 1),
          ]),
        ),
      ),
    );
  }
}

/// On top of the flashcards tab: how many blocks have no card yet.
class _MakeCardsRow extends StatelessWidget {
  const _MakeCardsRow({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(22), boxShadow: notesSoftShadow),
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
          child: const Icon(Icons.style_outlined, size: 22, color: AppColors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const NText('ساخت کارت از این جزوه', size: 14.5, weight: 900, maxLines: 1),
            NText('${faNum(count)} بخش هنوز کارت ندارد', size: 12, weight: 600, color: AppColors.gray, maxLines: 1),
          ]),
        ),
        const SizedBox(width: 10),
        Semantics(
          container: true,
          button: true,
          child: Pressable(
            key: const ValueKey('pick-blocks'),
            onTap: onTap,
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(100)),
              child: const NText('انتخاب', size: 13.5, weight: 900, color: Colors.white, maxLines: 1),
            ),
          ),
        ),
      ]),
    );
  }
}

class _CardMark extends StatelessWidget {
  const _CardMark({super.key, required this.count, required this.onTap, required this.onLongPress});

  final int count;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final on = count > 0;
    Widget card({double angle = 0, Offset shift = Offset.zero, bool dashed = false, Color fill = AppColors.whiteSec}) => Transform.translate(
          offset: shift,
          child: Transform.rotate(
            angle: angle,
            child: dashed
                ? CustomPaint(
                    painter: _DashedCard(color: const Color(0xFFB3B5C0)),
                    child: const SizedBox(width: 14, height: 18, child: Icon(Icons.add_rounded, size: 11, color: Color(0xFFA3A6B2))),
                  )
                : Container(
                    width: 14,
                    height: 18,
                    decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(3.5), border: Border.all(color: Kit.ink, width: 1.4)),
                  ),
          ),
        );
    return Semantics(
      button: true,
      container: true,
      label: on ? '${faNum(count)} کارت از این بخش' : 'کارت از این بخش',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        onLongPress: onLongPress,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: on ? 46 : 34,
          height: 30,
          child: Align(
            alignment: AlignmentDirectional.bottomEnd,
            child: Opacity(
              opacity: on ? 0.6 : 0.85,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (on) ...[
                  Text(faNum(count), style: Kit.style(size: 11.5, weight: 900, height: 1.2)),
                  const SizedBox(width: 3),
                ],
                SizedBox(
                  width: 20,
                  height: 22,
                  child: Stack(alignment: Alignment.center, children: [
                    if (on) card(angle: 0.22, shift: const Offset(-3, 0), fill: const ThemeColor(0xFFDCE7FF, 0xFF212F54)),
                    card(angle: on ? -0.08 : 0, shift: on ? const Offset(2, 0) : Offset.zero, dashed: !on),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedCard extends CustomPainter {
  _DashedCard({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(3.5)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 5) {
        canvas.drawPath(m.extractPath(d, d + 2.6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedCard old) => old.color != color;
}

class _MadeBar extends StatelessWidget {
  const _MadeBar({required this.format, required this.onChange});

  final String format;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Container(
          height: 44,
          padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 6, 0),
          decoration: BoxDecoration(
            color: AppColors.inverse,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [BoxShadow(color: Color(0x3323232B), blurRadius: 18, offset: Offset(0, 6))],
          ),
          child: Row(children: [
            const Icon(Icons.check_circle_rounded, size: 18, color: Color(0xFF7FD9A2)),
            const SizedBox(width: 7),
            const NText('رفت تو جعبه', size: 13, weight: 900, color: Colors.white, maxLines: 1),
            if (format.isNotEmpty) ...[
              Container(
                width: 4,
                height: 4,
                margin: const EdgeInsets.symmetric(horizontal: 7),
                decoration: const BoxDecoration(color: Color(0xFF8B8B95), shape: BoxShape.circle),
              ),
              Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: FormatName(format, size: 12.5, weight: 700, color: const Color(0xFFB9B9C2)))),
            ] else
              const Spacer(),
            if (onChange != null)
              TextButton(
                onPressed: onChange,
                child: const NText('نوعش رو عوض کن', size: 12.5, weight: 900, color: Color(0xFFFFB599), maxLines: 1),
              ),
          ]),
        ),
      );
}

/// Shown once, under the first block's card mark: what it does.
class _ToggleHint extends StatelessWidget {
  const _ToggleHint({required this.onOk});

  final VoidCallback onOk;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        // A small arrow up to the card mark (at the end side, on the left).
        Padding(
          padding: const EdgeInsets.only(left: 11),
          child: CustomPaint(size: const Size(16, 8), painter: _ArrowUp()),
        ),
        Container(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 8, 12),
          decoration: BoxDecoration(
            color: AppColors.inverse,
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [BoxShadow(color: Color(0x3323232B), blurRadius: 20, offset: Offset(0, 8))],
          ),
          child: Row(children: [
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                NText('هر بخش را به چپ بکشید تا به جعبهٔ لایتنر برود', size: 13.5, weight: 900, color: Colors.white),
                NText('بعد از آن، کارت کوچکی در گوشهٔ پایین بخش می‌بینید؛ با زدنش کارت‌هایش باز می‌شود. برای جای خالی، کلمه را انتخاب کنید و «جای خالیش کن» را بزنید.',
                    size: 11.5, weight: 600, color: Color(0xFFB9B9C2), height: 1.7),
              ]),
            ),
            TextButton(onPressed: onOk, child: const NText('فهمیدم', size: 13, weight: 900, color: Color(0xFFFFB599))),
          ]),
        ),
      ]),
    );
  }
}

class _ArrowUp extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height)
      ..lineTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = AppColors.black1);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

const _typeHints = {
  OwnBlockType.p: 'پاراگراف معمولی',
  OwnBlockType.h2: 'اسم یه بخش',
  OwnBlockType.def: 'واژه یعنی…',
  OwnBlockType.key: 'جمله یا فرمول مهم',
  OwnBlockType.tip: 'یه نکته‌ی کوتاه',
  OwnBlockType.warn: 'جایی که تو تست گول می‌خوری',
  OwnBlockType.steps: 'قدم به قدم، با شماره',
  OwnBlockType.ul: 'چند تا مورد',
  OwnBlockType.summary: 'جمع‌بندی آخر بخش',
  OwnBlockType.figure: 'عکس جزوه یا کتاب',
  OwnBlockType.table: 'سطر و ستون',
  OwnBlockType.compare: 'این در برابر اون',
  OwnBlockType.voice: 'بلند توضیح بده و ضبط کن',
  OwnBlockType.test: 'سوال چهارگزینه‌ای',
};

/// The «/» menu under an empty block: the block types, narrowed by what's
/// typed after «/».
class _SlashMenu extends StatelessWidget {
  const _SlashMenu({required this.query, required this.onPick});

  final String query;
  final ValueChanged<OwnBlockType> onPick;

  @override
  Widget build(BuildContext context) {
    final q = query.trim();
    final types = [
      for (final t in OwnBlockType.values.where((t) => t.addable))
        if (q.isEmpty || t.label.contains(q) || (_typeHints[t] ?? '').contains(q)) t
    ]..sort((a, b) => (b.label.startsWith(q) ? 1 : 0) - (a.label.startsWith(q) ? 1 : 0));
    return Container(
      margin: const EdgeInsetsDirectional.only(top: 6, start: 40),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AppColors.whiteSec,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(color: Color(0x2119192D), blurRadius: 30, offset: Offset(0, 12)),
          BoxShadow(color: Color(0x0F19192D), blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (types.isEmpty)
          Padding(
            padding: const EdgeInsets.all(12),
            child: NText('نوعی به اسم «$q» نداریم', size: 13, weight: 700, color: AppColors.gray),
          ),
        for (final (i, t) in types.take(6).indexed)
          Semantics(
            button: true,
            container: true,
            label: t.label,
            excludeSemantics: true,
            child: GestureDetector(
              onTap: () => onPick(t),
              behavior: HitTestBehavior.opaque,
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(color: i == 0 && q.isNotEmpty ? AppColors.gray1 : Colors.transparent, borderRadius: BorderRadius.circular(14)),
                child: Row(children: [
                  Container(width: 22, height: 22, decoration: BoxDecoration(color: ownTypeSwatch(t), borderRadius: BorderRadius.circular(7))),
                  const SizedBox(width: 10),
                  NText(t.label, size: 14.5, weight: 900, maxLines: 1),
                  const SizedBox(width: 8),
                  Expanded(child: NText(_typeHints[t] ?? '', size: 12.5, weight: 600, color: AppColors.gray, maxLines: 1)),
                ]),
              ),
            ),
          ),
        const Padding(
          padding: EdgeInsets.fromLTRB(12, 6, 12, 6),
          child: NText('میانبُر: «- » فهرست، «۱. » مراحل، «# » تیتر', size: 11.5, weight: 700, color: AppColors.gray, maxLines: 1),
        ),
      ]),
    );
  }
}

class _CardTile extends StatefulWidget {
  const _CardTile({required this.block, required this.card, required this.due, required this.onMore});

  final OwnBlock block;
  final OwnCard card;
  final bool due;
  final VoidCallback onMore;

  @override
  State<_CardTile> createState() => _CardTileState();
}

/// A card in the flashcards tab, drawn as the card itself (as review shows
/// it); a tap flips it to its answer. Its block in the note is in «⋯».
class _CardTileState extends State<_CardTile> {
  bool _flipped = false;

  @override
  void didUpdateWidget(_CardTile old) {
    super.didUpdateWidget(old);
    if (old.card.id != widget.card.id) _flipped = false;
  }

  @override
  Widget build(BuildContext context) {
    final block = widget.block, card = widget.card;
    const tags = {
      OwnBlockType.def: (Kit.lilac, Kit.lilacInk),
      OwnBlockType.key: (Kit.yellow, Kit.yellowInk),
      OwnBlockType.steps: (Kit.peach, Color(0xFFD0662A)),
      OwnBlockType.tip: (Kit.blue, Kit.blueInk),
      OwnBlockType.warn: (Kit.pink, Kit.pinkInk),
    };
    final (fill, ink) = tags[block.type] ?? (Kit.mint, Kit.mintInk);
    Widget pill(String text, Color bg, Color fg) => Container(
          height: 26,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(100)),
          child: Center(widthFactor: 1, child: NText(text, size: 11.5, weight: 900, color: fg, maxLines: 1)),
        );
    final picture = card.kind == ReviewKind.occlusion && block.pictureUrl != null;
    final face = Padding(
      key: ValueKey(_flipped),
      padding: const EdgeInsets.fromLTRB(4, 10, 10, 6),
      child: picture
          ? SizedBox(height: 190, child: Center(child: OwnCardFace(card: card, flipped: _flipped, pictureUrl: block.pictureUrl)))
          : ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Center(child: OwnCardFace(card: card, flipped: _flipped, pictureUrl: block.pictureUrl, maxLines: 6)),
            ),
    );
    return Semantics(
      button: true,
      label: _flipped ? 'برگرد به سوال' : 'برگردوندن کارت',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _flipped = !_flipped);
        },
        child: Container(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 6, 12),
          decoration: BoxDecoration(
            color: AppColors.whiteSec,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _flipped ? kRightSoft : AppColors.whiteSec, width: 2),
            boxShadow: notesSoftShadow,
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              pill(block.type.label, fill, ink),
              if (card.ask.isNotEmpty) ...[const SizedBox(width: 6), pill('سوال خودم', AppColors.gray1, const ThemeColor(0xFF4A4A52, 0xFFB4BAD4))],
              if (widget.due) ...[const SizedBox(width: 6), pill('امروز', AppColors.gray1, AppColors.black1)],
              const Spacer(),
              Icon(Icons.flip_rounded, size: 15, color: _flipped ? kRightInk : AppColors.gray),
              const SizedBox(width: 4),
              NText(_flipped ? 'جواب' : 'بزن تا برگرده', size: 11.5, weight: 800, color: _flipped ? kRightInk : AppColors.gray, maxLines: 1),
              _RowIcon(label: 'بیشتر', icon: Icons.more_horiz_rounded, color: const Color(0xFF6B6B74), onTap: widget.onMore),
            ]),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              transitionBuilder: (child, a) => AnimatedBuilder(
                animation: a,
                child: child,
                builder: (context, child) => Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.rotationX((1 - a.value) * math.pi / 2),
                  child: child,
                ),
              ),
              child: face,
            ),
          ]),
        ),
      ),
    );
  }
}

/// After the last block: «بنویس…» to keep writing («/» there picks a
/// type), and «بلاک تازه» for every type.
class _NextBlockRow extends StatelessWidget {
  const _NextBlockRow({required this.onWrite, required this.onMore});

  final VoidCallback onWrite;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(children: [
        Expanded(
          child: Semantics(
            button: true,
            label: 'بلاک متن تازه',
            child: GestureDetector(
              onTap: onWrite,
              behavior: HitTestBehavior.opaque,
              child: CustomPaint(
                painter: const _DashedUnderline(),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 8, 6, 10),
                  child: Text('بنویس، یا «/» بزن', textDirection: TextDirection.rtl, style: Kit.style(size: 15.5, color: Kit.ghost, height: 1.6)),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Semantics(
          button: true,
          container: true,
          child: Pressable(
            onTap: onMore,
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: AppColors.whiteSec,
                borderRadius: BorderRadius.circular(100),
                border: Border.all(color: const ThemeColor(0xFFE4E4EC, 0xFF2A3152)),
              ),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.add_rounded, size: 18, color: AppColors.black1),
                SizedBox(width: 4),
                NText('بلاک تازه', size: 13, weight: 800, maxLines: 1),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _DashedUnderline extends CustomPainter {
  const _DashedUnderline();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const ThemeColor(0xFFD8D8E2, 0xFF2A3152)
      ..strokeWidth = 1.5;
    for (var x = 0.0; x < size.width; x += 9) {
      canvas.drawLine(Offset(x, size.height - 1), Offset(x + 5, size.height - 1), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// A small icon action at the end of a card row, with a 44 point target.
class _RowIcon extends StatelessWidget {
  const _RowIcon({required this.label, required this.icon, required this.color, required this.onTap});

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      container: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(width: 40, height: 44, child: Icon(icon, size: 18, color: color)),
      ),
    );
  }
}

/// «خودت رو بسنج» at the bottom while reading (white: not the screen's main
/// action), and «تموم شد» while it's on.
class _QuizButton extends StatelessWidget {
  const _QuizButton({required this.on, required this.onTap});

  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = on ? Colors.white : AppColors.black1;
    return Semantics(
      button: true,
      child: Pressable(
        onTap: onTap,
        child: Container(
          height: 50,
          padding: const EdgeInsetsDirectional.fromSTEB(18, 0, 20, 0),
          decoration: BoxDecoration(
            color: on ? AppColors.inverse : AppColors.whiteSec,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: on ? AppColors.black1 : const ThemeColor(0xFFDADDE3, 0xFF2A3152), width: 1.5),
            boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 18, offset: Offset(0, 6))],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(on ? Icons.flag_outlined : Icons.visibility_off_outlined, size: 20, color: ink),
            const SizedBox(width: 8),
            NText(on ? 'تموم شد' : 'خودت رو بسنج', size: 14.5, weight: 900, color: ink, maxLines: 1),
          ]),
        ),
      ),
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
      child: Pressable(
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

/// Writing: a block's faint dashed outline, with its kind («متن», «تیتر»)
/// cut into the top edge on the left. Painted, not a text widget, so it
/// takes no taps and is not read out.
class _FaintOutline extends CustomPainter {
  _FaintOutline(this.label);

  final String label;

  static const _line = ThemeColor(0xFFD5D7E0, 0xFF2A3152);
  static const _word = Color(0xFFA3A6B4);

  @override
  void paint(Canvas canvas, Size size) {
    final word = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(fontFamily: AppFonts.iranSansVar, fontVariations: AppFonts.fontVariations(900), fontSize: 9.5, height: 1.2, color: _word),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    // The gap in the top edge for the word, on the left.
    const left = 16.0;
    final gap = (left - 4, left + word.width + 4);
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18)).deflate(1);
    final paint = Paint()
      ..color = _line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final m in (Path()..addRRect(r)).computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        final seg = m.extractPath(d, math.min(d + 5, m.length));
        final b = seg.getBounds();
        // Skip the dashes along the top edge where the word sits.
        if (!(b.top < 2 && b.right > gap.$1 && b.left < gap.$2)) canvas.drawPath(seg, paint);
        d += 9;
      }
    }
    word.paint(canvas, Offset(left, -word.height / 2));
  }

  @override
  bool shouldRepaint(_FaintOutline old) => old.label != label;
}

/// The «⋮» beside the block being worked on: tap for its menu, hold and
/// drag to move it. It sits in the gutter, so the text keeps its own taps.
class _BlockGrip extends StatelessWidget {
  const _BlockGrip({required this.index, required this.onTap});

  final int index;
  final VoidCallback onTap;

  // Where the finger went down, until it moves away.
  static Offset? _down;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      container: true,
      label: 'کارهای این بلاک',
      excludeSemantics: true,
      child: ReorderableDelayedDragStartListener(
        index: index,
        // A tap, or a hold let go where it started, opens the menu; a hold
        // that moves drags the block. Raw pointer events, because the drag
        // wins the gesture arena once the hold is long enough.
        child: Listener(
          onPointerDown: (e) => _down = e.position,
          onPointerMove: (e) {
            final d = _down;
            if (d != null && (e.position - d).distance > 10) _down = null;
          },
          onPointerCancel: (_) => _down = null,
          onPointerUp: (_) {
            if (_down == null) return;
            _down = null;
            HapticFeedback.selectionClick();
            onTap();
          },
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 6, top: 4),
            child: Container(
              width: 28,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.whiteSec,
                borderRadius: BorderRadius.circular(10),
                boxShadow: const [
                  BoxShadow(color: Color(0x1F19192D), blurRadius: 10, offset: Offset(0, 3)),
                ],
              ),
              child: const Icon(Icons.more_vert_rounded, size: 22, color: AppColors.black1),
            ),
          ),
        ),
      ),
    );
  }
}

class _Tool extends StatelessWidget {
  const _Tool({super.key, required this.child, required this.onTap, this.background = AppColors.gray1, this.label});

  final Widget child;
  final VoidCallback onTap;
  final Color background;

  /// Read out for icon-only tools.
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: label != null,
        child: Pressable(
          onTap: onTap,
          child: Container(
            height: 44,
            constraints: const BoxConstraints(minWidth: 44),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(100)),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// A reading block that goes into the Leitner box when swiped to the left:
/// it follows the finger and uncovers «به لایتنر» on its right; let go past
/// [_trigger] and [onSwiped] runs. With [demo] it slides a little by itself,
/// twice, to show the move the first time.
class _SwipeToCard extends StatefulWidget {
  const _SwipeToCard({
    super.key,
    required this.inBox,
    required this.demo,
    required this.onSwiped,
    required this.child,
  });

  final bool inBox;
  final bool demo;
  final VoidCallback onSwiped;
  final Widget child;

  @override
  State<_SwipeToCard> createState() => _SwipeToCardState();
}

class _SwipeToCardState extends State<_SwipeToCard> with TickerProviderStateMixin {
  static const double _trigger = 72;
  static const double _max = 110;

  late final AnimationController _back = AnimationController(vsync: this, duration: const Duration(milliseconds: 220))
    ..addListener(() => setState(() => _dx = _from * (1 - Curves.easeOutCubic.transform(_back.value))));
  double _dx = 0;
  double _from = 0;
  bool _armed = false;
  bool _demoPlayed = false;

  /// Two small slides to the left and back, as if a finger did it.
  late final AnimationController _demo = AnimationController(vsync: this, duration: const Duration(milliseconds: 2500))..addListener(() => setState(() => _dx = _demoPath.evaluate(_demo)));
  static final Animatable<double> _demoPath = TweenSequence<double>([
    TweenSequenceItem(tween: ConstantTween(0), weight: 700),
    TweenSequenceItem(tween: Tween(begin: 0.0, end: -48.0).chain(CurveTween(curve: Curves.easeOut)), weight: 280),
    TweenSequenceItem(tween: Tween(begin: -48.0, end: 0.0).chain(CurveTween(curve: Curves.easeOutCubic)), weight: 240),
    TweenSequenceItem(tween: ConstantTween(0), weight: 520),
    TweenSequenceItem(tween: Tween(begin: 0.0, end: -48.0).chain(CurveTween(curve: Curves.easeOut)), weight: 280),
    TweenSequenceItem(tween: Tween(begin: -48.0, end: 0.0).chain(CurveTween(curve: Curves.easeOutCubic)), weight: 240),
  ]);

  @override
  void initState() {
    super.initState();
    if (widget.demo) _playDemo();
  }

  @override
  void didUpdateWidget(covariant _SwipeToCard old) {
    super.didUpdateWidget(old);
    if (widget.demo && !old.demo) _playDemo();
    if (!widget.demo && _demo.isAnimating) {
      _demo.stop();
      _settle();
    }
  }

  void _playDemo() {
    if (_demoPlayed) return;
    _demoPlayed = true;
    _demo.forward(from: 0);
  }

  Offset? _start;

  /// Null until the move shows whether it is a sideways swipe.
  bool? _swiping;

  void _end({required bool fire}) {
    final swiped = _swiping == true;
    final armed = _armed;
    _start = null;
    _swiping = null;
    _armed = false;
    if (!swiped) return;
    _settle();
    if (fire && armed) widget.onSwiped();
  }

  void _settle() {
    _from = _dx;
    _back.forward(from: 0);
  }

  @override
  void dispose() {
    _back.dispose();
    _demo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = (-_dx / _trigger).clamp(0.0, 1.0);
    final label = widget.inBox ? 'در جعبه' : 'به لایتنر';
    // Raw pointer events, not a drag recognizer: the block's text sits in a
    // SelectionArea whose own drag would win the gesture arena.
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) {
        _start = e.position;
        _swiping = null;
        _armed = false;
      },
      onPointerMove: (e) {
        final start = _start;
        if (start == null) return;
        final total = e.position - start;
        // Decide once: a mostly sideways move to the left is a swipe; a
        // vertical one is the page scrolling.
        if (_swiping == null) {
          if (total.dy.abs() > 12 && total.dy.abs() >= total.dx.abs()) {
            _swiping = false;
          } else if (total.dx < -14 && total.dx.abs() > total.dy.abs() * 1.5) {
            _swiping = true;
            _back.stop();
            _demo.stop();
          }
        }
        if (_swiping != true) return;
        // Only to the left; past the trigger it gets heavier.
        var next = math.min(0.0, total.dx + 14);
        if (next < -_trigger) next = -_trigger + (next + _trigger) * 0.45;
        next = math.max(next, -_max);
        final armed = next <= -_trigger;
        if (armed && !_armed) HapticFeedback.mediumImpact();
        setState(() {
          _dx = next;
          _armed = armed;
        });
      },
      onPointerUp: (_) => _end(fire: true),
      onPointerCancel: (_) => _end(fire: false),
      child: Stack(clipBehavior: Clip.none, children: [
        if (_dx < 0)
          Positioned.fill(
            child: Align(
              alignment: Alignment.centerRight,
              child: Opacity(
                opacity: progress,
                child: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  // A one-line block is shorter than the icon and its word.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 120),
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: progress >= 1 ? Kit.ink : AppColors.whiteSec,
                          shape: BoxShape.circle,
                          border: Border.all(color: Kit.ink, width: 1.5),
                        ),
                        child: Icon(widget.inBox ? Icons.check_rounded : Icons.style_outlined, size: 18, color: progress >= 1 ? Colors.white : Kit.ink),
                      ),
                      const SizedBox(height: 4),
                      NText(label, size: 10.5, weight: 900, color: Kit.ink),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        Transform.translate(offset: Offset(_dx, 0), child: widget.child),
      ]),
    );
  }
}

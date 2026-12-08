import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/notes/card_limits.dart';
import 'package:simo_learn/features/notes/notes_cache.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_card_formats.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/features/notes/own_quiz.dart';
import 'package:simo_learn/presentation/screens/goals/goal_widgets.dart' show Pressable;
import 'package:simo_learn/presentation/screens/notes/card_limit_sheet.dart';
import 'package:simo_learn/presentation/screens/notes/free_card_sheet.dart' show FreeCardKind;
import 'package:simo_learn/presentation/screens/notes/notes_tab.dart' show openReview;
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/formula_sheet.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_block_view.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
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
  const OwnNoteScreen({super.key, required this.noteId, this.startEditing = false, this.initial, this.listed, this.jumpTo});

  final String noteId;
  final bool startEditing;

  /// The note when the caller already has it (just created, or tests).
  final OwnNote? initial;

  /// The shelf's entry (no blocks): when it was saved tells whether the copy
  /// kept on the phone is current, so it opens without asking the server.
  final OwnNote? listed;

  /// A block to open the note at (from search), blinking for a moment.
  final String? jumpTo;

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

  /// The gap between blocks that is open for adding (index to insert at).
  int? _insertAt;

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
  static const _hintKey = 'own_card_toggle_hint_seen';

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
    final given = widget.initial;
    if (given != null) {
      _note = given;
      _title.text = given.title;
      _snapNow();
      _maybeJump();
    } else {
      _load();
    }
    _loadHint();
    _loadLimits();
  }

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

  static OwnMediaKind? _mediaOf(OwnBlock b) => switch (b.type) {
        OwnBlockType.voice when b.audio.isNotEmpty => OwnMediaKind.voice,
        OwnBlockType.figure when b.image.isNotEmpty => OwnMediaKind.image,
        _ => null,
      };

  Set<String> _mediaIds() => {for (final b in _blocks) if (_mediaOf(b) != null) b.id};

  Map<String, int> _mediaHere(Iterable<OwnBlock> blocks) {
    final out = <String, int>{};
    for (final b in blocks) {
      final k = _mediaOf(b);
      if (k != null) out[k.serverKind] = (out[k.serverKind] ?? 0) + 1;
    }
    return out;
  }

  Future<void> _loadMediaLimits() async {
    try {
      final limits = await NotesStore.instance.repository?.ownMediaLimits();
      if (!mounted || limits == null) return;
      // The server counted this note as last saved.
      final saved = _savedMedia ?? _mediaIds();
      final here = _mediaHere(_blocks.where((b) => saved.contains(b.id)));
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
    final kind = error.toString().contains('voice') ? OwnMediaKind.voice : OwnMediaKind.image;
    setState(() => _blocks.removeWhere((b) => _mediaOf(b) == kind && !saved.contains(b.id)));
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
        b.cards = [for (final c in b.cards) if (saved.contains(c.id)) c];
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

  void _startEditing() => setState(() => _editing = true);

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
    _flashTimer?.cancel();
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
      _maybeJump();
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
      _maybeJump();
    } catch (error) {
      NotesStore.instance.reportResult(error);
      if (mounted && _note == null) setState(() => _failed = true);
    }
  }

  // ---------------------------------------------------------------- saving

  void _changed() {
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
    if (note == null || repo == null) return;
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
      _insertAt = null;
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

  /// Opened from search: show the block once the note is there.
  void _maybeJump() {
    final id = widget.jumpTo;
    if (id == null || _jumped || _note == null) return;
    final b = _blocks.where((b) => b.id == id).firstOrNull;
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
    setState(() => _insertAt = null);
    var block = OwnBlock.empty(type);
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
    _changed();
    final cards = b.cards.length;
    if (cards > 0) _hold();
    showUndoBar(
      context,
      title: cards > 0 ? '«${b.type.label}» پاک شد، با ${faNum(cards)} کارتش' : '«${b.type.label}» پاک شد',
      leading: const Icon(Icons.delete_outline_rounded, color: AppColors.black1, size: 22),
      action: 'برگردون',
      onAction: () {
        if (mounted) {
          setState(() => _blocks.insert(i.clamp(0, _blocks.length), b));
          _changed();
        }
        if (cards > 0) _release();
      },
      onClosed: cards > 0 ? _release : null,
    );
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

  Future<void> _makeCards(OwnBlock b) async {
    if (b.type == OwnBlockType.h2) return;
    if (b.isEmpty) {
      showReToast(context, 'اول یه چیزی توش بنویس.', ReToastType.info);
      return;
    }
    FocusScope.of(context).unfocus();
    final removed = <String>{};
    final choice = await showCardFormatSheet(context, b, heading: _heading(b), removed: removed);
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
        _setCards(b, f, makeCards(b, f, picks: choice.picks));
      case FormatInput.boxes:
        _setCards(b, f, makeCards(b, f, boxes: choice.boxes));
      case FormatInput.question:
        _setCards(b, f, [...b.cards.where((c) => c.format == f.key), ...makeCards(b, f, question: choice.question)], replace: false);
      case FormatInput.none:
        _setCards(b, f, makeCards(b, f, heading: _heading(b)));
    }
  }

  void _setCards(OwnBlock b, CardFormat f, List<OwnCard> cards, {bool replace = true}) {
    if (!_roomFor(cards)) return;
    setState(() {
      b.cards = [...b.cards.where((c) => c.format != f.key), ...cards];
      if (!replace) b.cards = {for (final c in b.cards) c.id: c}.values.toList();
    });
    HapticFeedback.mediumImpact();
    _changed();
    showReToast(context, cards.length > 1 ? '${faNum(cards.length)} کارت رفت تو جعبه.' : 'کارتش رفت تو جعبه.', ReToastType.success);
  }

  /// A field of [b] lost focus: its cards follow the new text, and a block
  /// worth a card offers «کارتش کنم؟».
  Future<void> _blockEdited(OwnBlock b) async {
    if (!_blocks.contains(b)) return;
    final before = {for (final c in b.cards) c.id: c.answer};
    final rebuilt = rebuildCards(b, heading: _heading(b));
    final changed = [
      for (final c in rebuilt)
        if (before[c.id] != null && answerChanged(before[c.id]!, c.answer)) c
    ];
    setState(() => b.cards = rebuilt);
    if (changed.isNotEmpty && mounted) {
      final again = await askStartOver(context, before: before[changed.first.id]!, after: changed.first.answer);
      if (again) _resets.addAll(changed.map((c) => c.id));
    }
    _changed();
  }

  /// Can this block become a card at all?
  bool _cardable(OwnBlock b) => b.type != OwnBlockType.h2 && formatsFor(b.type).isNotEmpty;

  /// «کارتش کن» under a block: its usual card straight away when that needs
  /// nothing more, otherwise the card sheet to choose how.
  Future<void> _quickCard(OwnBlock b) async {
    if (b.isEmpty) {
      showReToast(context, 'اول یه چیزی توش بنویس.', ReToastType.info);
      return;
    }
    final f = formatsFor(b.type).first;
    final made = f.input == FormatInput.none ? makeCards(b, f, heading: _heading(b)) : const <OwnCard>[];
    if (made.isNotEmpty) {
      FocusScope.of(context).unfocus();
      _setCards(b, f, made);
    } else {
      await _makeCards(b);
    }
  }

  /// The toggle under a block: on makes its usual card, off takes all its
  /// cards out (with «برگردون», which keeps their review history).
  Future<void> _toggleCards(OwnBlock b) async {
    _hintSeen();
    if (b.cards.isEmpty) {
      await _quickCard(b);
      return;
    }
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

  /// «- », «۱. », «# » or a choice from the «/» menu: the empty block
  /// becomes a fresh one of that type, ready to type in.
  Future<void> _replaceWith(OwnBlock b, OwnBlockType to) async {
    final i = _blocks.indexOf(b);
    if (i < 0) return;
    setState(() => _slashFor = null);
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
      for (final (i, it) in b.items.where((x) => x.trim().isNotEmpty).indexed)
        b.type == OwnBlockType.steps ? '${faNum(i + 1)}. ${it.trim()}' : '- ${it.trim()}',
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
    final picked = await showQuizResultSheet(
      context,
      remembered: answered.length - forgot.length,
      answered: answered.length,
      forgot: [
        for (final q in forgot)
          if (blockOf(q) case final b?) (id: q.id, title: quizItemTitle(q, b, heading: _heading(b)), kind: quizItemKind(q)),
      ],
    );
    if (!mounted || picked == null) return;
    _leaveQuiz();
    if (picked.isEmpty) return;
    var made = 0;
    final next = <OwnBlock, List<OwnCard>>{};
    for (final q in forgot.where((q) => picked.contains(q.id))) {
      final b = blockOf(q);
      if (b == null) continue;
      // Several items of one block add up.
      final fresh = quizCards(q, b, heading: _heading(b));
      next[b] = {for (final c in [...?next[b], ...withQuizCards(b, fresh)]) c.id: c}.values.toList();
    }
    if (!_roomFor(next.values.expand((c) => c))) return;
    setState(() {
      for (final MapEntry(key: b, value: cards) in next.entries) {
        made += cards.length - b.cards.length;
        b.cards = cards;
      }
    });
    HapticFeedback.mediumImpact();
    _changed();
    showReToast(
        context,
        made == 0
            ? 'کارتشون از قبل تو جعبه بود.'
            : made == 1
                ? 'کارتش رفت تو جعبه.'
                : '${faNum(made)} کارت رفت تو جعبه.',
        ReToastType.success);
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
              builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 8, backgroundColor: const Color(0xFFE9E9EF), color: AppColors.black1),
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
                            Expanded(child: _tab == 0 ? _noteTab(note) : _cardsTab(note)),
                          ]),
                        ),
                        ..._bottom(note),
                      ]),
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
    final canUndo = _undo.isNotEmpty || (_snapTimer?.isActive ?? false);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Row(children: [
        NRoundButton(label: 'برگشت', icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).maybePop()),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            NText(_editing ? (_title.text.trim().isEmpty ? 'جزوه بی‌اسم' : _title.text.trim()) : note.title, size: 15, weight: 900, maxLines: 1),
            Semantics(
              liveRegion: true,
              child: Row(children: [
                if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 3)],
                Flexible(child: NText(status, size: 11.5, weight: 700, color: color, maxLines: 1)),
              ]),
            ),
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
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(100),
                  border: Border.all(color: const Color(0xFFDDDDE6), width: 1.5),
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
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(100),
                  border: Border.all(color: const Color(0xFFDDDDE6), width: 1.5),
                ),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.edit_outlined, size: 17, color: AppColors.black1),
                  SizedBox(width: 6),
                  NText('ویرایش', size: 13, weight: 900, maxLines: 1),
                ]),
              ),
            ),
          ),
        if (_editing && _tab == 0) ...[
          // Undo and redo point the way they do everywhere, not mirrored.
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                tooltip: 'دوباره',
                constraints: const BoxConstraints(minWidth: 36, minHeight: 44),
                padding: EdgeInsets.zero,
                onPressed: _redo.isEmpty ? null : _redoStep,
                icon: Icon(Icons.redo_rounded, color: _redo.isEmpty ? AppColors.gray2 : AppColors.black1),
              ),
              IconButton(
                tooltip: 'یه قدم برگرد',
                constraints: const BoxConstraints(minWidth: 36, minHeight: 44),
                padding: EdgeInsets.zero,
                onPressed: canUndo ? _undoStep : null,
                icon: Icon(Icons.undo_rounded, color: canUndo ? AppColors.black1 : AppColors.gray2),
              ),
            ]),
          ),
          IconButton(
            constraints: const BoxConstraints(minWidth: 36, minHeight: 44),
            padding: EdgeInsets.zero,
            tooltip: 'بیشتر',
            onPressed: _more,
            icon: const Icon(Icons.more_horiz_rounded, color: AppColors.black1),
          ),
          Semantics(
            button: true,
            child: Pressable(
              onTap: () {
                FocusScope.of(context).unfocus();
                setState(() {
                  _editing = false;
                  _selected = null;
                  _slashFor = null;
                });
                _saveTimer?.cancel();
                _flush();
              },
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.black1, borderRadius: BorderRadius.circular(100)),
                child: const NText('تموم شد', size: 13, weight: 900, color: Colors.white, maxLines: 1),
              ),
            ),
          ),
        ],
      ]),
    );
  }

  /// «⋯»: the note's sections, and copying the whole note.
  Future<void> _more() async {
    FocusScope.of(context).unfocus();
    final choice = await showMoreSheet(context);
    if (!mounted || choice == null) return;
    switch (choice) {
      case 0:
        _openSections();
      case 1:
        await _copy(_blocks.where((b) => !b.isEmpty).map(_plain).where((t) => t.trim().isNotEmpty).join('\n\n'));
    }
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
            ? TextField(
                controller: _title,
                textDirection: TextDirection.rtl,
                style: Kit.style(size: 27, weight: 1000, height: 1.5),
                maxLength: 80,
                decoration: InputDecoration(
                    border: InputBorder.none,
                    isCollapsed: true,
                    counterText: '',
                    hintText: 'عنوان',
                    hintStyle: Kit.style(size: 27, weight: 1000, color: Kit.ghost, height: 1.5)),
                onChanged: (_) => _changed(),
              )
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
            _insertAt = null;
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
            : ListView(controller: _scroll, padding: padding, children: [header, ...children]),
      ),
    );
  }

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
          _insertAt = null;
      }),
      onFieldBlur: (c) {
        if (identical(_field, c)) setState(() => _field = null);
      },
      onLeave: () {
        if (_slashFor == b.id) setState(() => _slashFor = null);
        _blockEdited(b);
      },
      quiz: _quiz == null ? null : [for (final q in _quiz!.where((q) => q.blockId == b.id)) (q, _quizMarks[q.id] ?? QuizMark.hidden)],
      onQuizTap: (id) => setState(() => _quizMarks[id] = QuizMark.open),
      onQuizAnswer: (id, remembered) => setState(() => _quizMarks[id] = remembered ? QuizMark.remembered : QuizMark.forgot),
      onPaste: (text) => _pasted(b, text),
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
    Widget tile = Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Reading: the card button sits above the block, on the left, never
        // over its text. Cards are only made while reading.
        if (!_editing && _quiz == null && _cardable(b) && !b.isEmpty) ...[
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: _CardToggle(count: b.cards.length, onTap: () => _toggleCards(b), onLongPress: () => _makeCards(b)),
          ),
          if (_hintFor == b.id) _ToggleHint(onOk: _hintSeen),
        ],
        GestureDetector(
          onTap: _editing ? () => setState(() => _selected = b.id) : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: selected || _flash == b.id ? AppColors.primary : Colors.transparent, width: 2),
            ),
            child: view,
          ),
        ),
        // Writing: only the card count, under the block.
        if (_editing && b.cards.isNotEmpty)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: _CardBadge(count: b.cards.length, onTap: _openCards),
          ),
        if (_slashFor == b.id && working)
          _SlashMenu(
            query: _slashQuery,
            onPick: (t) => _replaceWith(b, t),
          ),
        if (selected && !typing && working && _insertAt != index + 1)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.drag_indicator_rounded, size: 16, color: Color(0xFFB5B5BD)),
              SizedBox(width: 4),
              NText('نگه دار و بکش تا جاش عوض شه', size: 12, weight: 700, color: AppColors.gray, maxLines: 1),
            ]),
          ),
        // «+» only under the block being worked on.
        if (selected && working && _slashFor != b.id)
          _BlockGap(
            open: _insertAt == index + 1,
            onOpen: () {
              FocusScope.of(context).unfocus();
              HapticFeedback.selectionClick();
              setState(() => _insertAt = _insertAt == index + 1 ? null : index + 1);
            },
            onType: (t) => _insertBlock(t, at: index + 1),
            onMore: () => _insertMore(index + 1),
          ),
      ]),
    );
    // Long press drags the block, except in the block being typed in: there
    // it selects text and pastes.
    if (working && !typing) tile = ReorderableDelayedDragStartListener(index: index, child: tile);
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
                  if (_offline) {
                    showReToast(context, 'مرور اینترنت می‌خواد؛ وقتی وصل شدی بزن.', ReToastType.info);
                    return;
                  }
                  await _flush();
                  if (mounted) await openReview(context, noteId: note.id);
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
      // Writing: formatting | close the keyboard. Cards are made
      // while reading; deleting lives in the block's own bar.
      return [
        Positioned(
          left: 0,
          right: 0,
          bottom: MediaQuery.viewInsetsOf(context).bottom,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFEEEFF3)))),
            child: Row(children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    _Tool(label: 'پررنگ', child: const NText('B', size: 15, weight: 1000), onTap: () => field.toggle('**')),
                    _Tool(
                      label: 'هایلایت',
                      onTap: () => field.toggle('=='),
                      child: Container(width: 20, height: 14, decoration: BoxDecoration(color: Kit.yellowBrush, borderRadius: BorderRadius.circular(4))),
                    ),
                    _Tool(
                      label: 'فرمول',
                      onTap: () => editFormulaIn(context, field),
                      child: const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.functions_rounded, size: 20, color: AppColors.black1),
                        SizedBox(width: 4),
                        NText('فرمول', size: 12.5, weight: 800, maxLines: 1),
                      ]),
                    ),
                  ]),
                ),
              ),
              _Tool(
                  label: 'بستن کیبورد',
                  background: AppColors.black1,
                  onTap: () => FocusScope.of(context).unfocus(),
                  child: const Icon(Icons.keyboard_hide_outlined, size: 20, color: Colors.white)),
            ]),
          ),
        ),
      ];
    }
    final selected = _blocks.where((x) => x.id == _selected).firstOrNull;
    if (selected != null) {
      // A block is selected: its tools sit at the bottom, under the thumb.
      // Moving it is a long press and drag, so no up and down buttons.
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
              _CtxButton(icon: const Icon(Icons.copy_rounded), label: 'کپی', onTap: selected.isEmpty ? null : () => _copy(_plain(selected))),
              _CtxButton(icon: const Icon(Icons.add_rounded), label: 'بعدش', onTap: () => _addBlock(at: i + 1)),
              _CtxButton(
                  icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFFF9B9B)),
                  label: 'پاک',
                  color: const Color(0xFFFF9B9B),
                  onTap: () => _delete(selected)),
            ]),
          ),
        ),
      ];
    }
    // Nothing selected: adding lives in the note itself (the row after the
    // last block, and the gaps between blocks).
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
    if (all.isEmpty) {
      children.add(Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: notesSoftShadow),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          NText('هنوز کارتی نساختی', size: 15, weight: 900),
          SizedBox(height: 4),
          NText('تو جزوه، دکمه‌ی «کارت» زیر هر بلاک رو روشن کن؛ کارتش خودش میاد این‌جا و تو جعبه لایتنر.',
              size: 13, weight: 600, color: AppColors.gray, height: 1.8),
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
                decoration: BoxDecoration(color: on ? AppColors.black1 : Colors.white, borderRadius: BorderRadius.circular(100)),
                child: Center(
                    widthFactor: 1, child: NText('$label ${faNum(n)}', size: 13.5, weight: 900, color: on ? Colors.white : AppColors.black1, maxLines: 1)),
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
          child: NText(_filter == 1 ? 'امروز کارتی از این جزوه نوبتش نیست.' : 'کارت سختی نداری. آفرین!',
              size: 13.5, weight: 700, color: AppColors.gray, align: TextAlign.center),
        ));
      }
      String? last;
      for (final (title, b, c) in shown) {
        if (title.isNotEmpty && title != last) {
          children.add(Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
            child: NText(title, size: 15, weight: 1000, color: const Color(0xFF6B6B74), maxLines: 1),
          ));
        } else {
          children.add(const SizedBox(height: 10));
        }
        last = title;
        children.add(_CardTile(
          block: b,
          card: c,
          due: states != null && due(c),
          onOpen: () => _openBlock(b),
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
    _flashTimer = Timer(const Duration(milliseconds: 1600), () {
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

/// Under a block while writing: «۲ کارت», to the flashcards tab.
class _CardBadge extends StatelessWidget {
  const _CardBadge({this.count, required this.onTap});

  final int? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final made = count != null;
    final label = made ? '${faNum(count!)} کارت' : 'کارتش کن';
    return Semantics(
      button: true,
      container: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Container(
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: made ? kRightSoft : Colors.white,
              borderRadius: BorderRadius.circular(100),
              border: made ? null : Border.all(color: const Color(0xFFBFE6CF), width: 1.2),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (made) const BoxIcon(size: 14, color: kRightInk) else const Icon(Icons.add_rounded, size: 16, color: kRightInk),
              const SizedBox(width: 4),
              NText(label, size: 12, weight: 900, color: kRightInk, maxLines: 1),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Under a block, while reading: a small round button, filled when the block
/// is in the flashcards (and the Leitner box), white when it isn't. A long
/// press picks another kind of card.
class _CardToggle extends StatelessWidget {
  const _CardToggle({required this.count, required this.onTap, required this.onLongPress});

  final int count;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final on = count > 0;
    const duration = Duration(milliseconds: 180);
    return Semantics(
      button: true,
      container: true,
      toggled: on,
      label: on ? 'کارت، روشن' : 'کارت، خاموش',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        onLongPress: onLongPress,
        behavior: HitTestBehavior.opaque,
        // A 44 point target around a small round button: filled or white.
        child: SizedBox(
          width: 44,
          height: 38,
          child: Center(
            child: AnimatedContainer(
              duration: duration,
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: on ? kRightInk : Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: on ? kRightInk : const Color(0xFFDADAE2), width: 1.5),
              ),
              child: Center(child: BoxIcon(size: 15, color: on ? Colors.white : const Color(0xFFA9A9B2))),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown once, under the first toggle: what the toggle does.
class _ToggleHint extends StatelessWidget {
  const _ToggleHint({required this.onOk});

  final VoidCallback onOk;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        // A small arrow up to the toggle (at the end side, on the left).
        Padding(
          padding: const EdgeInsets.only(left: 14),
          child: CustomPaint(size: const Size(16, 8), painter: _ArrowUp()),
        ),
        Container(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 8, 12),
          decoration: BoxDecoration(
            color: AppColors.black1,
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [BoxShadow(color: Color(0x3323232B), blurRadius: 20, offset: Offset(0, 8))],
          ),
          child: Row(children: [
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                NText('این دکمه کارتش می‌کنه', size: 13.5, weight: 900, color: Colors.white),
                NText('روشنش کنی این بلاک میره تو فلش‌کارت‌ها و جعبه لایتنر.', size: 11.5, weight: 600, color: Color(0xFFB9B9C2), height: 1.7),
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
      for (final t in OwnBlockType.values)
        if (q.isEmpty || t.label.contains(q) || (_typeHints[t] ?? '').contains(q)) t
    ]..sort((a, b) => (b.label.startsWith(q) ? 1 : 0) - (a.label.startsWith(q) ? 1 : 0));
    return Container(
      margin: const EdgeInsetsDirectional.only(top: 6, start: 40),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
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
                  Container(width: 22, height: 22, decoration: BoxDecoration(color: _typeSwatch(t), borderRadius: BorderRadius.circular(7))),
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

/// One card in the flashcards tab: its kind, the question and the answer.
class _CardTile extends StatelessWidget {
  const _CardTile({required this.block, required this.card, required this.due, required this.onOpen, required this.onMore});

  final OwnBlock block;
  final OwnCard card;
  final bool due;
  final VoidCallback onOpen;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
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
    final answer = card.answer.replaceAll('\n', ' ').trim();
    return GestureDetector(
      onTap: onOpen,
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 6, 14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: notesSoftShadow),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            pill(block.type.label, fill, ink),
            if (card.ask.isNotEmpty) ...[const SizedBox(width: 6), pill('سوال خودم', AppColors.gray1, const Color(0xFF4A4A52))],
            if (due) ...[const SizedBox(width: 6), pill('امروز', AppColors.gray1, AppColors.black1)],
            const Spacer(),
            _RowIcon(label: 'بیشتر', icon: Icons.more_horiz_rounded, color: const Color(0xFF6B6B74), onTap: onMore),
          ]),
          const SizedBox(height: 4),
          NText(card.question.replaceAll('\n', ' '), size: 15, weight: 900, maxLines: 3, height: 1.7),
          if (answer.isNotEmpty) ...[
            const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Divider(height: 1, color: Color(0xFFEDEDF2))),
            NText(answer, size: 13.5, weight: 600, color: const Color(0xFF4A4A52), maxLines: 3, height: 1.8),
          ],
        ]),
      ),
    );
  }
}

/// The block types offered in place, most used first; «بیشتر…» opens all.
const _quickTypes = [OwnBlockType.p, OwnBlockType.def, OwnBlockType.key, OwnBlockType.tip, OwnBlockType.figure];

Color _typeSwatch(OwnBlockType t) => switch (t) {
      OwnBlockType.h2 => Kit.pink,
      OwnBlockType.def => Kit.lilac,
      OwnBlockType.key => Kit.yellow,
      OwnBlockType.tip => Kit.mint,
      OwnBlockType.figure => Kit.blue,
      OwnBlockType.warn => Kit.pink,
      OwnBlockType.steps => Kit.peach,
      OwnBlockType.summary => Kit.mint,
      OwnBlockType.voice => Kit.peach,
      OwnBlockType.test => Kit.blue,
      _ => const Color(0xFFECECF2),
    };

class _TypeChips extends StatelessWidget {
  const _TypeChips({required this.types, required this.onType, required this.onMore});

  final List<OwnBlockType> types;
  final ValueChanged<OwnBlockType> onType;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    Widget chip({required Widget child, required String label, required VoidCallback onTap}) => Semantics(
          button: true,
          label: label,
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(100),
                border: Border.all(color: const Color(0xFFE4E4EC)),
                boxShadow: const [BoxShadow(color: Color(0x0A000000), blurRadius: 6, offset: Offset(0, 2))],
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [child]),
            ),
          ),
        );
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final t in types)
        chip(
          label: t.label,
          onTap: () => onType(t),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 18, height: 18, decoration: BoxDecoration(color: _typeSwatch(t), borderRadius: BorderRadius.circular(6))),
            const SizedBox(width: 6),
            NText(t.label, size: 13, weight: 800, maxLines: 1),
          ]),
        ),
      chip(label: 'بیشتر', onTap: onMore, child: const NText('بیشتر…', size: 13, weight: 800, color: AppColors.gray, maxLines: 1)),
    ]);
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
                color: Colors.white,
                borderRadius: BorderRadius.circular(100),
                border: Border.all(color: const Color(0xFFE4E4EC)),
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
      ..color = const Color(0xFFD8D8E2)
      ..strokeWidth = 1.5;
    for (var x = 0.0; x < size.width; x += 9) {
      canvas.drawLine(Offset(x, size.height - 1), Offset(x + 5, size.height - 1), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Under the block being worked on: an orange «+» that opens the block
/// types right there.
class _BlockGap extends StatelessWidget {
  const _BlockGap({required this.open, required this.onOpen, required this.onType, required this.onMore});

  final bool open;
  final VoidCallback onOpen;
  final ValueChanged<OwnBlockType> onType;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final line = Semantics(
      button: true,
      label: open ? 'بستن' : 'اینجا بلاک اضافه کن',
      child: GestureDetector(
        onTap: onOpen,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          height: 48,
          child: Row(children: [
            Expanded(child: Container(height: 1.5, color: const Color(0x55F14922))),
            Container(
              width: 34,
              height: 34,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
              child: Icon(open ? Icons.close_rounded : Icons.add_rounded, size: 20, color: Colors.white),
            ),
            Expanded(child: Container(height: 1.5, color: const Color(0x55F14922))),
          ]),
        ),
      ),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      line,
      AnimatedSize(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: open
            ? Container(
                margin: const EdgeInsets.only(top: 2, bottom: 6),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: const [
                    BoxShadow(color: Color(0x2119192D), blurRadius: 34, offset: Offset(0, 14)),
                    BoxShadow(color: Color(0x0F19192D), blurRadius: 6, offset: Offset(0, 2)),
                  ],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const NText('اینجا اضافه کن:', size: 11.5, weight: 700, color: AppColors.gray),
                  const SizedBox(height: 8),
                  _TypeChips(types: _quickTypes, onType: onType, onMore: onMore),
                ]),
              )
            : const SizedBox(width: double.infinity),
      ),
    ]);
  }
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
            color: on ? AppColors.black1 : Colors.white,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: on ? AppColors.black1 : const Color(0xFFDADDE3), width: 1.5),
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

class _CtxButton extends StatelessWidget {
  const _CtxButton({required this.icon, required this.label, this.onTap, this.color});

  final Widget icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fg = onTap == null ? const Color(0x55FFFFFF) : (color ?? Colors.white);
    return Expanded(
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: label,
        excludeSemantics: true,
        child: Pressable(
          onTap: onTap,
          child: Container(
            height: 52,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconTheme(data: IconThemeData(size: 19, color: fg), child: icon),
              const SizedBox(height: 2),
              NText(label, size: 10.5, weight: 800, color: fg, align: TextAlign.center, maxLines: 1),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Tool extends StatelessWidget {
  const _Tool({required this.child, required this.onTap, this.background = AppColors.gray1, this.label});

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

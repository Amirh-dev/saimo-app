import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/chat_format.dart' show voiceTimeLabel;
import 'package:simo_learn/presentation/screens/chat/attachments/voice_player.dart';
import 'package:simo_learn/presentation/screens/notes/box_art.dart';
import 'package:simo_learn/presentation/screens/notes/note_detail_screen.dart';
import 'package:simo_learn/presentation/screens/notes/note_reader_screen.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_note_screen.dart';
import 'package:simo_learn/presentation/screens/notes/report_sheet.dart';
import 'package:simo_learn/presentation/widgets/math_text.dart';
import 'package:simo_learn/presentation/widgets/re_button.dart';
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart' show toPersianNumber;
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';

/// Today's review: one card at a time. The student tries to remember, flips
/// the card, then says whether they knew it; FSRS on the server decides when
/// the card comes back. Cards come in Anki's types: basic, typed (type the
/// answer), cloze (fill the blanks), occlusion (name the hidden part of a
/// picture) and choice (a test question with its options).
///
/// A self-graded answer («یادم بود» / «یادم نبود») is sent a few seconds late,
/// so «برگردون» can take it back without the server ever seeing it.
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, this.noteId, this.subject, this.initialItems, this.cards, this.again = false, this.noteIds, this.title});

  /// Only this note's cards; all due cards when null.
  final String? noteId;

  /// With the free deck's [noteId]: only the free cards of this subject.
  final String? subject;

  /// Cards to show instead of loading the queue (tests and previews).
  final List<ReviewItem>? initialItems;

  /// Just these cards (from the search). The ones due today are graded as
  /// always; the others are only practice, so their turn doesn't move.
  final List<ReviewItem>? cards;

  /// «یک دور دیگر»: all of [cards] are only practice, even those due.
  final bool again;

  /// The notes of one binder, reviewed together.
  final List<String>? noteIds;

  /// The binder's name, for the end page («مرور دفتر فیزیک تمام شد»).
  final String? title;

  /// How long «برگردون» stays.
  static Duration undoWindow = const Duration(seconds: 4);

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

/// An answer waiting out the undo window, with what to restore on undo.
class _Pending {
  _Pending({
    required this.item,
    required this.remembered,
    required this.practice,
    required this.index,
    required this.reviewed,
    required this.rememberedCount,
    required this.forgottenCount,
    required this.itemCount,
    required this.practiceSet,
    required this.missed,
  });

  final ReviewItem item;
  final bool remembered;
  final bool practice;
  final int index, reviewed, rememberedCount, forgottenCount, itemCount;
  final Set<int> practiceSet;
  final List<ReviewItem> missed;
  Timer? timer;
}

bool _selfGraded(ReviewKind k) => k == ReviewKind.basic || k == ReviewKind.cloze || k == ReviewKind.occlusion;

class _ReviewScreenState extends State<ReviewScreen> with SingleTickerProviderStateMixin {
  List<ReviewItem>? _items;
  int _index = 0;
  int _reviewed = 0;
  int _total = 0;
  int _remembered = 0;
  int _forgotten = 0;
  // From the server's answers: cards that went up a compartment, and that
  // reached «یاد گرفتم».
  int _movedUp = 0;
  int _learnedNow = 0;
  final DateTime _started = DateTime.now();
  // Cards forgotten in this session come back once at its end, as practice:
  // they are not graded again (the server already moved them to tomorrow).
  final Set<int> _practice = {};

  /// Practice cards that aren't due yet (see [ReviewScreen.cards]).
  final Set<int> _early = {};

  /// Cards not remembered the first time they were asked, for the end page,
  /// and how many were.
  final List<ReviewItem> _missed = [];
  int _asked = 0;
  bool _revealed = false;
  bool _failed = false;
  _Pending? _pending;

  // typed cards
  final _typed = TextEditingController();
  String _typedAnswer = '';
  bool? _typedRight;
  // choice cards
  int? _picked;

  // The flip when the answer shows.
  late final AnimationController _flip = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  // Swiping a revealed card: right «یادم بود», left «یادم نبود».
  double _drag = 0;

  final _focus = FocusNode(debugLabel: 'review');

  @override
  void initState() {
    super.initState();
    final given = widget.initialItems;
    if (given != null) {
      _items = [...given];
      _total = given.length;
    } else if (widget.cards case final cards?) {
      bool graded(ReviewItem c) => c.due && !widget.again;
      _items = [...cards.where(graded), ...cards.where((c) => !graded(c))];
      _total = cards.length;
      for (var i = cards.where(graded).length; i < cards.length; i++) {
        _practice.add(i);
        _early.add(i);
      }
    } else {
      _load();
    }
    _typed.addListener(() => setState(() {}));
  }

  Future<void> _load() async {
    final repo = NotesStore.instance.repository;
    if (repo == null) return;
    setState(() => _failed = false);
    try {
      final ids = widget.noteIds;
      final items = ids == null ? await repo.reviewQueue(noteId: widget.noteId, subject: widget.subject) : await _binderQueue(repo, ids);
      if (!mounted) return;
      setState(() {
        _items = items;
        _index = 0;
        _total = items.length;
        _resetCard();
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// Today's cards of several notes. The first request goes alone: it may
  /// spread leftover cards over the next days on the server.
  static Future<List<ReviewItem>> _binderQueue(NotesRepository repo, List<String> ids) async {
    if (ids.isEmpty) return const [];
    final first = await repo.reviewQueue(noteId: ids.first, limit: 200);
    final rest = await Future.wait([for (final id in ids.skip(1)) repo.reviewQueue(noteId: id, limit: 200)]);
    return [...first, for (final r in rest) ...r];
  }

  void _resetCard() {
    _revealed = false;
    _typedRight = null;
    _typedAnswer = '';
    _picked = null;
    _drag = 0;
    _flip.value = 0;
    _typed.clear();
  }

  bool get _reduceMotion => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  void _reveal() {
    final items = _items;
    if (items == null || _index >= items.length || _revealed) return;
    HapticFeedback.selectionClick();
    setState(() => _revealed = true);
    if (_selfGraded(items[_index].kind) && !_reduceMotion) _flip.forward(from: 0);
  }

  void _checkTyped(ReviewItem item) {
    if (_typed.text.trim().isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _typedAnswer = _typed.text.trim();
      _typedRight = item.checkTyped(_typed.text);
      _revealed = true;
    });
  }

  void _pick(int i) {
    if (_revealed) return;
    HapticFeedback.selectionClick();
    setState(() {
      _picked = i;
      _revealed = true;
    });
  }

  /// Two answers only: 1 «یادم نبود», 3 «یادم بود».
  void _rate(bool remembered) {
    final items = _items;
    if (items == null || _index >= items.length) return;
    final item = items[_index];
    final practice = _practice.contains(_index);
    // Asked for the first time, not the repeat at the end of this review.
    final first = !practice || _early.contains(_index);
    // The answer before this one is final now.
    _commitPending();
    final p = _Pending(
      item: item,
      remembered: remembered,
      practice: practice,
      index: _index,
      reviewed: _reviewed,
      rememberedCount: _remembered,
      forgottenCount: _forgotten,
      itemCount: items.length,
      practiceSet: {..._practice},
      missed: [..._missed],
    );
    HapticFeedback.selectionClick();
    setState(() {
      if (first) {
        _asked++;
        if (!remembered) _missed.add(item);
      }
      if (!practice) {
        _reviewed++;
        if (remembered) {
          _remembered++;
        } else {
          _forgotten++;
          // Once more at the end of this session, then tomorrow.
          _practice.add(items.length);
          items.add(item);
        }
      }
      _index++;
      _resetCard();
    });
    final done = _index >= items.length;
    if (done) NotesStore.instance.changed();
    if (_selfGraded(item.kind) && !done) {
      p.timer = Timer(ReviewScreen.undoWindow, _commitPending);
      setState(() => _pending = p);
    } else {
      _send(p);
    }
  }

  void _commitPending() {
    final p = _pending;
    if (p == null) return;
    p.timer?.cancel();
    _pending = null;
    if (mounted) setState(() {});
    _send(p);
  }

  /// Takes the last answer back: the card shows again, answer side up.
  void _undo() {
    final p = _pending;
    final items = _items;
    if (p == null || items == null) return;
    p.timer?.cancel();
    HapticFeedback.selectionClick();
    setState(() {
      _pending = null;
      items.removeRange(p.itemCount, items.length);
      _practice
        ..clear()
        ..addAll(p.practiceSet);
      _index = p.index;
      _reviewed = p.reviewed;
      _remembered = p.rememberedCount;
      _forgotten = p.forgottenCount;
      if (!p.practice || _early.contains(p.index)) _asked--;
      _missed
        ..clear()
        ..addAll(p.missed);
      _resetCard();
      _revealed = true;
      _flip.value = 1;
    });
  }

  Future<void> _send(_Pending p) async {
    final repo = NotesStore.instance.repository;
    if (p.practice || repo == null || widget.initialItems != null) return;
    try {
      final level = await repo.rate(p.item.id, p.remembered ? 3 : 1);
      if (!mounted) return;
      setState(() {
        if (level > p.item.level) _movedUp++;
        if (level == 5 && p.item.level < 5) _learnedNow++;
      });
      NotesStore.instance.changed();
    } catch (_) {
      if (!mounted) return;
      showReToast(context, 'ثبت ناموفق بود. دوباره امتحان کنید.', ReToastType.error);
      // Ask the card again, graded, at the end of this session.
      setState(() {
        _reviewed--;
        if (p.remembered) {
          _remembered--;
        } else {
          _forgotten--;
          _missed.remove(p.item);
        }
        _asked--;
        _items?.add(p.item);
      });
    }
  }

  /// The card's place in its note, opened over the review: coming back shows
  /// the same card (or the end page) again.
  Future<void> _openInNote(ReviewItem item) async {
    final nav = Navigator.of(context);
    if (item.ownNote) {
      await nav.push(MaterialPageRoute<void>(builder: (_) => OwnNoteScreen(noteId: item.noteId, jumpToCard: item.itemKey, reviewing: _cardLine(item))));
      return;
    }
    final repo = NotesStore.instance.repository;
    final section = item.sectionKey;
    if (repo != null && section != null) {
      try {
        final detail = await repo.detail(item.noteId);
        if (!mounted) return;
        await nav.push(MaterialPageRoute<void>(builder: (_) => NoteReaderScreen(detail: detail, sectionKey: section)));
        return;
      } catch (_) {
        // fall back to the note's page
      }
    }
    if (!mounted) return;
    await nav.push(MaterialPageRoute<void>(builder: (_) => NoteDetailScreen(noteId: item.noteId)));
  }

  /// The missed cards once more, only as practice.
  void _goAgain() => Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => ReviewScreen(cards: [..._missed], again: true)));

  void _menu(ReviewItem item) {
    Widget row(IconData icon, String title, String sub, VoidCallback onTap) => InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(16)),
                child: Icon(icon, color: AppColors.black1),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  NText(title, size: 14.5, weight: 900, maxLines: 1),
                  NText(sub, size: 12, weight: 500, color: AppColors.gray, maxLines: 1),
                ]),
              ),
            ]),
          ),
        );
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (sheet) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(100)),
                ),
              ),
              if (!item.free)
                row(Icons.menu_book_rounded, 'این کارت در جزوه', item.noteTitle, () {
                  Navigator.of(sheet).pop();
                  _openInNote(item);
                }),
              if (!item.ownNote)
                row(Icons.flag_rounded, 'اشکال دارد؟ گزارش بدهید', 'جواب غلط، غلط تایپی، عکس خراب', () {
                  Navigator.of(sheet).pop();
                  showNoteReportSheet(context, noteId: item.noteId, questionKey: item.itemKey);
                }),
            ]),
          ),
        ),
      ),
    );
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final items = _items;
    if (items == null || _index >= items.length) return KeyEventResult.ignored;
    final item = items[_index];
    final k = e.logicalKey;
    final isZ = k == LogicalKeyboardKey.keyZ && (HardwareKeyboard.instance.isControlPressed || HardwareKeyboard.instance.isMetaPressed);
    if (isZ && _pending != null) {
      _undo();
      return KeyEventResult.handled;
    }
    // The typed card's field keeps its keys.
    if (item.kind == ReviewKind.typed && !_revealed) return KeyEventResult.ignored;
    int? digit;
    for (final (i, a, b) in [
      (1, LogicalKeyboardKey.digit1, LogicalKeyboardKey.numpad1),
      (2, LogicalKeyboardKey.digit2, LogicalKeyboardKey.numpad2),
      (3, LogicalKeyboardKey.digit3, LogicalKeyboardKey.numpad3),
      (4, LogicalKeyboardKey.digit4, LogicalKeyboardKey.numpad4)
    ]) {
      if (k == a || k == b) digit = i;
    }
    final go = k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter;
    if (!_revealed) {
      if (item.kind == ReviewKind.choice && digit != null && digit <= item.options.length) {
        _pick(digit - 1);
        return KeyEventResult.handled;
      }
      if (go) {
        _reveal();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (_selfGraded(item.kind)) {
      if (digit == 1 || digit == 2) {
        _rate(digit == 2);
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (go) {
      _rate(_autoRight(item));
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  bool _autoRight(ReviewItem item) => item.kind == ReviewKind.choice ? _picked != null && _picked == item.correctChoice : _typedRight == true;

  @override
  void dispose() {
    // An answer still in its undo window counts.
    final p = _pending;
    if (p != null) {
      p.timer?.cancel();
      _pending = null;
      _send(p);
    }
    _typed.dispose();
    _flip.dispose();
    _focus.dispose();
    NotesStore.instance.changed();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final done = items != null && _index >= items.length && items.isNotEmpty;
    final active = items != null && !done && items.isNotEmpty;
    if (done) {
      return _Done(
        reviewed: widget.cards == null ? _reviewed : _total,
        title: widget.cards != null
            ? 'این کارت‌ها تمام شد'
            : widget.title == null
                ? null
                : 'مرور ${widget.title} تمام شد',
        asked: _asked,
        missed: _missed,
        onOpen: _openInNote,
        onAgain: _goAgain,
        movedUp: _movedUp,
        learnedNow: _learnedNow,
        minutes: (DateTime.now().difference(_started).inSeconds / 60).ceil().clamp(1, 999),
        noteTitle: widget.noteId == null ? null : items.first.noteTitle,
        onlyOneNote: widget.noteId != null || widget.noteIds != null,
      );
    }
    final pending = _pending;
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Stack(children: [
        NotesPage(
          bottom: active ? _bottom(items[_index]) : null,
          child: Column(
            children: [
              if (active) _topBar() else const NotesTopBar(title: 'مرور امروز', close: true),
              Expanded(
                child: _failed
                    ? NMessage(title: 'کارت‌ها باز نشدند', body: 'اینترنت خود را بررسی کنید.', action: 'دوباره امتحان کنید', onAction: _load)
                    : items == null
                        ? const Center(child: ReDotsLoader(color: AppColors.black1))
                        : items.isEmpty
                            ? NMessage(
                                title: 'فعلا کارتی برای مرور نیست',
                                body: 'دکمهٔ جعبه را کنار جمله‌های مهم جزوه بزنید تا به جعبهٔ شما بیایند.',
                                iconWidget: const BoxIcon(size: 30),
                                action: 'باشه',
                                onAction: () => Navigator.of(context).pop(),
                              )
                            : _cardArea(items[_index], items.length - _index - 1),
              ),
            ],
          ),
        ),
        if (active)
          Positioned(
            left: 24,
            right: 24,
            bottom: 112 + MediaQuery.paddingOf(context).bottom,
            child: IgnorePointer(
              ignoring: pending == null,
              child: AnimatedSlide(
                offset: pending == null ? const Offset(0, 0.4) : Offset.zero,
                duration: const Duration(milliseconds: 200),
                child: AnimatedOpacity(
                  opacity: pending == null ? 0 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: pending == null ? const SizedBox(height: 52) : _UndoBar(pending: pending, onUndo: _undo),
                ),
              ),
            ),
          ),
      ]),
    );
  }

  Widget _topBar() {
    final seen = widget.cards == null ? _reviewed : _index;
    final left = (seen / (_total == 0 ? 1 : _total)).clamp(0.0, 1.0);
    final at = math.min(seen + 1, _total);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Row(children: [
        NRoundButton(icon: Icons.close_rounded, label: 'بستن', onTap: () => Navigator.of(context).maybePop()),
        const SizedBox(width: 14),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(100),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: left),
              duration: const Duration(milliseconds: 300),
              builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 10, backgroundColor: AppColors.gray2, color: AppColors.black1),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Semantics(
          container: true,
          label: 'کارت ${faNum(at)} از ${faNum(_total)}',
          excludeSemantics: true,
          child: NText('${faNum(at)} از ${faNum(_total)}', size: 14, weight: 900, maxLines: 1),
        ),
        if (_forgotten > 0) ...[
          const SizedBox(width: 6),
          Container(
            height: 24,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(100)),
            child: NText('+${faNum(_forgotten)} دوباره', size: 11, weight: 800, color: AppColors.gray, maxLines: 1),
          ),
        ],
      ]),
    );
  }

  /// The card, with the cards still waiting stacked under it (two at most,
  /// fewer near the end).
  Widget _cardArea(ReviewItem item, int waiting) {
    final layers = math.min(2, waiting);
    final canSwipe = _revealed && _selfGraded(item.kind);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 8),
      child: LayoutBuilder(builder: (context, c) {
        final width = c.maxWidth;
        final threshold = width * 0.28;
        final pull = (_drag.abs() / threshold).clamp(0.0, 1.0);
        Widget card = AnimatedBuilder(
          animation: _flip,
          builder: (context, _) {
            final v = _flip.isAnimating ? _flip.value : (_revealed ? 1.0 : 0.0);
            final showBack = _selfGraded(item.kind) ? v >= 0.5 : _revealed;
            final angle = _selfGraded(item.kind) && _flip.isAnimating ? (v < 0.5 ? v * math.pi : (v - 1) * math.pi) : 0.0;
            final face = _face(item, showBack);
            if (angle == 0) return face;
            return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0012)
                  ..rotateY(angle),
                child: face);
          },
        );
        if (canSwipe && _drag != 0) {
          final yes = _drag > 0;
          card = Stack(children: [
            card,
            Positioned.fill(
              child: IgnorePointer(
                child: Opacity(
                  opacity: pull,
                  child: Container(
                    decoration: BoxDecoration(
                      color: (yes ? AppColors.success : kWrongInk).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(color: yes ? AppColors.success : kWrongInk, width: 3),
                    ),
                    alignment: const Alignment(0, -0.55),
                    child: Transform.rotate(
                      angle: yes ? 0.12 : -0.12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                        decoration: BoxDecoration(color: yes ? AppColors.success : const ThemeColor(0xFFC41A1A, 0xFFD8393F), borderRadius: BorderRadius.circular(16)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(yes ? Icons.check_rounded : Icons.replay_rounded, color: Colors.white),
                          const SizedBox(width: 6),
                          NText(yes ? 'یادم بود' : 'یادم نبود', size: 18, weight: 1000, color: Colors.white, maxLines: 1),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ]);
          card = Transform.translate(offset: Offset(_drag, 0), child: Transform.rotate(angle: _drag / width * 0.25, child: card));
        }
        card = GestureDetector(
          onHorizontalDragUpdate: canSwipe ? (d) => setState(() => _drag += d.delta.dx) : null,
          onHorizontalDragEnd: canSwipe
              ? (d) {
                  final v = d.primaryVelocity ?? 0;
                  if (_drag.abs() > threshold || v.abs() > 900) {
                    _rate((_drag != 0 ? _drag : v) > 0);
                  } else {
                    setState(() => _drag = 0);
                  }
                }
              : null,
          onHorizontalDragCancel: canSwipe ? () => setState(() => _drag = 0) : null,
          child: card,
        );
        return Stack(clipBehavior: Clip.none, children: [
          for (var i = layers; i >= 1; i--)
            Positioned(
              left: 14.0 * i,
              right: 14.0 * i,
              top: 12.0 * i,
              bottom: 24 - 12.0 * i,
              child: DecoratedBox(
                decoration: BoxDecoration(color: i == 1 ? const ThemeColor(0xFFE6E6EC, 0xFF2A3152) : const ThemeColor(0xFFDADAE1, 0xFF2A3152), borderRadius: BorderRadius.circular(32)),
              ),
            ),
          Positioned.fill(
            bottom: 24,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(a), child: child),
              ),
              child: KeyedSubtree(key: ValueKey('${item.id}-$_index'), child: card),
            ),
          ),
        ]);
      }),
    );
  }

  /// One side of the card.
  Widget _face(ReviewItem item, bool revealed) {
    final tapToReveal = !revealed && _selfGraded(item.kind);
    final practice = _practice.contains(_index);
    final body = switch (item.kind) {
      ReviewKind.typed => _typedBody(item, revealed),
      ReviewKind.cloze => _clozeBody(item, revealed),
      ReviewKind.occlusion => _occlusionBody(item, revealed),
      ReviewKind.choice => _choiceBody(item, revealed),
      ReviewKind.basic => _basicBody(item, revealed),
    };
    return GestureDetector(
      onTap: tapToReveal ? _reveal : null,
      behavior: HitTestBehavior.opaque,
      child: Container(
        // Less on the left: the «⋯» brings its own 44 px tap area.
        padding: const EdgeInsets.fromLTRB(12, 14, 20, 14),
        decoration: BoxDecoration(
          color: AppColors.whiteSec,
          borderRadius: BorderRadius.circular(32),
          boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 32, offset: Offset(0, 16))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Flexible(child: NPill(item.noteTitle)),
            const SizedBox(width: 8),
            _LevelDots(level: item.level),
            if (practice) ...[const SizedBox(width: 8), NPill(_early.contains(_index) ? 'فقط تمرین' : 'یک بار دیگر، برای تمرین')],
            const Spacer(),
            Semantics(
              container: true,
              button: true,
              label: 'بیشتر',
              excludeSemantics: true,
              child: InkResponse(
                onTap: () => _menu(item),
                radius: 24,
                child: const SizedBox(width: 44, height: 44, child: Icon(Icons.more_horiz_rounded, color: AppColors.gray, size: 26)),
              ),
            ),
          ]),
          Expanded(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: LayoutBuilder(
                builder: (context, c) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: c.maxHeight),
                    child: Align(
                      alignment: item.kind == ReviewKind.choice ? Alignment.topCenter : Alignment.center,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          ...body,
                          if (revealed && item.backNote != null) ...[const SizedBox(height: 14), _backNote(item)],
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (tapToReveal)
            const Padding(
              padding: EdgeInsetsDirectional.only(end: 8),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.touch_app_rounded, size: 16, color: AppColors.gray),
                SizedBox(width: 6),
                NText('یادتان آمد؟ بزنید تا برگردد', size: 12, weight: 600, color: AppColors.gray, maxLines: 1),
              ]),
            ),
        ]),
      ),
    );
  }

  /// The card's extra note: «چرا؟» under a question, a plain hint otherwise.
  Widget _backNote(ReviewItem item) {
    final why = item.kind == ReviewKind.choice || item.kind == ReviewKind.typed;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: why ? kAmberSoft : AppColors.gray1, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (why) ...[const NText('چرا؟', size: 13, weight: 1000, maxLines: 1), const SizedBox(height: 2)],
        NText(item.backNote!, size: 13, weight: 500, color: AppColors.dark9Color, height: 1.9),
      ]),
    );
  }

  List<Widget> _answer(ReviewItem item) => [
        const SizedBox(height: 14),
        const Divider(color: AppColors.gray2, height: 1, indent: 40, endIndent: 40),
        const SizedBox(height: 14),
        if (item.back.isNotEmpty) NText(item.back, size: 22, weight: 1000, height: 1.8, align: TextAlign.center),
        if (item.backImageUrl != null) ...[const SizedBox(height: 12), NoteImage(item.backImageUrl!, height: 150)],
        if (item.backAudioUrl != null) ...[const SizedBox(height: 14), Center(child: _BackVoice(id: 'review-${item.id}', url: item.backAudioUrl!))],
      ];

  List<Widget> _basicBody(ReviewItem item, bool revealed) => [
        if (item.front.isNotEmpty)
          NText(item.front,
              size: revealed ? 14 : 21,
              weight: revealed ? 600 : 900,
              color: revealed ? AppColors.gray : AppColors.black1,
              height: 1.8,
              align: TextAlign.center),
        if (item.frontImageUrl != null) ...[const SizedBox(height: 12), NoteImage(item.frontImageUrl!, height: 150)],
        if (revealed) ..._answer(item),
      ];

  List<Widget> _typedBody(ReviewItem item, bool revealed) {
    final right = _typedRight;
    final input = TextStyle(fontFamily: AppFonts.iranSansVar, fontVariations: AppFonts.fontVariations(800), fontSize: 17, color: AppColors.black1);
    return [
      NText(item.front, size: 21, weight: 900, height: 1.8, align: TextAlign.center),
      if (item.frontImageUrl != null) ...[const SizedBox(height: 12), NoteImage(item.frontImageUrl!, height: 150)],
      const SizedBox(height: 18),
      if (!revealed || right == true)
        Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(color: right == true ? kRightSoft : AppColors.gray1, borderRadius: BorderRadius.circular(18)),
          alignment: Alignment.center,
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _typed,
                enabled: !revealed,
                textAlign: TextAlign.right,
                textDirection: TextDirection.rtl,
                onSubmitted: (_) => _checkTyped(item),
                style: input,
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  hintText: 'جواب خود را بنویسید',
                  hintStyle: TextStyle(fontFamily: AppFonts.iranSansVar, fontVariations: AppFonts.fontVariations(500), fontSize: 15, color: AppColors.gray),
                ),
              ),
            ),
            if (right == true) const Icon(Icons.check_circle_rounded, color: kRightInk, size: 24),
          ]),
        )
      else
        // Wrong, or «نمی‌دونم»: what the student wrote, then the answer.
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(20)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_typedAnswer.isNotEmpty) ...[
              Row(children: [
                const NText('شما نوشتید', size: 12.5, weight: 700, color: AppColors.gray, maxLines: 1),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _typedAnswer,
                    textAlign: TextAlign.left,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: input.copyWith(color: kWrongInk, decoration: TextDecoration.lineThrough, decorationColor: kWrongInk),
                  ),
                ),
              ]),
              const Divider(color: AppColors.gray2, height: 18),
            ],
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(padding: EdgeInsets.only(top: 4), child: NText('جواب', size: 12.5, weight: 700, color: AppColors.gray, maxLines: 1)),
              const SizedBox(width: 12),
              Expanded(child: NText(item.back, size: 20, weight: 1000, color: kRightInk, align: TextAlign.left, height: 1.7)),
            ]),
          ]),
        ),
      if (revealed && item.backImageUrl != null) ...[const SizedBox(height: 12), NoteImage(item.backImageUrl!, height: 150)],
    ];
  }

  List<Widget> _clozeBody(ReviewItem item, bool revealed) {
    TextStyle style(double weight, Color color, {Color? background}) => TextStyle(
          fontFamily: AppFonts.iranSansVar,
          fontVariations: AppFonts.fontVariations(weight),
          fontSize: 20,
          height: 2.2,
          letterSpacing: -0.5,
          color: color,
          backgroundColor: background,
        );
    InlineSpan blank(ReviewClozePart p) {
      final text = toPersianNumber(p.text, separated: false);
      if (revealed) {
        // A long answer wraps as text; a short one sits in a green pill.
        if (MathText.hasMath(p.text)) {
          return WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: BoxDecoration(color: kRightSoft, borderRadius: BorderRadius.circular(10)),
              child: MathText(p.text, style: style(1000, kRightInk).copyWith(height: 1.7), textAlign: TextAlign.center),
            ),
          );
        }
        if (text.length > 24) return TextSpan(text: ' $text ', style: style(1000, kRightInk, background: kRightSoft));
        return WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(color: kRightSoft, borderRadius: BorderRadius.circular(10)),
            child: Text(text, style: style(1000, kRightInk).copyWith(height: 1.7)),
          ),
        );
      }
      return WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Semantics(
          container: true,
          label: 'جای خالی',
          child: Container(
            width: (text.length * 9.0).clamp(56.0, 160.0),
            height: 34,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const ThemeColor(0xFFF1F1F5, 0xFF141930),
              borderRadius: BorderRadius.circular(10),
              border: Border(bottom: BorderSide(color: AppColors.black1.withValues(alpha: 0.55), width: 2.5)),
            ),
            child: const NText('؟', size: 16, weight: 1000, color: AppColors.gray, maxLines: 1),
          ),
        ),
      );
    }

    return [
      Text.rich(
        TextSpan(children: [
          for (final p in item.cloze)
            if (!p.blank) ...mathSpans(p.text, style(800, AppColors.black1)) else blank(p),
        ]),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.center,
      ),
    ];
  }

  /// A revealed place's answer: its برچسب name, else the card's back.
  String _maskAnswer(ReviewItem item, ReviewMask m) {
    final label = (m.label ?? '').trim();
    return label.isNotEmpty ? label : item.back.trim();
  }

  List<Widget> _occlusionBody(ReviewItem item, bool revealed) {
    final url = item.frontImageUrl;
    final targets = item.masks.where((m) => m.target).toList();
    // One place: its answer reads under the picture, never over it, where a
    // long name would be cut off or hide the figure. Several places: each
    // name has to sit on its own place.
    final below = targets.length > 1 ? '' : (targets.isEmpty ? item.back.trim() : _maskAnswer(item, targets.first));
    return [
      NText(revealed ? 'بخش علامت‌خورده:' : (item.front.trim().isEmpty ? 'زیر «؟» چه بود؟' : item.front), size: 15, weight: 800, color: revealed ? AppColors.gray : AppColors.black1),
      const SizedBox(height: 12),
      if (url != null)
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: NoteImage(
            url,
            fitWidth: true,
            overlay: LayoutBuilder(builder: (context, c) {
              final size = c.biggest;
              return Stack(children: [
                for (final m in item.masks)
                  if (!m.target)
                    Positioned.fromRect(
                      rect: _maskRect(m, size),
                      child: DecoratedBox(decoration: BoxDecoration(color: const ThemeColor(0xFFD9D9DF, 0xFF2A3152), borderRadius: BorderRadius.circular(8))),
                    ),
                // The asked places go last, so no other mask covers them.
                for (final m in targets)
                  if (!revealed)
                    Positioned.fromRect(
                      rect: _maskRect(m, size, least: const Size(30, 22)),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(8)),
                        child: const Icon(Icons.question_mark_rounded, color: Colors.white, size: 16),
                      ),
                    )
                  else if (below.isNotEmpty || _maskAnswer(item, m).isEmpty)
                    Positioned.fromRect(
                      rect: _maskRect(m, size, grow: 3),
                      child: DecoratedBox(
                        decoration: BoxDecoration(border: Border.all(color: kRightInk, width: 2), borderRadius: BorderRadius.circular(8)),
                      ),
                    )
                  else
                    Positioned.fill(
                      child: CustomSingleChildLayout(
                        delegate: _InsidePicture(_maskRect(m, size).center),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: kRightFill, borderRadius: BorderRadius.circular(14)),
                          child: NText(_maskAnswer(item, m), size: 13, weight: 900, color: Colors.white, align: TextAlign.center),
                        ),
                      ),
                    ),
              ]);
            }),
          ),
        ),
      if (revealed && below.isNotEmpty) ...[
        const SizedBox(height: 14),
        NText(below, size: 20, weight: 1000, height: 1.7, color: kRightInk, align: TextAlign.center),
      ],
    ];
  }

  /// Where a mask lies on a picture of [size], kept inside the picture. Thin
  /// book labels are only a few pixels high on a phone: [least] keeps room
  /// for the «؟».
  Rect _maskRect(ReviewMask m, Size size, {Size least = Size.zero, double grow = 0}) {
    final raw = Rect.fromLTWH(size.width * m.x / 100, size.height * m.y / 100, size.width * m.w / 100, size.height * m.h / 100).inflate(grow);
    final w = math.min(math.max(raw.width, least.width), size.width);
    final h = math.min(math.max(raw.height, least.height), size.height);
    final left = (raw.center.dx - w / 2).clamp(0.0, size.width - w);
    final top = (raw.center.dy - h / 2).clamp(0.0, size.height - h);
    return Rect.fromLTWH(left, top, w, h);
  }

  List<Widget> _choiceBody(ReviewItem item, bool revealed) {
    return [
      NText(item.front, size: 17, weight: 900, height: 1.85),
      if (item.frontImageUrl != null) ...[const SizedBox(height: 12), NoteImage(item.frontImageUrl!, height: 150)],
      const SizedBox(height: 14),
      for (var i = 0; i < item.options.length; i++) ...[
        if (i > 0) const SizedBox(height: 8),
        _ChoiceOption(
          index: i,
          option: item.options[i],
          state: !revealed
              ? _OptState.idle
              : i == item.correctChoice
                  ? _OptState.right
                  : i == _picked
                      ? _OptState.wrong
                      : _OptState.dim,
          onTap: () => _pick(i),
        ),
      ],
    ];
  }

  Widget _bottom(ReviewItem item) {
    if (!_revealed) {
      final Widget main = switch (item.kind) {
        ReviewKind.typed => ReButton(text: 'بررسی جواب', background: AppColors.inverse, onPressed: _typed.text.trim().isEmpty ? null : () => _checkTyped(item)),
        ReviewKind.choice => ReButton(text: 'نمی‌دانم، جواب را نشان بده', background: AppColors.inverse, onPressed: _reveal),
        _ => ReButton(text: 'دیدن جواب', background: AppColors.inverse, onPressed: _reveal),
      };
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          main,
          if (item.kind == ReviewKind.typed)
            TextButton(
              onPressed: _reveal,
              child: const NText('نمی‌دانم، جواب را نشان بده', size: 13, weight: 700, color: AppColors.gray, align: TextAlign.center),
            ),
        ]),
      );
    }
    // Choice and typed cards grade themselves.
    if (!_selfGraded(item.kind)) {
      final right = _autoRight(item);
      final practice = _practice.contains(_index);
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(right ? Icons.check_circle_rounded : Icons.replay_rounded, size: 18, color: right ? kRightInk : AppColors.gray),
            const SizedBox(width: 6),
            Flexible(
              child: NText(
                right
                    ? (practice ? 'آفرین، درست بود.' : 'آفرین، درست بود؛ ${dueLabel(item.intervals[2])} می‌آید.')
                    : (_early.contains(_index)
                        ? 'اشکالی ندارد؛ به نوبتش دوباره می‌پرسیم.'
                        : practice
                            ? 'اشکالی ندارد؛ فردا دوباره می‌پرسیم.' : 'اشکالی ندارد؛ آخر همین مرور دوباره می‌پرسیم.'),
                size: 13,
                weight: 700,
                color: right ? kRightInk : AppColors.dark9Color,
                maxLines: 1,
              ),
            ),
          ]),
          const SizedBox(height: 10),
          ReButton(text: 'بعدی', background: AppColors.inverse, onPressed: () => _rate(right)),
        ]),
      );
    }
    final practice = _practice.contains(_index), early = _early.contains(_index);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
      child: Row(children: [
        Expanded(
          child: _RateButton(
            yes: false,
            sub: early ? 'نوبتش عوض نمی‌شود' : practice ? 'فردا دوباره' : 'فردا، و یک بار آخر همین مرور',
            onTap: () => _rate(false),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _RateButton(
            yes: true,
            sub: early ? 'نوبتش عوض نمی‌شود' : practice ? 'فردا هم می‌آید' : dueLabel(item.intervals[2]),
            onTap: () => _rate(true),
          ),
        ),
      ]),
    );
  }
}

/// The card's compartment as five dots, the last one green.
class _LevelDots extends StatelessWidget {
  const _LevelDots({required this.level});

  final int level;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: level == 5 ? 'یاد گرفتم' : 'خانهٔ ${faNum(level)}',
      excludeSemantics: true,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i <= 5; i++)
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i <= level ? (i == 5 ? const Color(0xFF1C9A62) : AppColors.inverse) : AppColors.gray2,
            ),
          ),
      ]),
    );
  }
}

/// «یادم بود» / «یادم نبود», shrinking a little while pressed.
class _RateButton extends StatefulWidget {
  const _RateButton({required this.yes, required this.sub, required this.onTap});

  final bool yes;
  final String sub;
  final VoidCallback onTap;

  @override
  State<_RateButton> createState() => _RateButtonState();
}

class _RateButtonState extends State<_RateButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final yes = widget.yes;
    final bg = yes ? AppColors.success : kWrongSoft;
    final fg = yes ? Colors.white : kWrongInk;
    return Semantics(
      container: true,
      button: true,
      label: '${yes ? 'یادم بود' : 'یادم نبود'}، ${widget.sub}',
      excludeSemantics: true,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.95 : 1,
          duration: const Duration(milliseconds: 90),
          child: Container(
            height: 72,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(28),
              boxShadow: yes ? const [BoxShadow(color: Color(0x401AC56A), blurRadius: 16, offset: Offset(0, 8))] : null,
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(yes ? Icons.check_rounded : Icons.replay_rounded, size: 18, color: fg),
                const SizedBox(width: 6),
                NText(yes ? 'یادم بود' : 'یادم نبود', size: 16, weight: 900, color: fg, maxLines: 1),
              ]),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: NText(widget.sub, size: 11.5, weight: 700, color: fg.withValues(alpha: 0.8), align: TextAlign.center, maxLines: 1),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _UndoBar extends StatelessWidget {
  const _UndoBar({required this.pending, required this.onUndo});

  final _Pending pending;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final yes = pending.remembered;
    final text = pending.practice
        ? (yes ? 'یادم بود' : 'یادم نبود')
        : yes
            ? 'یادتان بود؛ ${dueLabel(pending.item.intervals[2])} می‌آید'
            : 'یادتان نبود؛ فردا دوباره می‌آید';
    return Material(
      type: MaterialType.transparency,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          height: 52,
          padding: const EdgeInsetsDirectional.only(start: 16, end: 6),
          decoration: BoxDecoration(color: AppColors.inverse, borderRadius: BorderRadius.circular(100), boxShadow: notesShadow),
          child: Row(children: [
            Icon(yes ? Icons.check_rounded : Icons.replay_rounded, size: 18, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(child: NText(text, size: 13.5, weight: 700, color: Colors.white, maxLines: 1)),
            Semantics(
              container: true,
              button: true,
              label: 'برگرداندن',
              excludeSemantics: true,
              child: InkWell(
                onTap: onUndo,
                borderRadius: BorderRadius.circular(100),
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(100)),
                  child: const Row(children: [
                    // LTR so the arrow reads as undo, not redo.
                    Icon(Icons.undo_rounded, size: 18, color: Colors.white, textDirection: TextDirection.ltr),
                    SizedBox(width: 6),
                    NText('برگرداندن', size: 13.5, weight: 900, color: Colors.white, maxLines: 1),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

enum _OptState { idle, right, wrong, dim }

class _ChoiceOption extends StatelessWidget {
  const _ChoiceOption({required this.index, required this.option, required this.state, required this.onTap});

  final int index;
  final NoteOption option;
  final _OptState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (state) {
      _OptState.right => (kRightSoft, kRightInk),
      _OptState.wrong => (kWrongSoft, kWrongInk),
      _ => (AppColors.gray1, AppColors.black1),
    };
    return Opacity(
      opacity: state == _OptState.dim ? 0.5 : 1,
      child: GestureDetector(
        onTap: state == _OptState.idle ? onTap : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 50),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(18)),
          child: Row(children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: state == _OptState.right ? kRightFill : AppColors.whiteSec, shape: BoxShape.circle),
              child: NText(faNum(index + 1), size: 12, weight: 900, color: state == _OptState.right ? Colors.white : fg, align: TextAlign.center, maxLines: 1),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (option.text != null) NText(option.text!, size: 15, weight: 800, color: fg, height: 1.7),
                if (option.imageUrl != null) NoteImage(option.imageUrl!, height: 90),
              ]),
            ),
            if (state == _OptState.wrong) const NText('جواب شما', size: 11.5, weight: 800, color: kWrongInk, maxLines: 1),
            if (state == _OptState.right) const Icon(Icons.check_rounded, size: 20, color: kRightInk),
          ]),
        ),
      ),
    );
  }
}

/// The end of a review: the box with a check, what happened to the cards,
/// and what's next.
class _Done extends StatefulWidget {
  const _Done({
    required this.reviewed,
    required this.asked,
    required this.missed,
    required this.movedUp,
    required this.learnedNow,
    required this.minutes,
    required this.noteTitle,
    required this.onlyOneNote,
    required this.onOpen,
    required this.onAgain,
    this.title,
  });

  /// Instead of «مرور … تمام شد».
  final String? title;
  final int reviewed, asked, movedUp, learnedNow, minutes;

  /// The cards not remembered the first time they were asked.
  final List<ReviewItem> missed;
  final String? noteTitle;
  final bool onlyOneNote;
  final void Function(ReviewItem item) onOpen;
  final VoidCallback onAgain;

  @override
  State<_Done> createState() => _DoneState();
}

class _DoneState extends State<_Done> {
  @override
  void initState() {
    super.initState();
    // Tomorrow's count and what's left today come from the server.
    unawaited(NotesStore.instance.refresh(force: true));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NotesStore.instance,
      builder: (context, _) {
        final box = NotesStore.instance.box;
        final missed = widget.missed;
        final knew = math.max(0, widget.asked - missed.length);
        final more = widget.onlyOneNote ? box.dueToday : 0;
        final rows = [
          if (widget.movedUp > 0) (Icons.north_rounded, kRightInk, '${faNum(widget.movedUp)} کارت به خانهٔ بعد رفتند'),
          if (widget.learnedNow > 0) (Icons.emoji_events_rounded, const Color(0xFF1C9A62), '${faNum(widget.learnedNow)} کارت به «یاد گرفتم» رسیدند'),
          (Icons.wb_sunny_rounded, AppColors.black1, box.tomorrow > 0 ? 'فردا ${faNum(box.tomorrow)} کارت دارید' : 'فردا خبری نیست'),
        ];
        return NotesPage(
          bottom: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (more > 0)
                ReButton(
                  text: 'بقیه کارت‌ها (${faNum(more)} کارت)',
                  onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => const ReviewScreen())),
                )
              else if (missed.isNotEmpty)
                ReButton(text: 'یک دور دیگر، ${faNum(missed.length)} کارت', onPressed: widget.onAgain)
              else
                ReButton(text: 'باشه', onPressed: () => Navigator.of(context).pop()),
              if (more > 0 || missed.isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (more > 0 && missed.isNotEmpty)
                    TextButton(
                      onPressed: widget.onAgain,
                      child: NText('یک دور دیگر، ${faNum(missed.length)} کارت', size: 14, weight: 800, color: AppColors.black1),
                    ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const NText('پایان', size: 14, weight: 800, color: AppColors.black1),
                  ),
                ]),
              ],
            ]),
          ),
          child: ListView(padding: const EdgeInsets.fromLTRB(24, 16, 24, 24), children: [
            Row(children: [
              NRoundButton(icon: Icons.close_rounded, label: 'بستن', onTap: () => Navigator.of(context).maybePop()),
              const Spacer(),
              if (box.streakDays > 1)
                Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(100)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.local_fire_department_rounded, size: 18, color: AppColors.primary),
                    const SizedBox(width: 4),
                    NText('${faNum(box.streakDays)} روز پشت سر هم', size: 13, weight: 900, color: AppColors.primary, maxLines: 1),
                  ]),
                ),
            ]),
            const SizedBox(height: 18),
            Center(child: SizedBox(height: missed.isEmpty ? 170 : 120, child: const BoxArt(state: BoxArtState.done))),
            const SizedBox(height: 8),
            NText(widget.title ?? (widget.noteTitle != null ? 'مرور ${widget.noteTitle} تمام شد' : 'مرور امروز تمام شد'), size: 21, weight: 1000, align: TextAlign.center),
            const SizedBox(height: 16),
            if (widget.asked > 0)
              _Score(knew: knew, missed: missed.length, minutes: widget.minutes)
            else
              NText('${faNum(widget.reviewed)} کارت، ${faNum(widget.minutes)} دقیقه', size: 13, weight: 600, color: AppColors.gray, align: TextAlign.center),
            if (missed.isNotEmpty) ...[
              const SizedBox(height: 12),
              _MissedCards(cards: missed, onOpen: widget.onOpen),
            ],
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(22), boxShadow: notesSoftShadow),
              child: Column(children: [
                for (final (icon, ink, text) in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      Icon(icon, size: 20, color: ink),
                      const SizedBox(width: 10),
                      Expanded(child: NText(text, size: 14, weight: 800, maxLines: 1)),
                    ]),
                  ),
              ]),
            ),
          ]),
        );
      },
    );
  }
}

/// A card's question in one line, for lists.
String _cardLine(ReviewItem c) {
  var t = c.front.trim();
  if (c.kind == ReviewKind.cloze && c.cloze.isNotEmpty) t = [for (final p in c.cloze) p.blank ? '…' : p.text.trim()].join(' ');
  if (t.isEmpty) t = c.kind == ReviewKind.occlusion ? 'کارت تصویری' : c.back.trim();
  return t.replaceAll('\n', ' ');
}

/// «۹ از ۱۲», with a small bar per card (one long bar for many cards).
class _Score extends StatelessWidget {
  const _Score({required this.knew, required this.missed, required this.minutes});

  final int knew, missed, minutes;

  static const _missedFill = ThemeColor(0xFFF3B3A5, 0xFF8A4A4A);

  @override
  Widget build(BuildContext context) {
    final all = knew + missed;
    Widget bar(Color color) => Container(height: 8, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)));
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(22), boxShadow: notesSoftShadow),
      child: Column(children: [
        NText('${faNum(knew)} از ${faNum(all)}', size: 28, weight: 1000, color: knew > 0 ? kRightInk : AppColors.black1, align: TextAlign.center, maxLines: 1),
        NText('یادتان بود، در ${faNum(minutes)} دقیقه', size: 12.5, weight: 700, color: AppColors.gray, align: TextAlign.center, maxLines: 1),
        const SizedBox(height: 12),
        ExcludeSemantics(
          child: Row(children: [
            if (all <= 20)
              for (var i = 0; i < all; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(child: bar(i < knew ? kRightFill : _missedFill)),
              ]
            else ...[
              if (knew > 0) Expanded(flex: knew, child: bar(kRightFill)),
              if (knew > 0 && missed > 0) const SizedBox(width: 4),
              if (missed > 0) Expanded(flex: missed, child: bar(_missedFill)),
            ],
          ]),
        ),
      ]),
    );
  }
}

/// «این ۳ کارت یادتان نبود»: each with the way to its place in the note.
class _MissedCards extends StatelessWidget {
  const _MissedCards({required this.cards, required this.onOpen});

  final List<ReviewItem> cards;
  final void Function(ReviewItem item) onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(22), boxShadow: notesSoftShadow),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        NText(cards.length == 1 ? 'این کارت یادتان نبود' : 'این ${faNum(cards.length)} کارت یادتان نبود', size: 15, weight: 1000, maxLines: 1),
        for (final (i, c) in cards.indexed) ...[
          if (i > 0) const Divider(color: AppColors.gray2, height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  NText(_cardLine(c), size: 13.5, weight: 800, maxLines: 2, height: 1.6),
                  NText(c.noteTitle, size: 11.5, weight: 600, color: AppColors.gray, maxLines: 1),
                ]),
              ),
              if (c.linked && !c.free) ...[
                const SizedBox(width: 10),
                Semantics(
                  container: true,
                  button: true,
                  label: 'دیدن در جزوه، ${_cardLine(c)}',
                  excludeSemantics: true,
                  child: GestureDetector(
                    onTap: () => onOpen(c),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      height: 40,
                      padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 8, 0),
                      decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(100)),
                      child: const Row(mainAxisSize: MainAxisSize.min, children: [
                        NText('دیدن در جزوه', size: 12.5, weight: 900, maxLines: 1),
                        SizedBox(width: 2),
                        // Mirrors by itself in a right-to-left page.
                        Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.black1),
                      ]),
                    ),
                  ),
                ),
              ],
            ]),
          ),
        ],
      ]),
    );
  }
}

/// «ویس خودت»: the student's recorded explanation on a card's back.
class _BackVoice extends StatelessWidget {
  const _BackVoice({required this.id, required this.url});

  final String id;
  final String url;

  @override
  Widget build(BuildContext context) {
    final player = ChatVoicePlayer.instance;
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        final current = player.isCurrent(id);
        final playing = current && player.playing;
        return Semantics(
          button: true,
          label: playing ? 'مکث' : 'پخش ویس خودتان',
          excludeSemantics: true,
          child: GestureDetector(
            key: const ValueKey('review-back-voice'),
            onTap: () => player.toggleUrl(id, url, markHeard: false).catchError((Object _) {
              if (context.mounted) showReToast(context, 'ویس پخش نشد. اینترنت خود را بررسی کنید.', ReToastType.error);
            }),
            child: Container(
              padding: const EdgeInsetsDirectional.fromSTEB(8, 8, 18, 8),
              decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(100)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(color: AppColors.inverse, shape: BoxShape.circle),
                  child: current && player.loading
                      ? const Padding(padding: EdgeInsets.all(10), child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.onDark))
                      : Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: AppColors.onDark, size: 22),
                ),
                const SizedBox(width: 10),
                NText(current && player.position > Duration.zero ? 'ویس خودتان، ${voiceTimeLabel(player.position)}' : 'به ویس خودتان گوش بدهید',
                    size: 13.5, weight: 800, maxLines: 1),
              ]),
            ),
          ),
        );
      },
    );
  }
}

/// Centres its child on [at], moved just enough to stay inside the picture.
class _InsidePicture extends SingleChildLayoutDelegate {
  const _InsidePicture(this.at);

  final Offset at;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => BoxConstraints(maxWidth: constraints.maxWidth * 0.6, maxHeight: constraints.maxHeight);

  @override
  Offset getPositionForChild(Size size, Size childSize) => Offset(
        (at.dx - childSize.width / 2).clamp(0.0, math.max(0.0, size.width - childSize.width)),
        (at.dy - childSize.height / 2).clamp(0.0, math.max(0.0, size.height - childSize.height)),
      );

  @override
  bool shouldRelayout(_InsidePicture old) => old.at != at;
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/notes/binders.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_cache.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/features/notes/reading_spots.dart';
import 'package:simo_learn/presentation/screens/app_tabs_shell.dart';
import 'package:simo_learn/presentation/screens/notes/backpack_tabs.dart';
import 'package:simo_learn/presentation/screens/notes/binder_screen.dart';
import 'package:simo_learn/presentation/screens/notes/binder_sheets.dart';
import 'package:simo_learn/presentation/screens/notes/box_art.dart';
import 'package:simo_learn/presentation/screens/notes/box_screen.dart';
import 'package:simo_learn/presentation/screens/notes/note_detail_screen.dart';
import 'package:simo_learn/presentation/screens/notes/free_card_sheet.dart';
import 'package:simo_learn/presentation/screens/notes/deck_cards_screen.dart';
import 'package:simo_learn/presentation/screens/notes/notes_search_screen.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_note_screen.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_sheets.dart';
import 'package:simo_learn/presentation/screens/notes/start_cards_screen.dart';
import 'package:simo_learn/presentation/screens/notes/pastel_cover.dart';
import 'package:simo_learn/presentation/screens/notes/review_screen.dart';
import 'package:simo_learn/presentation/screens/notes/store_screen.dart';
import 'package:simo_learn/presentation/screens/notes/store_soon_screen.dart';
import 'package:simo_learn/presentation/widgets/app_bottom_navigation_bar.dart';
import 'package:simo_learn/presentation/widgets/app_exit_guard.dart';
import 'package:simo_learn/presentation/widgets/re_button.dart';
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:solar_icons/solar_icons.dart';

/// «منابع»: the student's shelf (notes and exams) under the Leitner box, with
/// the store one tap away.
class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> with AppTabRevisit {
  @override
  int get tabIndex => 2;

  final _shelfKey = GlobalKey<_ShelfViewState>();

  @override
  void onTabRevisited() {
    unawaited(NotesStore.instance.refresh());
    _shelfKey.currentState?.load(quiet: true);
  }

  Future<void> _openStore([StoreKind kind = StoreKind.all]) async {
    if (!kStoreOpen) {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StoreSoonScreen()));
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StoreScreen(kind: kind)));
    _shelfKey.currentState?.load(quiet: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: AppExitGuard(
        child: AppBottomNavigationBar(
          currentIndex: 2,
          onTap: (index) => navigateToIndex(context, index, 2),
        ),
      ),
      backgroundColor: AppColors.gray1,
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          children: [
            Container(
              decoration: const BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
              ),
              child: const SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    Directionality(textDirection: TextDirection.ltr, child: AppTabHeader('کوله‌پشتی')),
                    SizedBox(height: 14),
                  ],
                ),
              ),
            ),
            Expanded(child: _ShelfView(key: _shelfKey, onStore: _openStore)),
          ],
        ),
      ),
    );
  }
}

NotesRepository? _repo() => NotesStore.instance.repository;

Future<void> openNote(BuildContext context, StoreNote note) async {
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NoteDetailScreen(noteId: note.id, preview: note)));
}

class _HelpButton extends StatelessWidget {
  const _HelpButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'کوله‌پشتی چیست؟',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        // A bigger tap area than the circle shows.
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.white, shape: BoxShape.circle, border: Border.all(color: AppColors.gray2, width: 1.5)),
            child: const NText('؟', size: 13.5, weight: 1000, color: AppColors.gray, align: TextAlign.center, maxLines: 1),
          ),
        ),
      ),
    );
  }
}

/// The «؟» guide: what this section holds, in four lines.
Future<void> showResourcesHelp(BuildContext context) {
  Widget row(Widget icon, Color bg, String title, String body) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
              width: 44, height: 44, alignment: Alignment.center, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)), child: icon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              NText(title, size: 14.5, weight: 900),
              NText(body, size: 12.5, weight: 500, color: AppColors.gray, height: 1.8),
            ]),
          ),
        ]),
      );
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
    builder: (context) => Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(9)))),
            const SizedBox(height: 16),
            const NText('کوله‌پشتی چیست؟', size: 20, weight: 1000, align: TextAlign.center),
            const NText('هر چه برای خواندن و مرور لازم دارید، یک‌جا.', size: 13, weight: 500, color: AppColors.gray, align: TextAlign.center),
            const SizedBox(height: 20),
            row(const Icon(SolarIconsOutline.pen2, color: Color(0xFF7A55D6), size: 22), const ThemeColor(0xFFE6DCFF, 0xFF292654), 'جزوهٔ خودتان را بنویسید',
                'بلاک به بلاک؛ تعریف، فرمول، نکته، عکس. هر بلاک را می‌توانید کارت کنید.'),
            row(const Icon(SolarIconsOutline.notebookBookmark, color: ThemeColor(0xFFD0662A, 0xFFE7AA88), size: 22), const ThemeColor(0xFFFFE0CC, 0xFF3F3239), 'جزوهٔ آماده بردارید',
                'از بخش «جزوه و آزمون»؛ با درسنامه، تست و کارت. آزمون‌هایش هم همراهش می‌آید.'),
            row(const Icon(SolarIconsOutline.stopwatch, color: ThemeColor(0xFF3F6FD8, 0xFF88A6E7), size: 22), const ThemeColor(0xFFD6E6FF, 0xFF213155), 'آزمون بدهید',
                'زمان‌دار، با جواب و پاسخ تشریحی بعدش.'),
            row(const BoxIcon(size: 22, color: Color(0xFF1C9A62)), const ThemeColor(0xFFD2F3E3, 0xFF224549), 'با جعبهٔ لایتنر به خاطر بسپارید',
                'هر روز فقط کارت‌های همان روز می‌آیند. یادتان نبود؟ آخر مرور یک بار دیگر، بعد فردا.'),
            const SizedBox(height: 8),
            ReButton(text: 'فهمیدم', onPressed: () => Navigator.of(context).pop()),
          ]),
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// The shelf

class _ShelfView extends StatefulWidget {
  const _ShelfView({super.key, required this.onStore});

  final void Function([StoreKind kind]) onStore;

  @override
  State<_ShelfView> createState() => _ShelfViewState();
}

class _ShelfViewState extends State<_ShelfView> {
  List<StoreNote>? _items;

  /// Bought card decks (flashcards only); none from an older server.
  List<StoreNote> _decks = NotesRepository.cachedMyDecks() ?? const [];

  /// Bought packages, to show their decks together.
  List<StoreNote> _packages = NotesRepository.cachedMyPackages() ?? const [];
  List<OwnNote> _own = const [];
  bool _failed = false;

  /// The binders as last built, for an open binder page to follow.
  final _binders = ValueNotifier<List<Binder>>(const []);

  /// Opens on the flashcards when cards are waiting for today.
  late BackpackTab _tab = NotesStore.instance.box.dueToday > 0 ? BackpackTab.cards : BackpackTab.notes;

  @override
  void initState() {
    super.initState();
    NotesStore.instance.addListener(_storeChanged);
    load();
    unawaited(ReadingSpots.instance.load());
    _loadCoach();
    unawaited(NotesStore.instance.refresh());
  }

  /// The binder map card on the shelf, until closed once.
  static const _coachKey = 'notes.binder_coach_closed';
  bool _coachClosed = true;

  Future<void> _loadCoach() async {
    try {
      final closed = (await SharedPreferences.getInstance()).getBool(_coachKey) ?? false;
      if (mounted && !closed) setState(() => _coachClosed = false);
    } catch (_) {}
  }

  Future<void> _closeCoach() async {
    setState(() => _coachClosed = true);
    try {
      await (await SharedPreferences.getInstance()).setBool(_coachKey, true);
    } catch (_) {}
  }

  /// Own notes not waiting to be deleted.
  List<OwnNote> get _liveOwn => [
        for (final n in _own)
          if (!_deleting.containsKey(n.id)) n
      ];

  List<StoreNote> get _bought => [
        for (final n in _items ?? const <StoreNote>[])
          if (!n.isExam) n
      ];

  late final _binderActions = BinderActions(
    // A topic only named so far opens ready to write.
    openOwn: (n) => _openOwn(n, editing: isPending(n) && !NotesStore.instance.offline),
    openBought: _openItem,
    write: ({String? subject, String? chapter}) => _write(subject: subject, chapter: chapter),
    ownActions: (n, from) => _noteActions(n, from: from),
    addTopics: (subject, chapter, from) => _addTopics(subject, chapter, from),
    reload: () => load(quiet: true, force: true),
    deleteNotes: _deleteMany,
    review: (ids, title) async {
      if (!_offlineStop()) await openReview(context, noteIds: ids, title: title);
    },
  );

  /// Deletes [notes] at once with one undo card on [from] (a chapter).
  void _deleteMany(List<OwnNote> notes, BuildContext from, String title) {
    if (_offlineStop() || notes.isEmpty) return;
    for (final n in notes) {
      _delete(n, barred: true);
    }
    final cards = notes.fold(0, (s, n) => s + n.cardCount);
    showUndoBar(
      from,
      title: title,
      sub: cards > 0 ? '${faNum(notes.length)} جزوه با ${faNum(cards)} کارت' : '${faNum(notes.length)} جزوه',
      action: 'برگرداندن',
      onAction: () {
        for (final n in notes) {
          _undoDelete(n);
        }
      },
    );
  }

  Future<void> _openBinder(Binder b) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => BinderScreen(binderKey: b.key, binders: _binders, actions: _binderActions),
    ));
  }

  /// The «درس» and «فصل» chips, from the student's own binders.
  PlaceSuggestions get _suggest {
    final own = _liveOwn, bought = _bought;
    return PlaceSuggestions(subjects: subjectSuggestions(own, bought), chaptersOf: (s) => chapterSuggestions(s, own));
  }

  StoreKind get _storeKind => switch (_tab) {
        BackpackTab.notes => StoreKind.all,
        BackpackTab.exams => StoreKind.exams,
        BackpackTab.cards => StoreKind.decks,
      };

  void _setTab(BackpackTab t) => setState(() => _tab = t);

  Future<void> _pickCards(StoreNote note) async {
    if (_offlineStop()) return;
    if (note.progress?.cardsInBox == 0) {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StartCardsScreen(parts: [note])));
    } else {
      await pickNoteCards(context, [note], title: note.title);
    }
    NotesStore.instance.changed();
    await load(quiet: true, force: true);
  }

  /// Bought cards of which none is in the box yet: a package's decks, else
  /// everything waiting.
  List<StoreNote> get _waiting {
    final notes = [for (final n in [..._bought, ..._decks]) if (n.cardsLeft > 0) n];
    final groups = DeckGroup.of(_packages, notes);
    return groups.isEmpty ? notes : groups.first.decks;
  }

  /// The empty box's «شروع»: which chapter, how many a day, first review.
  Future<void> _startWaiting() async {
    if (_offlineStop()) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StartCardsScreen(parts: _waiting)));
    NotesStore.instance.changed();
    await load(quiet: true, force: true);
  }

  Future<void> _openItem(StoreNote n) async {
    if (!n.isExam) ReadingSpots.instance.opened(n.id);
    await openNote(context, n);
    await load(quiet: true);
  }

  bool _wasOffline = NotesStore.instance.offline;

  void _storeChanged() {
    final offline = NotesStore.instance.offline;
    if (offline == _wasOffline || !mounted) return;
    setState(() => _wasOffline = offline);
    // Back online: catch up with what changed meanwhile.
    if (!offline) load(quiet: true);
  }

  /// Offline, only reading works; says so and returns true.
  bool _offlineStop() {
    if (!NotesStore.instance.offline) return false;
    showReToast(context, 'آفلاین هستید؛ فعلاً فقط می‌توانید جزوه‌هایتان را بخوانید.', ReToastType.info);
    return true;
  }

  /// How long a fetched shelf is trusted without asking again. Anything done
  /// here (buying, writing, deleting) marks it for refetching sooner.
  static const _shelfFresh = Duration(minutes: 10);

  /// The shelf: the kept copy shows at once; the server is asked only for the
  /// parts that are old or changed ([force]: pull to refresh).
  Future<void> load({bool quiet = false, bool force = false}) async {
    final repo = _repo();
    if (repo == null) return;
    if (!quiet) setState(() => _failed = false);
    await NotesCache.instance.open();
    final own = NotesStore.instance.own;
    final keptBought = NotesRepository.cachedMyNotes(), keptExams = NotesRepository.cachedMyNotes(exams: true);
    final keptOwn = OwnNotesRepository.cachedList();
    if (mounted && _items == null && keptBought != null && keptExams != null) {
      setState(() {
        _items = [...keptBought, ...keptExams];
        _own = keptOwn ?? const [];
      });
    }
    final needBought = force || keptBought == null || keptExams == null || !NotesRepository.myNotesFresh(_shelfFresh);
    final needOwn = own != null && (force || keptOwn == null || !OwnNotesRepository.listFresh(_shelfFresh));
    if (!needBought && !needOwn) return;
    try {
      final bought = needBought ? await Future.wait([repo.myNotes(), repo.myNotes(exams: true)]) : [keptBought, keptExams];
      var decks = _decks, packages = _packages;
      if (needBought) {
        // Decks and their packages are optional, unless offline.
        await Future.wait([
          () async {
            try {
              decks = await repo.myDecks();
            } catch (error) {
              if (isOfflineError(error)) rethrow;
            }
          }(),
          () async {
            try {
              packages = await repo.myPackages();
            } catch (error) {
              if (isOfflineError(error)) rethrow;
            }
          }(),
        ]);
      }
      var mine = keptOwn ?? <OwnNote>[];
      if (needOwn) {
        try {
          mine = await own.list();
        } catch (error) {
          // Own notes are optional (an older server has none), unless offline.
          if (isOfflineError(error)) rethrow;
        }
      }
      NotesStore.instance.reportResult(null);
      if (mounted) {
        setState(() {
          _items = [...bought[0], ...bought[1]];
          _decks = decks;
          _packages = packages;
          _own = mine;
        });
      }
    } catch (error) {
      NotesStore.instance.reportResult(error);
      if (mounted && _items == null) setState(() => _failed = true);
    }
  }

  /// «جزوه جدید»: binder, chapter and topic, one at a time ([subject] and
  /// [chapter] skip what they answer). A topic already named opens instead.
  Future<void> _write({String? subject, String? chapter}) async {
    if (_offlineStop()) return;
    final pick = await showWriteSheet(context, starter: starterBlocks, binders: buildBinders(_liveOwn, _bought), subject: subject, chapter: chapter);
    if (pick == null || !mounted) return;
    await _openOwn(pick.note, editing: pick.fresh || isPending(pick.note), fresh: pick.fresh);
  }

  /// Names topics to write later, in [chapter] of [subject] or in a new
  /// chapter; they show faded in the binder.
  Future<void> _addTopics(String subject, String? chapter, BuildContext from) async {
    if (_offlineStop()) return;
    final made = await showTopicsSheet(from, subject: subject, chapter: chapter);
    if (made != null && made > 0 && mounted) await load(quiet: true, force: true);
  }

  /// [fresh] is a note just made, which already holds its blocks; shelf
  /// entries don't, so the screen loads them.
  Future<void> _openOwn(OwnNote note, {bool editing = false, bool fresh = false}) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => OwnNoteScreen(noteId: note.id, startEditing: editing, initial: fresh ? note : null, listed: fresh ? null : note),
    ));
    await load(quiet: true);
  }

  /// Notes deleted but still undoable: their place on the shelf shows
  /// «برگردون» until the timer runs out and the server deletes them.
  final Map<String, Timer> _deleting = {};

  /// Deleted with an undo bar instead (a whole binder, or from a binder's
  /// page): the shelf shows no «برگردون» tile for them.
  final Set<String> _barred = {};
  static const _undoTime = Duration(seconds: 5);

  @override
  void dispose() {
    // Leaving the shelf ends the wait: what was deleted stays deleted.
    final repo = NotesStore.instance.own;
    for (final e in _deleting.entries) {
      e.value.cancel();
      if (repo != null) unawaited(repo.delete(e.key).then((_) => NotesStore.instance.changed()).catchError((Object _) {}));
    }
    _deleting.clear();
    final cards = NotesStore.instance.repository;
    for (final (timer, deck) in _hiddenDecks.values) {
      timer.cancel();
      if (cards != null) unawaited(cards.removeDeck(deck).then((_) => NotesStore.instance.changed()).catchError((Object _) {}));
    }
    _hiddenDecks.clear();
    NotesStore.instance.removeListener(_storeChanged);
    _binders.dispose();
    super.dispose();
  }

  /// A long press on an own note; [from] is the binder page it came from
  /// (the sheets and the undo card open there).
  Future<void> _noteActions(OwnNote note, {BuildContext? from}) async {
    if (_offlineStop()) return;
    final ctx = from ?? context;
    HapticFeedback.mediumImpact();
    final action = await showOwnNoteActionsSheet(ctx, note);
    if (action == null || !mounted || !ctx.mounted) return;
    switch (action) {
      case OwnNoteAction.edit:
        await _openOwn(note, editing: true);
      case OwnNoteAction.details:
        final saved = await showEditOwnNoteSheet(ctx, note);
        if (saved != null && mounted) await load(quiet: true, force: true);
      case OwnNoteAction.move:
        final moved = await showPlaceSheet(ctx, note, suggest: _suggest);
        if (moved == true && mounted) await load(quiet: true, force: true);
      case OwnNoteAction.delete:
        _delete(note, barred: from != null);
        // In a binder there is no empty place to show «برگردون»: a card does.
        if (from != null) {
          showUndoBar(
            from,
            title: 'جزوه پاک شد',
            sub: note.cardCount > 0 ? '«${note.title}» با ${faNum(note.cardCount)} کارتش' : '«${note.title}»',
            action: 'برگرداندن',
            onAction: () => _undoDelete(note),
          );
        }
    }
  }

  /// Decks deleted with «برگردون» still open, by [deckKey]; they leave the
  /// box when their timer ends.
  final Map<String, (Timer, ReviewBoxNote)> _hiddenDecks = {};

  /// A long press on a deck: rename a deck of the student's own cards, or
  /// take a deck out of the box (free cards are deleted, a note stays).
  Future<void> _deckActions(ReviewBoxNote deck) async {
    if (_offlineStop()) return;
    HapticFeedback.mediumImpact();
    final action = await showDeckActionsSheet(context, title: deck.displayTitle, total: deck.total, free: deck.free);
    if (action == null || !mounted) return;
    final repo = NotesStore.instance.repository;
    switch (action) {
      case DeckAction.cards:
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DeckCardsScreen(deck: deck)));
      case DeckAction.rename:
        final others = [
          for (final d in NotesStore.instance.box.notes)
            if (d.free && d.subject.trim().isNotEmpty && deckKey(d) != deckKey(deck)) d.subject.trim()
        ];
        final name = await showRenameDeckSheet(context, name: deck.subject.trim(), others: others);
        if (name == null || repo == null || !mounted) return;
        try {
          await repo.renameFreeDeck(deck.subject, name);
        } catch (_) {
          if (mounted) showReToast(context, 'تغییر اسم ناموفق بود. دوباره امتحان کنید.', ReToastType.error);
        }
        NotesStore.instance.changed();
      case DeckAction.delete:
        final key = deckKey(deck);
        setState(() => _hiddenDecks[key] = (Timer(_undoTime, () => _commitDeck(deck)), deck));
        showUndoBar(
          context,
          title: deck.free ? 'دستهٔ ${deck.displayTitle} پاک شد' : '«${deck.displayTitle}» از جعبه برداشته شد',
          sub: '${faNum(deck.total)} کارت',
          action: 'برگرداندن',
          onAction: () {
            HapticFeedback.selectionClick();
            setState(() => _hiddenDecks.remove(key)?.$1.cancel());
          },
        );
    }
  }

  Future<void> _commitDeck(ReviewBoxNote deck) async {
    final key = deckKey(deck);
    try {
      final repo = NotesStore.instance.repository;
      if (repo == null) throw StateError('signed out');
      await repo.removeDeck(deck);
      await NotesStore.instance.refresh(force: true);
    } catch (_) {
      if (mounted) showReToast(context, 'پاک کردن دسته ناموفق بود. دوباره امتحان کنید.', ReToastType.error);
    }
    if (mounted) setState(() => _hiddenDecks.remove(key));
  }

  void _delete(OwnNote note, {bool barred = false}) {
    setState(() {
      _deleting[note.id] = Timer(_undoTime, () => _commitDelete(note));
      if (barred) _barred.add(note.id);
    });
  }

  /// A long press on a binder: rename it or delete the notes written in it.
  /// Bought notes can't be renamed or deleted, so they stay.
  Future<void> _binderLongPress(Binder b) async {
    if (b.loose || _offlineStop()) return;
    HapticFeedback.mediumImpact();
    final own = b.own;
    final action = await showBinderActionsSheet(context, label: b.label, own: own.length, bought: b.bought.length);
    if (action == null || !mounted) return;
    switch (action) {
      case BinderAction.rename:
        final name = await showRenameBinderSheet(context, label: b.label, suggest: _suggest);
        if (name == null || !mounted) return;
        final repo = NotesStore.instance.own;
        try {
          if (repo == null) throw const OwnNoteException('');
          for (final n in own) {
            await repo.setPlace(n.id, subject: name, chapter: n.chapter);
          }
        } catch (e) {
          if (mounted) {
            showReToast(context, e is OwnNoteException && e.message.isNotEmpty ? 'برای این کار، برنامه را به‌روز کنید.' : 'تغییر اسم ناموفق بود. دوباره امتحان کنید.',
                ReToastType.error);
          }
        }
        if (mounted) await load(quiet: true, force: true);
      case BinderAction.delete:
        for (final n in own) {
          _delete(n, barred: true);
        }
        final cards = own.fold(0, (s, n) => s + n.cardCount);
        showUndoBar(
          context,
          title: b.bought.isEmpty ? 'دفتر ${b.label} پاک شد' : '${faNum(own.length)} جزوهٔ شما از ${b.label} پاک شد',
          sub: cards > 0 ? '${faNum(own.length)} جزوه با ${faNum(cards)} کارت' : '${faNum(own.length)} جزوه',
          action: 'برگرداندن',
          onAction: () {
            for (final n in own) {
              _undoDelete(n);
            }
          },
        );
    }
  }

  void _undoDelete(OwnNote note) {
    HapticFeedback.selectionClick();
    setState(() {
      _deleting.remove(note.id)?.cancel();
      _barred.remove(note.id);
    });
  }

  Future<void> _commitDelete(OwnNote note) async {
    final repo = NotesStore.instance.own;
    try {
      if (repo == null) throw const OwnNoteException('');
      await repo.delete(note.id);
      NotesStore.instance.changed();
      if (mounted) {
        setState(() {
          _deleting.remove(note.id);
          _barred.remove(note.id);
          _own = [
            for (final n in _own)
              if (n.id != note.id) n
          ];
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _deleting.remove(note.id);
        _barred.remove(note.id);
      });
      showReToast(context, 'پاک کردن جزوه ناموفق بود. دوباره امتحان کنید.', ReToastType.error);
    }
  }

  /// The shelf's binders, or null while no note has a subject (the shelf
  /// then shows the notes themselves).
  List<Binder>? _bindersFor(List<StoreNote> items) {
    final binders = buildBinders(_liveOwn, items);
    // An open binder page follows; set after this frame, not during it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _binders.value = binders;
    });
    return binders.any((b) => !b.loose) ? binders : null;
  }

  @override
  Widget build(BuildContext context) {
    final all = _items;
    final items = all?.where((n) => !n.isExam).toList();
    final exams = all?.where((n) => n.isExam).toList() ?? const <StoreNote>[];
    final own = _own;
    // «؟» sits beside each tab's heading, like the box page's.
    final help = _HelpButton(onTap: () => showResourcesHelp(context));
    final count = (items?.length ?? 0) + own.where((n) => !_deleting.containsKey(n.id)).length;
    return RefreshIndicator(
      color: AppColors.black1,
      onRefresh: () async {
        await Future.wait([load(quiet: true, force: true), NotesStore.instance.refresh(force: true)]);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 120),
        children: [
          const NotesSearchBar(),
          const SizedBox(height: 14),
          ListenableBuilder(
            listenable: NotesStore.instance,
            builder: (context, _) => BackpackTabBar(tab: _tab, onChanged: _setTab, due: NotesStore.instance.box.dueToday),
          ),
          const SizedBox(height: 14),
          // Today's review on every tab, then the store, opening on the tab's kind.
          TodayStrip(onReview: () => _review(context), onBox: () => _openBox(context), onStart: _waiting.isEmpty ? null : _startWaiting),
          const SizedBox(height: 16),
          StoreBanner(
            kind: switch (_tab) {
              BackpackTab.notes => StoreBannerKind.notes,
              BackpackTab.exams => StoreBannerKind.exams,
              BackpackTab.cards => StoreBannerKind.cards,
            },
            onTap: () => _offlineStop() ? null : widget.onStore(_storeKind),
          ),
          const SizedBox(height: 20),
          if (_tab == BackpackTab.exams)
            if (_failed)
              NMessage(title: 'آزمون‌هایتان باز نشد', body: 'اینترنت خود را بررسی کنید.', action: 'دوباره امتحان کنید', onAction: load)
            else if (all == null)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: ReDotsLoader(color: AppColors.black1)))
            else
              ExamsTab(exams: exams, onOpen: _openItem, help: help)
          else if (_tab == BackpackTab.cards)
            CardsTab(
              onBox: () => _openBox(context),
              notes: [...?items, ..._decks],
              packages: _packages,
              onReview: (deck) => _offlineStop() ? null : openReview(context, noteId: deck.noteId, subject: deck.reviewSubject),
              onNewCard: () => _offlineStop() ? null : showFreeCardSheet(context),
              onPick: _pickCards,
              help: help,
              onDeckActions: _deckActions,
              hidden: _hiddenDecks.keys.toSet(),
            )
          else ...[
            Row(children: [
              const NText('قفسه‌ی من', size: 18, weight: 900, maxLines: 1),
              const SizedBox(width: 4),
              help,
              const Spacer(),
              if (_wasOffline)
                const NPill('آفلاین؛ فقط خوندن', icon: Icons.cloud_off_rounded, background: ThemeColor(0xFFF1F1F5, 0xFF141930), color: ThemeColor(0xFF4A4A52, 0xFFB4BAD4))
              else if (count > 0)
                NText('${faNum(count)} تا', size: 12.5, weight: 700, color: AppColors.gray),
            ]),
            const SizedBox(height: 14),
            if (_failed)
              NMessage(title: 'قفسهٔ شما باز نشد', body: 'اینترنت خود را بررسی کنید.', action: 'دوباره امتحان کنید', onAction: load)
            else if (items == null)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: ReDotsLoader(color: AppColors.black1)))
            else if (items.isEmpty && own.isEmpty)
              _EmptyShelf(onWrite: _write)
            else ...[
              if (!_coachClosed) ...[BinderCoach(onClose: _closeCoach), const SizedBox(height: 16)],
              if (_bindersFor(items) case final binders?)
                _ShelfGrid(
                  children: [
                    _NewBookTile(onTap: _write),
                    for (final b in binders)
                      BinderBook(
                          key: ValueKey('binder-${b.key}'), binder: b, onTap: () => _openBinder(b), onLongPress: b.loose ? null : () => _binderLongPress(b)),
                  ],
                )
              else
                _ShelfGrid(
                  children: [
                    _NewBookTile(onTap: _write),
                    for (final n in own)
                      if (!_barred.contains(n.id))
                        if (_deleting.containsKey(n.id))
                          _DeletedBook(key: ValueKey('deleted-${n.id}'), note: n, time: _undoTime, onUndo: () => _undoDelete(n))
                        else
                          _OwnBook(key: ValueKey(n.id), note: n, onTap: () => _openOwn(n, editing: isPending(n) && !NotesStore.instance.offline), onLongPress: () => _noteActions(n)),
                    for (final n in items) _ShelfBook(note: n, onTap: () => _openItem(n)),
                  ],
                ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Three books a row, like a shelf.
class _ShelfGrid extends StatelessWidget {
  const _ShelfGrid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      const gap = 14.0;
      final w = (c.maxWidth - gap * 2) / 3;
      return Wrap(
        spacing: gap,
        runSpacing: 20,
        children: [for (final child in children) SizedBox(width: w, child: child)],
      );
    });
  }
}

class _ShelfBook extends StatelessWidget {
  const _ShelfBook({required this.note, required this.onTap});

  final StoreNote note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = note.progress;
    final String sub;
    if (note.isExam) {
      sub = note.comesWithNote ? 'آزمون، همراه جزوه' : 'آزمون';
    } else if (p == null || !p.pretestDone) {
      sub = 'شروع نشده';
    } else if (p.sectionCount > 0 && p.sectionsRead >= p.sectionCount) {
      sub = 'تمام شد';
    } else {
      sub = '${faNum(p.percent)}٪ خوندی';
    }
    return Semantics(
      button: true,
      label: note.title,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: LayoutBuilder(builder: (context, c) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Stack(clipBehavior: Clip.none, children: [
              BookCover(cover: note.coverUrl, title: note.title, subject: note.subject, width: c.maxWidth),
              if (note.isExam)
                PositionedDirectional(
                  top: 6,
                  start: 6,
                  child: Container(
                    height: 22,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.inverse, borderRadius: BorderRadius.circular(100)),
                    child: const NText('آزمون', size: 10.5, weight: 900, color: Colors.white, maxLines: 1),
                  ),
                ),
            ]),
            const SizedBox(height: 8),
            NText(note.title, size: 12.5, weight: 800, align: TextAlign.center, maxLines: 2, height: 1.5),
            NText(sub, size: 11, weight: 600, color: AppColors.gray, align: TextAlign.center, maxLines: 1),
          ]);
        }),
      ),
    );
  }
}

/// The first place on the shelf: start a note of your own.
class _NewBookTile extends StatelessWidget {
  const _NewBookTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'جزوه جدید',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: LayoutBuilder(builder: (context, c) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              height: c.maxWidth * 4 / 3,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.gray2, width: 1.5),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), shape: BoxShape.circle),
                  child: const Icon(Icons.add_rounded, color: AppColors.primary, size: 26),
                ),
              ]),
            ),
            const SizedBox(height: 8),
            const NText('جزوه جدید', size: 12.5, weight: 800, align: TextAlign.center, maxLines: 1),
            const NText('خودتان بنویسید', size: 11, weight: 600, color: AppColors.gray, align: TextAlign.center, maxLines: 1),
          ]);
        }),
      ),
    );
  }
}

class _OwnBook extends StatelessWidget {
  const _OwnBook({super.key, required this.note, required this.onTap, required this.onLongPress});

  final OwnNote note;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: note.title,
      onLongPressHint: 'ویرایش یا پاک کردن',
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        behavior: HitTestBehavior.opaque,
        child: LayoutBuilder(builder: (context, c) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            BookCover(cover: note.coverForView, title: note.title, subject: note.subject, width: c.maxWidth),
            const SizedBox(height: 8),
            NText(note.title, size: 12.5, weight: 800, align: TextAlign.center, maxLines: 2, height: 1.5),
            NText(note.cardCount > 0 ? 'نوشتهٔ خودتان، ${faNum(note.cardCount)} کارت' : 'نوشتهٔ خودتان',
                size: 11, weight: 600, color: AppColors.gray, align: TextAlign.center, maxLines: 1),
          ]);
        }),
      ),
    );
  }
}

/// A note just deleted: its place stays on the shelf, dashed and empty, with
/// «برگردون» and a ring that runs out with the time left.
class _DeletedBook extends StatelessWidget {
  const _DeletedBook({super.key, required this.note, required this.time, required this.onUndo});

  final OwnNote note;
  final Duration time;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final cards = note.cardCount;
    return Semantics(
      button: true,
      label: 'برگرداندن ${note.title}',
      child: GestureDetector(
        onTap: onUndo,
        behavior: HitTestBehavior.opaque,
        child: LayoutBuilder(builder: (context, c) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            CustomPaint(
              painter: const _DashedSlotPainter(),
              child: SizedBox(
                width: c.maxWidth,
                height: c.maxWidth * 4 / 3,
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  SizedBox.square(
                    dimension: 58,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 1, end: 0),
                      duration: time,
                      builder: (context, left, _) => CustomPaint(
                        painter: _RingPainter(left),
                        child: Center(
                          child: Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: AppColors.inverse,
                              shape: BoxShape.circle,
                              boxShadow: [BoxShadow(color: AppColors.scrim.withValues(alpha: 0.18), blurRadius: 14, offset: const Offset(0, 6))],
                            ),
                            child: const Icon(Icons.undo_rounded, color: Colors.white, size: 22, textDirection: TextDirection.ltr),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const NText('برگرداندن', size: 12.5, weight: 900, maxLines: 1),
                ]),
              ),
            ),
            const SizedBox(height: 8),
            ReText(
              note.title,
              maxLines: 1,
              fontSize: 12.5,
              fontWeight: 800,
              lineHeight: 1.5,
              textAlign: TextAlign.center,
              color: AppColors.gray,
              decoration: TextDecoration.lineThrough,
            ),
            NText(cards > 0 ? 'پاک شد با ${faNum(cards)} کارتش' : 'پاک شد', size: 11, weight: 600, color: AppColors.gray, align: TextAlign.center, maxLines: 1),
          ]);
        }),
      ),
    );
  }
}

class _DashedSlotPainter extends CustomPainter {
  const _DashedSlotPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16));
    canvas.drawRRect(rrect, Paint()..color = const ThemeColor(0xFFF1F1F5, 0xFF141930));
    final border = Paint()
      ..color = const Color(0xFFCFCFDA)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final metric in (Path()..addRRect(rrect.deflate(0.75))).computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, d + 5), border);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The time left, as a ring around the undo button.
class _RingPainter extends CustomPainter {
  _RingPainter(this.left);

  final double left;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(1.5);
    final paint = Paint()
      ..color = AppColors.black1
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, -1.5708, 6.2832 * left, false, paint);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.left != left;
}

/// An empty shelf in the app's empty-state style: a grey strip with a tinted
/// button, over ghost books.
class _EmptyShelf extends StatelessWidget {
  const _EmptyShelf({required this.onWrite});

  final VoidCallback onWrite;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 6, 6),
        decoration: BoxDecoration(color: AppColors.gray2.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(100)),
        child: Row(children: [
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              NText('قفسهٔ شما هنوز خالی است', size: 13, weight: 800, maxLines: 1),
              NText('اولی را خودتان بنویسید یا از فروشگاه بردارید.', size: 10.5, weight: 600, color: AppColors.gray, maxLines: 1),
            ]),
          ),
          GestureDetector(
            onTap: onWrite,
            child: Container(
              height: 36,
              padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 14, 0),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(100)),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.add_rounded, size: 16, color: AppColors.primary),
                SizedBox(width: 4),
                NText('نوشتن', size: 12.5, weight: 900, color: AppColors.primary, maxLines: 1),
              ]),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      _ShelfGrid(children: [
        _NewBookTile(onTap: onWrite),
        for (var i = 0; i < 5; i++)
          LayoutBuilder(builder: (context, c) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                height: c.maxWidth * 4 / 3,
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.gray2.withValues(alpha: 0.6)),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                  height: 8,
                  margin: EdgeInsets.symmetric(horizontal: c.maxWidth * 0.15),
                  decoration: BoxDecoration(color: AppColors.gray2.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(9))),
            ]);
          }),
      ]),
    ]);
  }
}

// ---------------------------------------------------------------------------
// The Leitner box card (also on the home screen)

class ReviewBoxCard extends StatelessWidget {
  const ReviewBoxCard({super.key, this.compact = false});

  /// The home screen's one-line version.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NotesStore.instance,
      builder: (context, _) {
        final store = NotesStore.instance;
        final box = store.box;
        if (compact) {
          if (!store.loaded || box.total == 0) return const SizedBox.shrink();
          return _CompactReviewCard(box: box);
        }
        return _BoxCard(box: box);
      },
    );
  }
}

class _BoxCard extends StatelessWidget {
  const _BoxCard({required this.box});

  final ReviewBox box;

  static const _ink = AppColors.black1;
  static const _soft = Color(0xB823232B);

  @override
  Widget build(BuildContext context) {
    final due = box.dueToday;
    final done = box.reviewedToday;
    final started = done > 0;
    final BoxArtState state;
    final List<Widget> text;
    final String label;

    Widget kicker() => const NText('مرور امروز', size: 12, weight: 800, color: _soft, maxLines: 1);
    Widget big(int n) => NText(faNum(n), size: 50, weight: 1000, height: 1.15, maxLines: 1);
    Widget title(String t) => NText(t, size: 22, weight: 1000, height: 1.4, maxLines: 1);
    Widget sub(String t) => NText(t, size: 12.5, weight: 650, color: _soft, height: 1.7, maxLines: 2);

    if (box.total == 0) {
      state = BoxArtState.empty;
      label = 'جعبهٔ لایتنر شما خالی است';
      text = [title('جعبهٔ شما خالی است'), sub('یک بلاک از جزوه‌تان را کارت کنید تا این‌جا بیاید')];
    } else if (due > 0 && started) {
      state = BoxArtState.mid;
      label = 'ادامه مرور، ${faNum(due)} کارت مونده';
      text = [
        kicker(),
        big(due),
        sub('تا مونده؛ ${faNum(done)} تا را مرور کردید'),
        const SizedBox(height: 8),
        _Bar(value: done / (done + due)),
      ];
    } else if (due > 0) {
      state = due >= 30 ? BoxArtState.many : BoxArtState.due;
      label = 'شروع مرور، ${faNum(due)} کارت';
      text = [
        kicker(),
        big(due),
        sub(due >= 30
            ? 'هر چقدر رسیدید؛ بقیه به روزهای بعد می‌رود'
            : box.spread > 0
                ? 'کارت؛ ${faNum(box.spread)} تاش از قبل مونده بود'
                : 'کارت، حدود ${faNum(box.minutesToday)} دقیقه'),
      ];
    } else if (started) {
      state = BoxArtState.done;
      label = 'مرور امروز تمام شد';
      text = [
        title('امروز تمام شد'),
        sub('${faNum(done)} کارت مرور کردید؛ ${box.tomorrow > 0 ? 'فردا ${faNum(box.tomorrow)} تا' : 'فردا خبری نیست'}'),
      ];
    } else {
      state = BoxArtState.rest;
      label = 'امروز کارتی برای مرور نیست';
      text = [
        title('امروز استراحت'),
        sub(box.tomorrow > 0 ? 'چیزی نوبتش نیست؛ فردا ${faNum(box.tomorrow)} تا' : 'چیزی نوبتش نیست'),
      ];
    }
    if (due > 0) {
      text.addAll([const SizedBox(height: 10), _StartButton(text: started ? 'ادامه مرور' : 'شروع مرور')]);
    }
    final streak = box.streakDays > 1 && state != BoxArtState.empty;

    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => due > 0 ? _review(context) : _openBox(context),
        behavior: HitTestBehavior.opaque,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: const ThemeColor(0xFFFFFDF8, 0xFF1C2239),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: const ThemeColor(0xFFECEBE4, 0xFF2A3152)),
            boxShadow: const [BoxShadow(color: Color(0x12191932), blurRadius: 26, offset: Offset(0, 10))],
          ),
          child: CustomPaint(
            painter: const NotebookPaper(),
            child: Stack(children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 178),
                child: IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 0, 16),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: text,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: BoxArt(key: ValueKey(state), state: state),
                    ),
                  ]),
                ),
              ),
              // Beside the box's door (or in its place), the days in a row.
              if (streak) PositionedDirectional(top: 17, end: due > 0 ? 52 : 14, child: _Streak(days: box.streakDays)),
              // The whole card starts the review, so the box itself gets a small door.
              if (due > 0)
                PositionedDirectional(
                  top: 10,
                  end: 10,
                  child: Semantics(
                    button: true,
                    label: 'جعبهٔ لایتنر',
                    child: GestureDetector(
                      onTap: () => _openBox(context),
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Container(
                          width: 30,
                          height: 30,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.whiteSec,
                            shape: BoxShape.circle,
                            border: Border.all(color: const ThemeColor(0xFFECEBE4, 0xFF2A3152)),
                          ),
                          child: const BoxIcon(size: 16, color: _ink),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        width: 120,
        height: 6,
        alignment: AlignmentDirectional.centerStart,
        decoration: BoxDecoration(color: const ThemeColor(0xFFEFE3D2, 0xFF413939), borderRadius: BorderRadius.circular(9)),
        child: FractionallySizedBox(
          widthFactor: value.clamp(0.04, 1.0),
          child: Container(decoration: BoxDecoration(color: AppColors.inverse, borderRadius: BorderRadius.circular(9))),
        ),
      ),
    );
  }
}

/// «شروع مرور»: the card's main action, so it is the orange one.
class _StartButton extends StatelessWidget {
  const _StartButton({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        key: const ValueKey('box-start'),
        height: 42,
        padding: const EdgeInsetsDirectional.fromSTEB(18, 0, 7, 0),
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(100),
          boxShadow: const [BoxShadow(color: Color(0xFFC43815), offset: Offset(0, 4))],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          NText(text, size: 14.5, weight: 1000, color: Colors.white, maxLines: 1),
          const SizedBox(width: 10),
          Container(
            width: 28,
            height: 28,
            decoration: const BoxDecoration(color: Color(0x33FFFFFF), shape: BoxShape.circle),
            // Play points right (▶), as on every player.
            child: const Directionality(textDirection: TextDirection.ltr, child: Icon(Icons.play_arrow_rounded, size: 18, color: Colors.white)),
          ),
        ]),
      ),
    );
  }
}

class _Streak extends StatelessWidget {
  const _Streak({required this.days});

  final int days;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(color: const ThemeColor(0xFFFFE6DC, 0xFF3C2E39), borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(SolarIconsBold.fire, size: 13, color: ThemeColor(0xFFE2552B, 0xFFEE9A81)),
        const SizedBox(width: 4),
        NText('${faNum(days)} روز پشت سر هم', size: 11, weight: 900, color: const ThemeColor(0xFFE2552B, 0xFFEE9A81), maxLines: 1),
      ]),
    );
  }
}

class _CompactReviewCard extends StatelessWidget {
  const _CompactReviewCard({required this.box});

  final ReviewBox box;

  @override
  Widget build(BuildContext context) {
    final due = box.dueToday;
    return GestureDetector(
      onTap: () => due > 0 ? _review(context) : _openBox(context),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 24),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: AppColors.inverse, borderRadius: BorderRadius.circular(24)),
        child: Row(
          textDirection: TextDirection.rtl,
          children: [
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: Color(0x1FFFFFFF), shape: BoxShape.circle),
              child: const BoxIcon(color: Colors.white, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const NText('مرور امروز', size: 16, weight: 900, color: Colors.white),
                  NText(
                    due == 0
                        ? (box.reviewedToday > 0 ? 'امروز همه را مرور کردید' : 'امروز کارتی ندارید')
                        : '${faNum(due)} کارت، حدود ${faNum(box.minutesToday)} دقیقه',
                    size: 12,
                    weight: 500,
                    color: const Color(0xB3FFFFFF),
                  ),
                ],
              ),
            ),
            if (due > 0)
              Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(100)),
                child: const NText('شروع', size: 14, weight: 800, color: Colors.white, maxLines: 1),
              ),
          ],
        ),
      ),
    );
  }
}

void _openBox(BuildContext context) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const BoxScreen()));
}

/// [noteIds] with [title]: the notes of one binder together.
Future<void> openReview(BuildContext context, {String? noteId, String? subject, List<String>? noteIds, String? title}) async {
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ReviewScreen(noteId: noteId, subject: subject, noteIds: noteIds, title: title)));
  NotesStore.instance.changed();
}

/// Reviewing needs the server; offline it says so instead.
void _review(BuildContext context) {
  if (NotesStore.instance.offline) {
    showReToast(context, 'مرور به اینترنت نیاز دارد؛ وقتی وصل شد، بزنید.', ReToastType.info);
    return;
  }
  openReview(context);
}

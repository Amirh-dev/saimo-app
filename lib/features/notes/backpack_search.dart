import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:simo_learn/features/notes/notes_cache.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_search.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_notes.dart';

/// Keeps the [index] of the backpack: what's on the phone is read first, and
/// the server is asked only for what isn't there or has changed.
///
/// - Searching itself never makes a request.
/// - The lists (own notes, bought notes, exams) and the cards are asked for
///   again only when they are out of date; with nothing changed, opening the
///   search asks nothing.
/// - What's written in notes comes only once the student searches, several
///   notes to a request and one request at a time.
///
/// It lives as long as the app, so only what changed is read again.
class BackpackSearch extends ChangeNotifier {
  BackpackSearch._();

  static final BackpackSearch instance = BackpackSearch._();

  static const _listsFor = Duration(minutes: 10);
  static const ownPerRequest = 10;
  static const boughtPerRequest = 5;

  final index = SearchIndex();

  /// What each group of the index was read from. The phone's cache makes a new
  /// map whenever something changes, so the same one means the same content.
  final _from = <String, Object>{};

  Object? _repo;
  List<OwnNote> _own = const [];
  List<StoreNote> _bought = const [];
  int _busy = 0;

  /// Raised when the search closes or the account changes: whatever was still
  /// loading stops.
  int _session = 0;
  bool _wantTexts = false;
  Future<void>? _texts;

  /// Something is still coming in.
  bool get busy => _busy > 0;

  /// The search was opened.
  Future<void> open() async {
    final session = ++_session;
    _wantTexts = false;
    _texts = null;
    final repo = NotesStore.instance.repository;
    if (!identical(_repo, repo)) {
      _forget();
      _repo = repo;
    }
    await _track(() async {
      await NotesCache.instance.open();
      if (session != _session) return;
      _own = OwnNotesRepository.cachedList() ?? _own;
      _bought = [...?NotesRepository.cachedMyNotes(), ...?NotesRepository.cachedMyNotes(exams: true)];
      _readTitles();
      await _readCards(session);
      if (session != _session || NotesStore.instance.offline) return;
      await Future.wait([_askLists(session), refreshCards()]);
    });
  }

  /// The search was closed.
  void close() {
    _session++;
    _wantTexts = false;
  }

  /// The student is searching: the notes' texts are needed too.
  Future<void> wantTexts() {
    _wantTexts = true;
    return _texts ??= _track(() => _loadTexts(_session));
  }

  void clear() {
    close();
    _forget();
    _repo = null;
  }

  void _forget() {
    index.clear();
    _from.clear();
    _own = const [];
    _bought = const [];
  }

  Future<void> _track(Future<void> Function() job) async {
    _busy++;
    notifyListeners();
    try {
      await job();
    } catch (error) {
      // Whatever didn't come is just not searched.
      debugPrint('Search: $error');
    } finally {
      _busy--;
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------- lists

  Future<void> _askLists(int session) async {
    final own = NotesStore.instance.own;
    final repo = NotesStore.instance.repository;
    await Future.wait([
      if (own != null && !OwnNotesRepository.listFresh(_listsFor))
        _track(() async {
          final list = await own.list();
          if (session == _session) _own = list;
        }),
      if (repo != null && !NotesRepository.myNotesFresh(_listsFor))
        _track(() async {
          final lists = await Future.wait([repo.myNotes(), repo.myNotes(exams: true)]);
          if (session == _session) _bought = [...lists[0], ...lists[1]];
        }),
    ]);
    if (session != _session) return;
    _readTitles();
    if (_wantTexts) {
      // Notes that weren't in the kept list.
      await _texts;
      if (session == _session) await _loadTexts(session);
    }
  }

  /// The names of everything, together and at once: they are what a search
  /// looks at first.
  void _readTitles() {
    final own = {for (final n in _own) n.id};
    final box = NotesStore.instance.box.notes;
    final decks = {for (final d in box) d.noteId};
    index.putNow('titles', [
      for (final n in _own) ownNoteTitle(n),
      for (final n in _bought) boughtNoteTitle(n),
      // Bought decks with no card in the box yet.
      for (final n in NotesRepository.cachedMyDecks() ?? const <StoreNote>[])
        if (!decks.contains(n.id)) boughtNoteTitle(n),
      // An own note's cards are found through the note.
      for (final d in box)
        if (!own.contains(d.noteId) && d.total > 0) deckTitle(d),
    ]);
    // Notes that are gone.
    final keep = {'titles', 'cards', for (final id in own) 'own:$id', for (final n in _bought) 'sections:${n.id}'};
    for (final k in [...index.keys]) {
      if (keep.contains(k)) continue;
      index.remove(k);
      _from.remove(k);
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------- cards

  /// Reads the cards again if they changed, and asks the server for them only
  /// when what's kept is out of date.
  Future<void> refreshCards() async {
    final session = _session;
    final repo = NotesStore.instance.repository;
    if (repo == null) return;
    await _track(() async {
      List<ReviewItem>? asked;
      if (!NotesRepository.cardsFresh() && !NotesStore.instance.offline) asked = await repo.reviewCards();
      if (session != _session) return;
      await _readCards(session, asked);
      if (session == _session) _readTitles();
    });
  }

  Future<void> _readCards(int session, [List<ReviewItem>? asked]) async {
    final kept = NotesCache.instance.get('cards');
    if (kept == null && asked == null) return;
    // Own notes' cards are found in the notes themselves.
    await _read(session, 'cards', kept ?? asked!, () => cardDocs((kept == null ? asked! : NotesRepository.cachedCardsRead()).where((c) => !c.ownNote)));
  }

  // ---------------------------------------------------------------- texts

  Future<void> _loadTexts(int session) async {
    // What's on the phone.
    for (final n in [..._own]) {
      await _readOwn(session, n);
    }
    for (final n in [..._bought]) {
      if (!n.isExam) await _readSections(session, n);
    }
    if (session != _session || NotesStore.instance.offline) return;
    // Then the rest, one request after the other.
    final own = NotesStore.instance.own;
    if (own != null) {
      await _inTurns(session, [
        for (final n in _own)
          if (!OwnNotesRepository.hasDraft(n.id) && NotesCache.instance.get('own:${n.id}')?['updatedAt'] != n.updatedAt) n
      ], ownPerRequest, (some) => own.loadMany([for (final n in some) n.id]), (n) => own.open(n.id), (n, got) => _readOwn(session, n, got));
    }
    final repo = NotesStore.instance.repository;
    if (repo != null) {
      await _inTurns(session, [
        for (final n in _bought)
          if (!n.isExam && !NotesRepository.sectionsFresh(n.id)) n
      ], boughtPerRequest, (some) => repo.loadSections([for (final n in some) n.id]), (n) => repo.detail(n.id),
          (n, got) => _readSections(session, n, got?.sections));
    }
  }

  /// Loads [items] a few at a time with [many]; when the server refuses a
  /// request (one of its notes is gone), that few one by one with [single].
  Future<void> _inTurns<T, R>(
    int session,
    List<T> items,
    int perRequest,
    Future<void> Function(List<T> some) many,
    Future<R> Function(T item) single,
    Future<void> Function(T item, R? got) read,
  ) async {
    for (var i = 0; i < items.length; i += perRequest) {
      if (session != _session) return;
      final some = items.sublist(i, i + perRequest > items.length ? items.length : i + perRequest);
      var together = true;
      try {
        await many(some);
      } catch (error) {
        if (isOfflineError(error)) rethrow;
        together = false;
      }
      for (final item in some) {
        if (session != _session) return;
        R? got;
        if (!together) {
          try {
            got = await single(item);
          } catch (error) {
            if (isOfflineError(error)) rethrow;
            continue;
          }
        }
        await read(item, got);
      }
      notifyListeners();
    }
  }

  Future<void> _readOwn(int session, OwnNote n, [OwnNote? got]) async {
    final kept = NotesCache.instance.get('own:${n.id}');
    if (kept == null && got == null) return;
    await _read(session, 'own:${n.id}', kept ?? got!, () => ownNoteBlocks(kept == null ? got! : OwnNote.fromJson(kept)));
  }

  Future<void> _readSections(int session, StoreNote n, [List<NoteSection>? got]) async {
    final kept = NotesCache.instance.get('sections:${n.id}') ?? NotesCache.instance.get('detail:${n.id}');
    if (kept == null && got == null) return;
    await _read(session, 'sections:${n.id}', kept ?? got!, () => boughtNoteSections(n, got ?? NotesRepository.cachedSections(n.id) ?? const []));
  }

  Future<void> _read(int session, String key, Object from, Iterable<SearchDoc> Function() docs) async {
    if (session != _session || identical(_from[key], from)) return;
    await index.put(key, docs());
    _from[key] = from;
    if (key == 'cards') notifyListeners();
  }
}

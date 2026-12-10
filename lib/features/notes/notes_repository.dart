import 'package:simo_learn/data/analytics/analytics_events.dart';
import 'package:simo_learn/data/analytics/app_analytics.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/notes/card_limits.dart';
import 'package:simo_learn/features/notes/notes_cache.dart';
import 'package:simo_learn/features/notes/notes_models.dart';

/// The notes API. Uses rawRequest because lib/graphql/schema.graphql is
/// stale.
class NotesRepository {
  NotesRepository(this._graphql);

  final GraphQLRepository _graphql;

  Future<Map<String, dynamic>> _q(String query, [Map<String, dynamic> variables = const {}]) => _graphql.rawRequest(query: query, variables: variables);

  static NotesCache get _cache => NotesCache.instance;

  // ---- what was fetched last time (see NotesCache)

  static List<StoreNote>? cachedMyNotes({bool exams = false}) {
    final data = _cache.get(_myKey(exams));
    if (data == null) return null;
    return [
      for (final n in (data['myNotes'] as List? ?? const []))
        if (n is Map<String, dynamic>) StoreNote.fromJson(n),
    ];
  }

  static NoteDetail? cachedDetail(String id) {
    final data = _cache.get('detail:$id')?['noteDetail'];
    return data is Map<String, dynamic> ? NoteDetail.fromJson(data) : null;
  }

  static ReviewBox? cachedBox() {
    final data = _cache.get('box')?['reviewBox'];
    return data is Map<String, dynamic> ? ReviewBox.fromJson(data) : null;
  }

  static String _myKey(bool exams) => exams ? 'myNotes:EXAM' : 'myNotes:NOTE';
  static const _myDecksKey = 'myNotes:DECK';

  /// The card decks bought last time (none from a server without decks).
  static List<StoreNote>? cachedMyDecks() {
    final data = _cache.get(_myDecksKey);
    if (data == null) return null;
    return [
      for (final n in (data['myNotes'] as List? ?? const []))
        if (n is Map<String, dynamic>) StoreNote.fromJson(n),
    ];
  }

  /// Both bought lists were fetched within [maxAge] and nothing changed since.
  static bool myNotesFresh(Duration maxAge) => _cache.isFresh(_myKey(false), maxAge) && _cache.isFresh(_myKey(true), maxAge);

  static bool detailFresh(String id, Duration maxAge) => _cache.isFresh('detail:$id', maxAge);

  /// Something about note [noteId] changed here (progress, box, owning it).
  static void _noteChanged(String noteId) {
    _cache.stale('detail:$noteId');
    _cache.stale(_myKey(false));
    _cache.stale(_myKey(true));
    _cache.stale(_myDecksKey);
  }

  Future<List<StoreNote>> store({String? subject, String? search, bool exams = false}) async {
    final data = await _q('''
query NoteStore(\$subject: String, \$search: String, \$kind: NoteKind) {
  noteStore(subject: \$subject, search: \$search, kind: \$kind, limit: 60) { ${StoreNote.fields} }
}''', {'subject': subject, 'search': search, 'kind': exams ? 'EXAM' : 'NOTE'});
    return [
      for (final n in (data['noteStore'] as List? ?? const []))
        if (n is Map<String, dynamic>) StoreNote.fromJson(n),
    ];
  }

  /// A server from before packages refuses their fields, arguments and kind.
  static bool _oldServer(Object e) {
    final t = e.toString();
    return t.contains('Cannot query field') || t.contains('Unknown argument') || t.contains('PACKAGE') || t.contains('DECK');
  }

  /// Card decks on sale; empty from servers without decks.
  Future<List<StoreNote>> decks({String? subject, String? search}) async {
    try {
      final data = await _q('''
query NoteDecks(\$subject: String, \$search: String) {
  noteStore(subject: \$subject, search: \$search, kind: DECK, limit: 60) { ${StoreNote.fieldsV2} }
}''', {'subject': subject, 'search': search});
      return [
        for (final n in (data['noteStore'] as List? ?? const []))
          if (n is Map<String, dynamic>) StoreNote.fromJson(n),
      ];
    } catch (e) {
      if (_oldServer(e)) return const [];
      rethrow;
    }
  }

  /// The card decks the student has; empty from servers without decks.
  Future<List<StoreNote>> myDecks() async {
    try {
      final data = await _q('query MyDecks { myNotes(kind: DECK) { ${StoreNote.fieldsV2} } }');
      _cache.put(_myDecksKey, data);
      return [
        for (final n in (data['myNotes'] as List? ?? const []))
          if (n is Map<String, dynamic>) StoreNote.fromJson(n),
      ];
    } catch (e) {
      if (_oldServer(e)) return const [];
      rethrow;
    }
  }

  /// Packages on sale; empty from servers without packages.
  Future<List<StoreNote>> packages({String? subject, String? search}) async {
    try {
      final data = await _q('''
query NotePackages(\$subject: String, \$search: String) {
  noteStore(subject: \$subject, search: \$search, kind: PACKAGE, limit: 30) { ${StoreNote.fieldsV2} }
}''', {'subject': subject, 'search': search});
      return [
        for (final n in (data['noteStore'] as List? ?? const []))
          if (n is Map<String, dynamic>) StoreNote.fromJson(n),
      ];
    } catch (e) {
      if (_oldServer(e)) return const [];
      rethrow;
    }
  }

  /// The curriculum tree, for grouping exam sets by chapter; kept for a day.
  Future<List<CurriculumNode>> tree() async {
    var data = _cache.get('tree');
    // An empty tree is asked for again each time: once the admin fills it,
    // binders and the new-note place steps show up without waiting a day.
    final empty = (data?['curriculumTree'] as List?)?.isEmpty ?? true;
    if (data == null || empty || !_cache.isFresh('tree', const Duration(days: 1))) {
      try {
        data = await _q('query CurriculumTree { curriculumTree { id parentID title } }');
        _cache.put('tree', data);
      } catch (_) {
        if (data == null) rethrow;
      }
    }
    return [
      for (final n in (data['curriculumTree'] as List? ?? const []))
        if (n is Map<String, dynamic>) CurriculumNode.fromJson(n),
    ];
  }

  static List<CurriculumNode> cachedTree() => [
        for (final n in (_cache.get('tree')?['curriculumTree'] as List? ?? const []))
          if (n is Map<String, dynamic>) CurriculumNode.fromJson(n),
      ];

  Future<List<String>> subjects() async {
    final data = await _q('query NoteStoreSubjects { noteStoreSubjects }');
    return [for (final s in (data['noteStoreSubjects'] as List? ?? const [])) s as String];
  }

  /// Bought notes, or with [exams] the exam sets the student has (bought, or
  /// included with a bought note).
  Future<List<StoreNote>> myNotes({bool exams = false}) async {
    final kind = exams ? 'EXAM' : 'NOTE';
    Map<String, dynamic> data;
    try {
      data = await _q('query MyNotes { myNotes(kind: $kind) { ${StoreNote.fieldsV2} } }');
    } catch (e) {
      if (!_oldServer(e)) rethrow;
      data = await _q('query MyNotes { myNotes(kind: $kind) { ${StoreNote.fields} } }');
    }
    _cache.put(_myKey(exams), data);
    return [
      for (final n in (data['myNotes'] as List? ?? const []))
        if (n is Map<String, dynamic>) StoreNote.fromJson(n),
    ];
  }

  Future<NoteDetail> detail(String id) async {
    Map<String, dynamic> data;
    try {
      data = await _q(NoteDetail.queryV3, {'id': id});
    } catch (e) {
      if (!_oldServer(e)) rethrow;
      try {
        // A server from before binder notes (Dec 2026).
        data = await _q(NoteDetail.queryV2, {'id': id});
      } catch (e) {
        if (!_oldServer(e)) rethrow;
        data = await _q(NoteDetail.query, {'id': id});
      }
    }
    _cache.put('detail:$id', data);
    return NoteDetail.fromJson(data['noteDetail'] as Map<String, dynamic>);
  }

  Future<NoteTest> test(String noteId, NoteTestKind kind) async {
    final data = await _q('''
query NoteTest(\$noteID: ID!, \$kind: NoteRunKind!) {
  noteTest(noteID: \$noteID, kind: \$kind) { minutes questions { ${NoteQuestion.fields} } }
}''', {'noteID': noteId, 'kind': kind.api});
    final t = data['noteTest'] as Map<String, dynamic>;
    return NoteTest(
      kind: kind,
      minutes: (t['minutes'] as num?)?.toInt() ?? 0,
      questions: [
        for (final q in (t['questions'] as List? ?? const []))
          if (q is Map<String, dynamic>) NoteQuestion.fromJson(q),
      ],
    );
  }

  Future<NoteRunResult> submitTest(String noteId, NoteTestKind kind, Map<String, NoteAnswer> answers, int seconds) async {
    String query(String fields) => '''
mutation SubmitNoteTest(\$noteID: ID!, \$kind: NoteRunKind!, \$answers: [NoteAnswerInput!]!, \$seconds: Int!) {
  submitNoteTest(noteID: \$noteID, kind: \$kind, answers: \$answers, durationSeconds: \$seconds) {
    kind correct wrong skipped durationSeconds recapURL
    items { question { $fields } correct skipped choice correctChoice answerLabel correctLabel explanation solutionURL inBox }
  }
}''';
    final vars = {
      'noteID': noteId,
      'kind': kind.api,
      'seconds': seconds,
      'answers': [
        for (final e in answers.entries)
          if (!e.value.empty) {'key': e.key, 'choice': e.value.choice, 'text': e.value.text},
      ],
    };
    Map<String, dynamic> data;
    try {
      data = await _q(query(NoteQuestion.fieldsV2), vars);
    } catch (e) {
      // Field errors are refused before the run is saved, so asking again is safe.
      if (!_oldServer(e)) rethrow;
      data = await _q(query(NoteQuestion.fields), vars);
    }
    _noteChanged(noteId);
    _cache.stale('box');
    final result = NoteRunResult.fromJson(data['submitNoteTest'] as Map<String, dynamic>);
    AppAnalytics.instance.noteTestSubmitted(
      noteId: noteId,
      kind: kind.api,
      correct: result.correct,
      wrong: result.wrong,
      skipped: result.skipped,
      seconds: seconds,
    );
    return result;
  }

  Future<void> skipPretest(String noteId) async {
    await _q(r'mutation SkipNotePretest($id: ID!) { skipNotePretest(noteID: $id) }', {'id': noteId});
    _noteChanged(noteId);
    AppAnalytics.instance.notePretestSkipped(noteId);
  }

  Future<NotePage> page(String noteId, {String? sectionKey, String? path}) async {
    final data = await _q(r'''
query NotePage($noteID: ID!, $sectionKey: String, $page: String) {
  notePage(noteID: $noteID, sectionKey: $sectionKey, page: $page) { url title sectionKey }
}''', {'noteID': noteId, 'sectionKey': sectionKey, 'page': path});
    return NotePage.fromJson(data['notePage'] as Map<String, dynamic>);
  }

  Future<bool> practiceAnswer(String noteId, String key, Object? answer) async {
    final data = await _q(r'''
mutation RecordNotePracticeAnswer($noteID: ID!, $answer: NoteAnswerInput!) {
  recordNotePracticeAnswer(noteID: $noteID, answer: $answer)
}''', {
      'noteID': noteId,
      'answer': {'key': key, if (answer is int) 'choice': answer, if (answer is String) 'text': answer},
    });
    final correct = data['recordNotePracticeAnswer'] as bool? ?? false;
    AppAnalytics.instance.notePracticeAnswered(noteId: noteId, correct: correct);
    return correct;
  }

  Future<void> markRead(String noteId, String sectionKey) async {
    await _q(r'mutation MarkNoteSectionRead($noteID: ID!, $key: String!) { markNoteSectionRead(noteID: $noteID, sectionKey: $key) }',
        {'noteID': noteId, 'key': sectionKey});
    _noteChanged(noteId);
    AppAnalytics.instance.noteSectionRead(noteId);
  }

  Future<void> setInBox(String noteId, ReviewSource source, String key, bool inBox) async {
    await _q(r'''
mutation SetNoteReviewItem($noteID: ID!, $source: ReviewSource!, $key: String!, $inBox: Boolean!) {
  setNoteReviewItem(noteID: $noteID, source: $source, key: $key, inBox: $inBox)
}''', {'noteID': noteId, 'source': source == ReviewSource.card ? 'CARD' : 'QUESTION', 'key': key, 'inBox': inBox});
    _noteChanged(noteId);
    _cache.stale('box');
    AppAnalytics.instance.reviewItemToggled(
        source: source == ReviewSource.card ? 'card' : 'question', added: inBox);
  }

  /// An owned note's cards with whether each is in the box.
  Future<List<NoteCardPick>> noteCards(String noteId) async {
    final data = await _q(r'''
query NoteCards($noteID: ID!) {
  noteCards(noteID: $noteID) { key sectionKey sectionTitle kind front back inBox }
}''', {'noteID': noteId});
    return [
      for (final c in (data['noteCards'] as List? ?? const []))
        if (c is Map<String, dynamic>) NoteCardPick.fromJson(c),
    ];
  }

  /// Puts [keys] (or with [all] every card) of a note into the box; returns
  /// how many of its review cards are in the box now.
  Future<int> setCardsInBox(String noteId, {List<String> keys = const [], bool all = false}) async {
    final data = await _q(r'''
mutation SetNoteCardsInBox($noteID: ID!, $keys: [String!], $all: Boolean) {
  setNoteCardsInBox(noteID: $noteID, keys: $keys, all: $all)
}''', {'noteID': noteId, 'keys': keys, 'all': all});
    _noteChanged(noteId);
    _cardsChanged();
    AppAnalytics.instance.reviewItemToggled(source: 'card', added: true);
    return (data['setNoteCardsInBox'] as num?)?.toInt() ?? 0;
  }

  /// Today's cards (of one deck when [noteId] is set; [freeDeckId] is the
  /// free cards). [hard]: only the cards the student keeps forgetting, due or
  /// not.
  Future<List<ReviewItem>> reviewQueue({String? noteId, int limit = 50, bool hard = false, String? subject}) async {
    Map<String, dynamic> data;
    if (subject != null) {
      // One subject's free cards (only servers that group them ask this).
      String bySubject(String fields) => '''
query ReviewQueue(\$noteID: ID, \$limit: Int, \$hard: Boolean, \$subject: String) {
  reviewQueue(noteID: \$noteID, limit: \$limit, hard: \$hard, subject: \$subject) {
    dueCount
    items { $fields }
  }
}''';
      final vars = {'noteID': noteId, 'limit': limit, 'hard': hard, 'subject': subject};
      try {
        data = await _q(bySubject(ReviewItem.fieldsV3), vars);
      } catch (_) {
        // A server from before voice blocks.
        data = await _q(bySubject(ReviewItem.fieldsV2), vars);
      }
      return _items((data['reviewQueue'] as Map<String, dynamic>? ?? const {})['items']);
    }
    String queue(String fields) => '''
query ReviewQueue(\$noteID: ID, \$limit: Int, \$hard: Boolean) {
  reviewQueue(noteID: \$noteID, limit: \$limit, hard: \$hard) {
    dueCount
    items { $fields }
  }
}''';
    final vars = {'noteID': noteId, 'limit': limit, 'hard': hard};
    try {
      try {
        data = await _q(queue(ReviewItem.fieldsV3), vars);
      } catch (_) {
        // A server from before voice blocks.
        data = await _q(queue(ReviewItem.fieldsV2), vars);
      }
    } catch (_) {
      if (hard) rethrow;
      // A server from before card copies (Dec 2026).
      data = await _q('''
query ReviewQueue(\$noteID: ID, \$limit: Int) {
  reviewQueue(noteID: \$noteID, limit: \$limit) {
    dueCount
    items { ${ReviewItem.fields} }
  }
}''', {'noteID': noteId, 'limit': limit});
    }
    final q = data['reviewQueue'] as Map<String, dynamic>? ?? const {};
    return _items(q['items']);
  }

  static List<ReviewItem> _items(Object? list) => [
        for (final i in (list as List? ?? const []))
          if (i is Map<String, dynamic>) ReviewItem.fromJson(i),
      ];

  /// Every card in the box, or one deck's, for the deck pages and search.
  Future<List<ReviewItem>> reviewCards({String? noteId}) async {
    final data = await _q('query ReviewCards(\$noteID: ID) { reviewCards(noteID: \$noteID) { ${ReviewItem.fieldsV2} } }', {'noteID': noteId});
    if (noteId == null) _cache.put('cards', data);
    return _items(data['reviewCards']);
  }

  /// The whole box's cards as fetched last time.
  static List<ReviewItem>? cachedCards() {
    final data = _cache.get('cards');
    return data == null ? null : _items(data['reviewCards']);
  }

  void _cardsChanged() {
    _cache.stale('box');
    _cache.stale('cards');
  }

  /// How many cards of each kind the student made through «کارت تازه» and
  /// may make, by kind (basic, cloze, occlusion). A server from before the
  /// limits answers with an error: no limits then.
  Future<Map<String, FreeCardLimit>> freeCardLimits() async {
    try {
      final data = await _q('query FreeCardLimits { freeCardLimits { kind used limit } }', const {});
      return {
        for (final m in (data['freeCardLimits'] as List? ?? const []).cast<Map<String, dynamic>>())
          m['kind'] as String: FreeCardLimit(used: (m['used'] as num).toInt(), limit: (m['limit'] as num?)?.toInt()),
      };
    } on GraphQLRawException catch (e) {
      if (e.toString().contains('freeCardLimits')) return const {};
      rethrow;
    }
  }

  /// How many voices and pictures the student keeps in their own notes and
  /// may keep, by kind (voice, image). Older servers: no limits.
  Future<Map<String, FreeCardLimit>> ownMediaLimits() async {
    try {
      final data = await _q('query OwnMediaLimits { ownMediaLimits { kind used limit } }', const {});
      return {
        for (final m in (data['ownMediaLimits'] as List? ?? const []).cast<Map<String, dynamic>>())
          m['kind'] as String: FreeCardLimit(used: (m['used'] as num).toInt(), limit: (m['limit'] as num?)?.toInt()),
      };
    } on GraphQLRawException catch (e) {
      if (e.toString().contains('ownMediaLimits')) return const {};
      rethrow;
    }
  }

  /// A card without a note; it goes to «کارت‌های آزاد».
  Future<ReviewItem> createFreeCard(CardDraft draft) async {
    final data = await _q('mutation CreateFreeCard(\$input: ReviewCardInput!) { createFreeCard(input: \$input) { ${ReviewItem.fieldsV2} } }', {'input': draft.toJson()});
    _cardsChanged();
    AppAnalytics.instance.reviewItemToggled(source: 'free', added: true);
    return ReviewItem.fromJson(data['createFreeCard'] as Map<String, dynamic>);
  }

  /// Rewrites the student's copy of card [id]; [startOver] puts it back to the
  /// first compartment.
  Future<ReviewItem> editReviewCard(String id, CardDraft draft, {bool startOver = false}) async {
    final data = await _q(
        'mutation EditReviewCard(\$id: ID!, \$input: ReviewCardInput!, \$startOver: Boolean) { editReviewCard(id: \$id, input: \$input, startOver: \$startOver) { ${ReviewItem.fieldsV2} } }',
        {'id': id, 'input': draft.toJson(), 'startOver': startOver});
    _cardsChanged();
    return ReviewItem.fromJson(data['editReviewCard'] as Map<String, dynamic>);
  }

  /// Takes cards out of the box; returns how many went.
  Future<int> deleteReviewCards(List<String> ids) async {
    final data = await _q(r'mutation DeleteReviewCards($ids: [ID!]!) { deleteReviewCards(ids: $ids) }', {'ids': ids});
    _cardsChanged();
    for (final _ in ids) {
      AppAnalytics.instance.reviewItemToggled(source: 'box', added: false);
    }
    return (data['deleteReviewCards'] as num?)?.toInt() ?? 0;
  }

  /// Gives a free-card deck ([subject], '' = cards without one) the name
  /// [name]; returns how many cards moved.
  Future<int> renameFreeDeck(String subject, String name) async {
    final data = await _q(r'mutation RenameFreeDeck($subject: String!, $name: String!) { renameFreeDeck(subject: $subject, name: $name) }',
        {'subject': subject, 'name': name});
    _cardsChanged();
    return (data['renameFreeDeck'] as num?)?.toInt() ?? 0;
  }

  /// Takes a whole deck out of the box: a note's cards (the note stays), or
  /// the free cards of [deck]'s subject (gone). Returns how many went.
  Future<int> removeDeck(ReviewBoxNote deck) async {
    try {
      final data = await _q(r'mutation RemoveReviewDeck($noteID: ID, $subject: String) { removeReviewDeck(noteID: $noteID, subject: $subject) }',
          {'noteID': deck.free ? null : deck.noteId, 'subject': deck.free ? deck.subject : null});
      _cardsChanged();
      if (!deck.free) _noteChanged(deck.noteId);
      return (data['removeReviewDeck'] as num?)?.toInt() ?? 0;
    } on GraphQLRawException catch (e) {
      if (!e.toString().contains('removeReviewDeck')) rethrow;
    }
    // A server from before whole-deck removal: card by card.
    final cards = await reviewCards(noteId: deck.free ? null : deck.noteId);
    final ids = [
      for (final c in cards)
        if (deck.free ? c.free && c.subject.trim() == deck.subject.trim() : c.noteId == deck.noteId) c.id
    ];
    if (ids.isEmpty) return 0;
    final n = await deleteReviewCards(ids);
    if (!deck.free) _noteChanged(deck.noteId);
    return n;
  }

  /// Returns the card's new compartment (1-5).
  Future<int> rate(String id, int rating) async {
    final data = await _q(
        r'mutation RateReviewItem($id: ID!, $rating: Int!) { rateReviewItem(id: $id, rating: $rating) { level dueCount } }', {'id': id, 'rating': rating});
    _cache.stale('box');
    final level = ((data['rateReviewItem'] as Map<String, dynamic>?)?['level'] as num?)?.toInt() ?? 1;
    AppAnalytics.instance.reviewRated(rating: rating, level: level);
    return level;
  }

  static const _boxFields = 'dueToday total levels streakDays reviewedToday forecast spread spreadDays';

  Future<ReviewBox> box() async {
    Map<String, dynamic> data;
    try {
      data = await _q('query ReviewBox { reviewBox { $_boxFields hard notes { noteID title subject cover total due levels reviewedToday hard } } }');
    } on Object catch (_) {
      try {
        // Before card copies (Dec 2026): no hard counts.
        data = await _q('query ReviewBox { reviewBox { $_boxFields notes { noteID title subject cover total due levels reviewedToday } } }');
      } catch (_) {
      // A server from before the per-note fields (Dec 2026) rejects them.
      data = await _q('query ReviewBox { reviewBox { $_boxFields notes { noteID title total due } } }');
      }
    }
    if (data['reviewBox'] is Map<String, dynamic>) _cache.put('box', data);
    return ReviewBox.fromJson(data['reviewBox'] as Map<String, dynamic>? ?? const {});
  }

  Future<void> report(String noteId, String key, NoteReportReason reason, String comment) async {
    await _q(r'''
mutation ReportNoteQuestion($noteID: ID!, $key: String!, $reason: NoteReportReason!, $comment: String) {
  reportNoteQuestion(noteID: $noteID, key: $key, reason: $reason, comment: $comment)
}''', {'noteID': noteId, 'key': key, 'reason': reason.api, 'comment': comment});
    AppAnalytics.instance.noteQuestionReported(reason.api);
  }

  /// Buys [noteId] itself. `alone: true` keeps a newer server from selling the
  /// package an old build would get for a note that is part of one.
  Future<NotePurchaseResult> purchase(String noteId, String idempotencyKey) async {
    Map<String, dynamic> data;
    try {
      data = await _q(r'''
mutation PurchaseNote($noteID: ID!, $key: String!) {
  purchaseNote(noteID: $noteID, idempotencyKey: $key, alone: true) { purchaseID status redirectURL owned }
}''', {'noteID': noteId, 'key': idempotencyKey});
    } catch (e) {
      if (!e.toString().contains('Unknown argument')) rethrow;
      data = await _q(r'''
mutation PurchaseNote($noteID: ID!, $key: String!) {
  purchaseNote(noteID: $noteID, idempotencyKey: $key) { purchaseID status redirectURL owned }
}''', {'noteID': noteId, 'key': idempotencyKey});
    }
    final result = NotePurchaseResult.fromJson(data['purchaseNote'] as Map<String, dynamic>);
    if (result.owned) _noteChanged(noteId);
    return result;
  }

  Future<NotePurchaseResult> purchaseStatus(String purchaseId) async {
    final data = await _q(r'query NotePurchase($id: ID!) { notePurchase(id: $id) { purchaseID status redirectURL owned } }', {'id': purchaseId});
    final result = NotePurchaseResult.fromJson(data['notePurchase'] as Map<String, dynamic>);
    // The note isn't named here: both bought lists are refetched.
    if (result.owned) {
      _cache.stale(_myKey(false));
      _cache.stale(_myKey(true));
    }
    return result;
  }
}

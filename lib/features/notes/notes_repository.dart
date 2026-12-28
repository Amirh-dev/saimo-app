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

  static const _myPackagesKey = 'myNotes:PACKAGE';

  /// The card decks bought last time (none from a server without decks).
  static List<StoreNote>? cachedMyDecks() => _cachedList(_myDecksKey);

  /// The packages bought last time, with their parts' ids.
  static List<StoreNote>? cachedMyPackages() => _cachedList(_myPackagesKey);

  static List<StoreNote>? _cachedList(String key) {
    final data = _cache.get(key);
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
    _cache.stale('sections:$noteId');
    _cache.stale(_myKey(false));
    _cache.stale(_myKey(true));
    _cache.stale(_myDecksKey);
    _cache.stale(_myPackagesKey);
  }

  /// A server from before a field, argument, type or kind refuses the query.
  static bool _oldServer(Object e) {
    final t = e.toString();
    return t.contains('Cannot query field') || t.contains('Unknown argument') || t.contains('Unknown type') || t.contains('PACKAGE') || t.contains('DECK');
  }

  /// Asks with the newest of [queries] this server knows, newest first.
  Future<Map<String, dynamic>> _newestOf(List<String> queries, [Map<String, dynamic> variables = const {}]) async {
    for (var i = 0; ; i++) {
      try {
        return await _q(queries[i], variables);
      } catch (e) {
        if (i == queries.length - 1 || !_oldServer(e)) rethrow;
      }
    }
  }

  static List<StoreNote> _storeNotes(Object? json) => [
        for (final n in (json as List? ?? const []))
          if (n is Map<String, dynamic>) StoreNote.fromJson(n),
      ];

  Future<List<StoreNote>> store({String? subject, String? search, bool exams = false, List<NoteTag> tags = const []}) {
    return _store(exams ? 'EXAM' : 'NOTE', StoreNote.fields, 60, subject, search, tags);
  }

  Future<List<StoreNote>> _store(String kind, String fields, int limit, String? subject, String? search, List<NoteTag> tags) async {
    // The tags go along only when asked for, so older servers still answer.
    final tagged = tags.isNotEmpty;
    String query(String fields) => '''
query NoteStore(\$subject: String, \$search: String${tagged ? ', \$tags: [NoteTagInput!]' : ''}) {
  noteStore(subject: \$subject, search: \$search, kind: $kind, limit: $limit${tagged ? ', tags: \$tags' : ''}) { $fields }
}''';
    final data = await _newestOf([query('$fields ${StoreNote.discount}'), query(fields)], {
      'subject': subject,
      'search': search,
      if (tagged) 'tags': [for (final t in tags) t.toJson()],
    });
    return _storeNotes(data['noteStore']);
  }

  /// Card decks on sale; empty from servers without decks.
  Future<List<StoreNote>> decks({String? subject, String? search, List<NoteTag> tags = const []}) async {
    try {
      return await _store('DECK', StoreNote.fieldsV2, 60, subject, search, tags);
    } catch (e) {
      if (_oldServer(e)) return const [];
      rethrow;
    }
  }

  /// Packages on sale; empty from servers without packages.
  Future<List<StoreNote>> packages({String? subject, String? search, List<NoteTag> tags = const []}) async {
    try {
      return await _store('PACKAGE', StoreNote.fieldsV2, 30, subject, search, tags);
    } catch (e) {
      if (_oldServer(e)) return const [];
      rethrow;
    }
  }

  /// The tags of what is on sale in [subject] (every subject when null), for
  /// the store's filter; empty from servers without tags.
  Future<List<NoteTag>> storeTags({String? subject}) async {
    try {
      final data = await _q('query NoteStoreTags(\$subject: String) { noteStoreTags(subject: \$subject) { kind title } }', {'subject': subject});
      return NoteTag.list(data['noteStoreTags']);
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
      return _storeNotes(data['myNotes']);
    } catch (e) {
      if (_oldServer(e)) return const [];
      rethrow;
    }
  }

  /// Bought packages with the ids of their parts, so the backpack can show a
  /// package's decks together; none from a server that doesn't send them.
  Future<List<StoreNote>> myPackages() async {
    try {
      final data = await _q('query MyPackages { myNotes(kind: PACKAGE) { id code kind title subject grade coverURL owned itemIDs } }');
      _cache.put(_myPackagesKey, data);
      return _storeNotes(data['myNotes']);
    } catch (e) {
      if (_oldServer(e)) return const [];
      rethrow;
    }
  }

  Future<List<String>> subjects() async {
    final data = await _q('query NoteStoreSubjects { noteStoreSubjects }');
    return [for (final s in (data['noteStoreSubjects'] as List? ?? const [])) s as String];
  }

  /// Bought notes, or with [exams] the exam sets the student has (bought, or
  /// included with a bought note).
  Future<List<StoreNote>> myNotes({bool exams = false}) async {
    final kind = exams ? 'EXAM' : 'NOTE';
    final data = await _newestOf([
      for (final fields in const [StoreNote.fieldsV3, StoreNote.fieldsV2, StoreNote.fields]) 'query MyNotes { myNotes(kind: $kind) { $fields } }',
    ]);
    _cache.put(_myKey(exams), data);
    return _storeNotes(data['myNotes']);
  }

  Future<NoteDetail> detail(String id) async {
    final data = await _newestOf([NoteDetail.queryV6, NoteDetail.queryV5, NoteDetail.queryV4, NoteDetail.queryV3, NoteDetail.queryV2, NoteDetail.query], {'id': id});
    _cache.put('detail:$id', data);
    final detail = data['noteDetail'] as Map<String, dynamic>;
    _cache.put('sections:$id', {'sections': detail['sections']});
    return NoteDetail.fromJson(detail);
  }

  /// Section titles change only when the author publishes again, and opening
  /// the note brings the new ones anyway.
  static bool sectionsFresh(String id) => _cache.isFresh('sections:$id', const Duration(days: 3));

  static List<NoteSection>? cachedSections(String id) {
    final data = _cache.get('sections:$id') ?? _cache.get('detail:$id')?['noteDetail'];
    return data is! Map<String, dynamic>
        ? null
        : [
            for (final s in (data['sections'] as List? ?? const []))
              if (s is Map<String, dynamic>) NoteSection.fromJson(s),
          ];
  }

  /// Fetches the section titles of several bought notes in one request and
  /// keeps them (see [cachedSections]).
  Future<void> loadSections(List<String> ids) async {
    final data = await _q(
      'query SearchSections(${[for (var i = 0; i < ids.length; i++) '\$i$i: ID!'].join(', ')}) '
      '{ ${[for (var i = 0; i < ids.length; i++) 'n$i: noteDetail(id: \$i$i) { sections { key title free read locked } }'].join(' ')} }',
      {for (final (i, id) in ids.indexed) 'i$i': id},
    );
    for (final (i, id) in ids.indexed) {
      if (data['n$i'] case final Map<String, dynamic> d) _cache.put('sections:$id', {'sections': d['sections']}, slow: true);
    }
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
    _cardsChanged();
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
    _cardsChanged();
    AppAnalytics.instance.reviewItemToggled(
        source: source == ReviewSource.card ? 'card' : 'question', added: inBox);
  }

  /// An owned note's cards with whether each is in the box.
  Future<List<NoteCardPick>> noteCards(String noteId) async {
    String query(String more) => '''
query NoteCards(\$noteID: ID!) {
  noteCards(noteID: \$noteID) { key sectionKey sectionTitle kind front back inBox$more }
}''';
    final data = await _newestOf([query(' frontImageURL backImageURL masks { x y w h target label }'), query('')], {'noteID': noteId});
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

  /// Puts all of a note's cards into the box, [perDay] new ones a day from
  /// today; again with another number, plans the ones not seen yet anew.
  /// Returns the new cards of each day, today first (empty: none are left).
  Future<List<int>> startNoteCards(String noteId, int perDay) async {
    try {
      final data = await _q(r'''
mutation StartNoteCards($noteID: ID!, $perDay: Int!) {
  startNoteCards(noteID: $noteID, perDay: $perDay) { days }
}''', {'noteID': noteId, 'perDay': perDay});
      _noteChanged(noteId);
      _cardsChanged();
      AppAnalytics.instance.noteCardsStarted(noteId, perDay: perDay);
      return [for (final d in ((data['startNoteCards'] as Map?)?['days'] as List? ?? const [])) (d as num).toInt()];
    } catch (error) {
      if (!error.toString().contains('Cannot query field')) rethrow;
    }
    // A server without the plan: only today's share goes in, the rest can be
    // added later.
    final keys = [for (final c in await noteCards(noteId)) if (!c.inBox) c.key].take(perDay).toList();
    if (keys.isEmpty) return const [];
    await setCardsInBox(noteId, keys: keys);
    return [keys.length];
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
  /// Ask only when [cardsFresh] says so: the box can hold 5000 cards.
  Future<List<ReviewItem>> reviewCards({String? noteId}) async {
    final ratedBefore = _rated();
    final data = await _q('query ReviewCards(\$noteID: ID) { reviewCards(noteID: \$noteID) { ${ReviewItem.fieldsV2} } }', {'noteID': noteId});
    if (noteId == null) {
      // Answers given while this was on its way aren't in it.
      final rated = {
        for (final e in _rated().entries)
          if (ratedBefore[e.key] != e.value) e.key: e.value
      };
      _cache.put('cards', data);
      _cache.put(_ratedKey, rated);
      _cache.put(_gapKey, {'gap': _boxGap()});
    }
    return _items(data['reviewCards']);
  }

  /// The whole box's cards as last fetched, with what changed here since.
  static List<ReviewItem>? cachedCards() {
    if (_cache.get('cards') == null) return null;
    final rated = _rated();
    return [for (final c in cachedCardsRead()) _now(c, rated)];
  }

  /// [cachedCards] read one by one, and without today's answers (see
  /// [cardNow]).
  static Iterable<ReviewItem> cachedCardsRead() => [
        for (final i in (_cache.get('cards')?['reviewCards'] as List? ?? const []))
          if (i is Map<String, dynamic>) i,
      ].map(ReviewItem.fromJson);

  /// The kept cards are what the server has: fetched today (what is due
  /// changes at midnight in Tehran) and at most [_cardsFor] ago. What the
  /// student does on this phone is put into them as it happens.
  static bool cardsFresh() {
    final at = _cache.fetchedAt('cards');
    if (at == null || !_cache.isFresh('cards', _cardsFor) || _tehranDay(at) != _tehranDay(DateTime.now())) return false;
    // The box summary, which the shelf keeps up to date, counts other cards
    // than before: some were added or removed on another device.
    final gap = _boxGap();
    return gap == null || gap == (_cache.get(_gapKey)?['gap'] ?? gap);
  }

  static const _gapKey = 'cardsGap';

  /// How many more cards the box summary counts than the kept ones; null
  /// while the summary is out of date.
  static int? _boxGap() {
    if (_cache.fetchedAt('box') == null) return null;
    final total = cachedBox()?.total;
    return total == null ? null : total - (_cache.get('cards')?['reviewCards'] as List? ?? const []).length;
  }

  static const _cardsFor = Duration(hours: 6);

  static String _tehranDay(DateTime t) => t.toUtc().add(const Duration(hours: 3, minutes: 30)).toIso8601String().substring(0, 10);

  /// Cards rated here since the box was fetched, with their new compartment.
  /// Kept apart, so a review doesn't write the whole box after every card.
  static const _ratedKey = 'rated';

  static Map<String, dynamic> _rated() => _cache.get(_ratedKey) ?? const {};

  /// [c], from the kept cards, as it is after today's answers.
  static ReviewItem cardNow(ReviewItem c) => _now(c, _rated());

  static ReviewItem _now(ReviewItem c, Map<String, dynamic> rated) => switch (rated[c.id]) {
        final int level => c.answered(level),
        _ => c,
      };

  /// The kept cards changed the way the server's just did.
  void _patchCards(List<Object?> Function(List<Object?> cards) change) {
    _cache.stale('box');
    _cache.patch('cards', (data) => {...data, 'reviewCards': change([...?data['reviewCards'] as List?])});
  }

  static bool _isFree(Object? c, String subject) => c is Map && c['source'] == 'FREE' && '${c['subject'] ?? ''}'.trim() == subject.trim();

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
    _patchCards((cards) => cards..add(data['createFreeCard']));
    AppAnalytics.instance.reviewItemToggled(source: 'free', added: true);
    return ReviewItem.fromJson(data['createFreeCard'] as Map<String, dynamic>);
  }

  /// Rewrites the student's copy of card [id]; [startOver] puts it back to the
  /// first compartment.
  Future<ReviewItem> editReviewCard(String id, CardDraft draft, {bool startOver = false}) async {
    final data = await _q(
        'mutation EditReviewCard(\$id: ID!, \$input: ReviewCardInput!, \$startOver: Boolean) { editReviewCard(id: \$id, input: \$input, startOver: \$startOver) { ${ReviewItem.fieldsV2} } }',
        {'id': id, 'input': draft.toJson(), 'startOver': startOver});
    _patchCards((cards) => [for (final c in cards) c is Map && c['id'] == id ? data['editReviewCard'] : c]);
    if (_rated().containsKey(id)) _cache.put(_ratedKey, {..._rated()}..remove(id));
    return ReviewItem.fromJson(data['editReviewCard'] as Map<String, dynamic>);
  }

  /// Takes cards out of the box; returns how many went.
  Future<int> deleteReviewCards(List<String> ids) async {
    final data = await _q(r'mutation DeleteReviewCards($ids: [ID!]!) { deleteReviewCards(ids: $ids) }', {'ids': ids});
    final gone = ids.toSet();
    _patchCards((cards) => cards..removeWhere((c) => c is Map && gone.contains(c['id'])));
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
    _patchCards((cards) => [for (final c in cards) _isFree(c, subject) ? {...c! as Map<String, dynamic>, 'subject': name.trim()} : c]);
    return (data['renameFreeDeck'] as num?)?.toInt() ?? 0;
  }

  /// Moves the student's own cards [ids] to the deck [subject] (made when it
  /// isn't there); returns how many moved.
  Future<int> moveFreeCards(List<String> ids, String subject) async {
    final data = await _q(r'mutation MoveFreeCards($ids: [ID!]!, $subject: String!) { moveFreeCards(ids: $ids, subject: $subject) }',
        {'ids': ids, 'subject': subject});
    final moved = ids.toSet();
    _patchCards((cards) => [
          for (final c in cards)
            if (c is Map<String, dynamic> && c['source'] == 'FREE' && moved.contains(c['id'])) {...c, 'subject': subject.trim()} else c
        ]);
    return (data['moveFreeCards'] as num?)?.toInt() ?? 0;
  }

  /// Takes a whole deck out of the box: a note's cards (the note stays), or
  /// the free cards of [deck]'s subject (gone). Returns how many went.
  Future<int> removeDeck(ReviewBoxNote deck) async {
    try {
      final data = await _q(r'mutation RemoveReviewDeck($noteID: ID, $subject: String) { removeReviewDeck(noteID: $noteID, subject: $subject) }',
          {'noteID': deck.free ? null : deck.noteId, 'subject': deck.free ? deck.subject : null});
      _patchCards((cards) => cards..removeWhere((c) => deck.free ? _isFree(c, deck.subject) : c is Map && c['noteID'] == deck.noteId));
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
    if (_cache.get('cards') != null) _cache.put(_ratedKey, {..._rated(), id: level});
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
    if (result.owned) {
      _noteChanged(noteId);
      _cardsChanged();
    }
    return result;
  }

  Future<NotePurchaseResult> purchaseStatus(String purchaseId) async {
    final data = await _q(r'query NotePurchase($id: ID!) { notePurchase(id: $id) { purchaseID status redirectURL owned } }', {'id': purchaseId});
    final result = NotePurchaseResult.fromJson(data['notePurchase'] as Map<String, dynamic>);
    // The note isn't named here: both bought lists are refetched.
    if (result.owned) {
      _cache.stale(_myKey(false));
      _cache.stale(_myKey(true));
      _cardsChanged();
    }
    return result;
  }
}

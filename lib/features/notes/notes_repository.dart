import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/notes/notes_models.dart';

/// The notes API. Uses rawRequest because lib/graphql/schema.graphql is
/// stale.
class NotesRepository {
  NotesRepository(this._graphql);

  final GraphQLRepository _graphql;

  Future<Map<String, dynamic>> _q(String query, [Map<String, dynamic> variables = const {}]) =>
      _graphql.rawRequest(query: query, variables: variables);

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

  Future<List<String>> subjects() async {
    final data = await _q('query NoteStoreSubjects { noteStoreSubjects }');
    return [for (final s in (data['noteStoreSubjects'] as List? ?? const [])) s as String];
  }

  /// Bought notes, or with [exams] the exam sets the student has (bought, or
  /// included with a bought note).
  Future<List<StoreNote>> myNotes({bool exams = false}) async {
    final data = await _q('query MyNotes { myNotes(kind: ${exams ? 'EXAM' : 'NOTE'}) { ${StoreNote.fields} } }');
    return [
      for (final n in (data['myNotes'] as List? ?? const []))
        if (n is Map<String, dynamic>) StoreNote.fromJson(n),
    ];
  }

  Future<NoteDetail> detail(String id) async {
    final data = await _q(NoteDetail.query, {'id': id});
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
    final data = await _q('''
mutation SubmitNoteTest(\$noteID: ID!, \$kind: NoteRunKind!, \$answers: [NoteAnswerInput!]!, \$seconds: Int!) {
  submitNoteTest(noteID: \$noteID, kind: \$kind, answers: \$answers, durationSeconds: \$seconds) {
    kind correct wrong skipped durationSeconds recapURL
    items { question { ${NoteQuestion.fields} } correct skipped choice correctChoice answerLabel correctLabel explanation solutionURL inBox }
  }
}''', {
      'noteID': noteId,
      'kind': kind.api,
      'seconds': seconds,
      'answers': [
        for (final e in answers.entries)
          if (!e.value.empty) {'key': e.key, 'choice': e.value.choice, 'text': e.value.text},
      ],
    });
    return NoteRunResult.fromJson(data['submitNoteTest'] as Map<String, dynamic>);
  }

  Future<void> skipPretest(String noteId) =>
      _q(r'mutation SkipNotePretest($id: ID!) { skipNotePretest(noteID: $id) }', {'id': noteId});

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
    return data['recordNotePracticeAnswer'] as bool? ?? false;
  }

  Future<void> markRead(String noteId, String sectionKey) => _q(
      r'mutation MarkNoteSectionRead($noteID: ID!, $key: String!) { markNoteSectionRead(noteID: $noteID, sectionKey: $key) }',
      {'noteID': noteId, 'key': sectionKey});

  Future<void> setInBox(String noteId, ReviewSource source, String key, bool inBox) => _q(r'''
mutation SetNoteReviewItem($noteID: ID!, $source: ReviewSource!, $key: String!, $inBox: Boolean!) {
  setNoteReviewItem(noteID: $noteID, source: $source, key: $key, inBox: $inBox)
}''', {'noteID': noteId, 'source': source == ReviewSource.card ? 'CARD' : 'QUESTION', 'key': key, 'inBox': inBox});

  Future<List<ReviewItem>> reviewQueue({String? noteId, int limit = 50}) async {
    final data = await _q('''
query ReviewQueue(\$noteID: ID, \$limit: Int) {
  reviewQueue(noteID: \$noteID, limit: \$limit) {
    dueCount
    items { ${ReviewItem.fields} }
  }
}''', {'noteID': noteId, 'limit': limit});
    final q = data['reviewQueue'] as Map<String, dynamic>? ?? const {};
    return [
      for (final i in (q['items'] as List? ?? const []))
        if (i is Map<String, dynamic>) ReviewItem.fromJson(i),
    ];
  }

  /// Returns the card's new compartment (1-5).
  Future<int> rate(String id, int rating) async {
    final data = await _q(r'mutation RateReviewItem($id: ID!, $rating: Int!) { rateReviewItem(id: $id, rating: $rating) { level dueCount } }',
        {'id': id, 'rating': rating});
    return ((data['rateReviewItem'] as Map<String, dynamic>?)?['level'] as num?)?.toInt() ?? 1;
  }

  Future<ReviewBox> box() async {
    final data = await _q('query ReviewBox { reviewBox { dueToday total levels streakDays reviewedToday forecast spread spreadDays notes { noteID title total due } } }');
    return ReviewBox.fromJson(data['reviewBox'] as Map<String, dynamic>? ?? const {});
  }

  Future<void> report(String noteId, String key, NoteReportReason reason, String comment) => _q(r'''
mutation ReportNoteQuestion($noteID: ID!, $key: String!, $reason: NoteReportReason!, $comment: String) {
  reportNoteQuestion(noteID: $noteID, key: $key, reason: $reason, comment: $comment)
}''', {'noteID': noteId, 'key': key, 'reason': reason.api, 'comment': comment});

  Future<NotePurchaseResult> purchase(String noteId, String idempotencyKey) async {
    final data = await _q(r'''
mutation PurchaseNote($noteID: ID!, $key: String!) {
  purchaseNote(noteID: $noteID, idempotencyKey: $key) { purchaseID status redirectURL owned }
}''', {'noteID': noteId, 'key': idempotencyKey});
    return NotePurchaseResult.fromJson(data['purchaseNote'] as Map<String, dynamic>);
  }

  Future<NotePurchaseResult> purchaseStatus(String purchaseId) async {
    final data = await _q(r'query NotePurchase($id: ID!) { notePurchase(id: $id) { purchaseID status redirectURL owned } }', {'id': purchaseId});
    return NotePurchaseResult.fromJson(data['notePurchase'] as Map<String, dynamic>);
  }
}

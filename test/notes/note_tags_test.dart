import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';

/// Tags and samples against servers of different ages.

class _Server implements GraphQLRepository {
  _Server({this.unknown = const []});

  /// Words this server has never heard of.
  final List<String> unknown;
  final queries = <String>[];
  Map<String, dynamic> variables = const {};

  @override
  Future<Map<String, dynamic>> rawRequest({required String query, Map<String, dynamic> variables = const {}, bool requiresAuth = true}) async {
    queries.add(query);
    this.variables = variables;
    for (final w in unknown) {
      if (query.contains(w)) throw Exception('Cannot query field "$w" on type "X".');
    }
    const note = {
      'id': 'n1',
      'title': 'x',
      'kind': 'EXAM',
      'tags': [
        {'kind': 'CHAPTER', 'title': 'فصل ۱'},
      ],
    };
    return {
      'noteDetail': {'note': note, 'sections': []},
      'myNotes': [note],
      'noteStore': [note],
      'noteStoreTags': [
        {'kind': 'GRADE', 'title': 'دوازدهم', 'count': 2},
        {'kind': 'SOMETHING_NEW', 'title': 'x', 'count': 1},
      ],
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('a new server gets the tags and samples in one ask', () async {
    final s = _Server();
    final d = await NotesRepository(s).detail('n1');
    expect(d.note.chapter, 'فصل ۱');
    expect(s.queries.single, allOf(contains('tags { kind title }'), contains('samples {'), contains('cardSamples {')));
    expect((await NotesRepository(s).myNotes(exams: true)).single.chapter, 'فصل ۱');
  });

  test('a server without tags is asked the old way', () async {
    final s = _Server(unknown: ['tags', 'samples', 'noteStoreTags']);
    final d = await NotesRepository(s).detail('n1');
    expect(d.samples, isEmpty);
    // First with the discount and the whole sample cards, then without them, then without tags.
    expect(s.queries.length, 4);
    expect(s.queries.last, NoteDetail.queryV3);
    s.queries.clear();
    await NotesRepository(s).myNotes();
    expect(s.queries.last, contains(StoreNote.fieldsV2));
    expect(await NotesRepository(s).storeTags(), isEmpty);
    // The store itself never mentions tags until some are picked.
    await NotesRepository(s).store();
    expect(s.queries.last, isNot(contains('tags')));
  });

  test('any other error is not swallowed', () {
    final s = _Server();
    expect(() => NotesRepository(_Broken(s)).detail('n1'), throwsException);
  });

  test('picked tags go along, unknown kinds are left out', () async {
    final s = _Server();
    final repo = NotesRepository(s);
    expect(await repo.storeTags(subject: 'فیزیک'), const [NoteTag(NoteTagKind.grade, 'دوازدهم')]);
    await repo.store(exams: true, tags: const [NoteTag(NoteTagKind.chapter, 'فصل ۱')]);
    expect(s.variables['tags'], [
      {'kind': 'CHAPTER', 'title': 'فصل ۱'},
    ]);
    expect(s.queries.last, allOf(contains(r'$tags: [NoteTagInput!]'), contains('kind: EXAM')));
  });
}

class _Broken extends _Server {
  _Broken(this.inner);
  final _Server inner;

  @override
  Future<Map<String, dynamic>> rawRequest({required String query, Map<String, dynamic> variables = const {}, bool requiresAuth = true}) async =>
      throw Exception('network');
}

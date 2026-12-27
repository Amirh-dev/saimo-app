import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:ferry/ferry.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:gql_exec/gql_exec.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/data/auth/token_storage.dart';
import 'package:simo_learn/data/graphql/graphql_console_logger.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/notes/backpack_search.dart';
import 'package:simo_learn/features/notes/notes_cache.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_notes.dart';

/// How much the backpack search asks of the server, with 200 own notes, 60
/// bought ones and 5000 cards.
class _Server extends GraphQLRepository {
  _Server(TokenStorage storage)
      : super(
          Client(link: Link.function((request, [forward]) => const Stream<Response>.empty())),
          tokenStorage: storage,
          logger: GraphQLConsoleLogger(endpoint: 'https://example.invalid/graphql'),
        );

  final asked = <String>[];
  int _now = 0;

  /// The most requests that were on their way together.
  int most = 0;
  bool offline = false;

  /// An own note that was deleted: asking for it is refused.
  String? gone;
  final updated = {for (var i = 0; i < 200; i++) 'o$i': 't0'};
  late List<Map<String, dynamic>> cards = [for (var i = 0; i < 5000; i++) card('c$i', 'دستهٔ ${i % 40}', 'پرسش $i')];

  static Map<String, dynamic> card(String id, String deck, String q, {bool due = true}) =>
      {'id': id, 'noteID': freeDeckId, 'source': 'FREE', 'subject': deck, 'front': q, 'back': 'پاسخ', 'due': due, 'level': 1};

  Map<String, dynamic> _own(String id, {bool blocks = false}) => {
        'id': id,
        'title': 'جزوهٔ $id',
        'updatedAt': updated[id],
        if (blocks)
          'blocksJSON': jsonEncode([
            {'id': 'b', 'type': 'p', 'text': 'متن داخل $id نسخهٔ ${updated[id]}'}
          ]),
      };

  @override
  Future<Map<String, dynamic>> rawRequest({required String query, Map<String, dynamic> variables = const {}, bool requiresAuth = true}) async {
    asked.add(RegExp(r'(query|mutation) (\w+)').firstMatch(query)!.group(2)!);
    most = max(most, ++_now);
    await Future<void>.delayed(const Duration(milliseconds: 1));
    _now--;
    if (offline) throw const SocketException('Failed host lookup');
    if (gone != null && variables.values.contains(gone)) throw const GraphQLRawException('note not found');
    switch (asked.last) {
      case _ when query.contains('query OwnNotes '):
        return {
          'ownNotes': [for (final id in updated.keys) _own(id)]
        };
      case _ when query.contains('query MyNotes '):
        return {
          'myNotes': [
            if (query.contains('NOTE'))
              for (var i = 0; i < 60; i++) {'id': 'b$i', 'code': 'N-$i', 'title': 'خریده $i', 'subject': 'زیست', 'owned': true, 'kind': 'NOTE'}
            else
              {'id': 'e', 'code': 'N-e', 'title': 'آزمون قلب', 'subject': 'زیست', 'owned': true, 'kind': 'EXAM'}
          ]
        };
      case _ when query.contains('query ReviewCards('):
        return {'reviewCards': [...cards]};
      case _ when query.contains('query SearchOwnNotes('):
        return {for (final (i, id) in variables.values.indexed) 'n$i': _own('$id', blocks: true)};
      case _ when query.contains('query OwnNote('):
        return {'ownNote': _own('${variables['id']}', blocks: true)};
      case _ when query.contains('query SearchSections('):
        return {
          for (final (i, id) in variables.values.indexed)
            'n$i': {
              'sections': [
                {'key': 's', 'title': 'درس $id', 'free': false, 'read': false, 'locked': false}
              ]
            }
        };
      case _ when query.contains('mutation CreateFreeCard('):
        cards = [...cards, card('new', 'دستهٔ نو', 'پرسش تازه')];
        return {'createFreeCard': cards.last};
      case _ when query.contains('mutation MoveFreeCards('):
        return {'moveFreeCards': 1};
      case _ when query.contains('mutation DeleteReviewCards('):
        return {'deleteReviewCards': 1};
      case _ when query.contains('mutation RateReviewItem('):
        return {
          'rateReviewItem': {'level': 3, 'dueCount': 0}
        };
      case _ when query.contains('query ReviewBox '):
        return {
          'reviewBox': {'dueToday': 0, 'total': cards.length, 'levels': [0, 0, 0, 0, 0], 'streakDays': 0, 'reviewedToday': 0, 'notes': <Object>[]}
        };
    }
    throw GraphQLRawException('unexpected ${asked.last}');
  }

  Map<String, int> take() {
    final out = <String, int>{};
    for (final a in asked) {
      out[a] = (out[a] ?? 0) + 1;
    }
    asked.clear();
    return out;
  }
}

void main() {
  late _Server server;
  final backpack = BackpackSearch.instance;
  NotesRepository repo() => NotesStore.instance.repository!;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    server = _Server(await TokenStorage.create());
    NotesStore.instance.clear();
    NotesCache.instance.reset();
    NotesStore.instance.attach(NotesRepository(server), own: OwnNotesRepository(server));
  });

  /// Opens the search, types, and closes it.
  Future<Map<String, int>> visit({bool type = true}) async {
    await backpack.open();
    if (type) await backpack.wantTexts();
    backpack.close();
    return server.take();
  }

  List<String> found(String q) => [for (final h in backpack.index.search(q)) h.doc.card?.id ?? h.doc.noteId];

  test('opening asks for the lists only; the texts come when searching, in few requests, one at a time', () async {
    expect(await visit(type: false), {'OwnNotes': 1, 'MyNotes': 2, 'ReviewCards': 1});
    // Names can be found already.
    expect(found('جزوهٔ o7'), contains('o7'));
    expect(found('آزمون قلب'), ['e']);
    server.most = 0;
    // 200 notes and 60 bought ones: 32 requests, where it was 260 together.
    expect(await visit(), {'SearchOwnNotes': 20, 'SearchSections': 12});
    expect(server.most, 1);
    expect(found('داخل o7 نسخهٔ'), contains('o7'));
    expect(found('درس b59'), ['b59']);
  });

  test('searching asks nothing, and neither does coming back', () async {
    await visit();
    for (final q in ['پرسش', 'جزوه', 'داخل', 'هیچ‌کجا']) {
      backpack.index.search(q);
    }
    expect(server.take(), isEmpty);
    for (var i = 0; i < 5; i++) {
      expect(await visit(), isEmpty);
    }
  });

  test('after a change only what changed is asked for', () async {
    await visit();
    server.updated['o3'] = 't1';
    NotesCache.instance.stale('ownNotes'); // as saving a note does
    expect(await visit(), {'OwnNotes': 1, 'SearchOwnNotes': 1});
    expect(found('داخل o3 نسخهٔ t1').first, 'o3');
  });

  test('making, moving, deleting and rating cards never fetches the box again', () async {
    await visit();
    await repo().createFreeCard(const CardDraft.basic(front: 'پرسش تازه', back: 'پاسخ', subject: 'دستهٔ نو'));
    await repo().moveFreeCards(['c1'], 'گردش خون');
    await repo().deleteReviewCards(['c2']);
    await repo().rate('c4', 3);
    server.take();
    expect(await visit(), isEmpty);
    expect(found('پرسش تازه'), ['new']);
    expect(found('پرسش 2'), isNot(contains('c2')));
    final cards = {for (final c in NotesRepository.cachedCards()!) c.id: c};
    expect(cards['c1']!.subject, 'گردش خون');
    // Answered today: only practice from now on, so it can't be graded twice.
    expect((cards['c4']!.due, cards['c4']!.level), (false, 3));
    final hit = backpack.index.search('پرسش 4').firstWhere((h) => h.doc.card?.id == 'c4').doc.card!;
    expect(NotesRepository.cardNow(hit).due, isFalse);
    expect(cards['c5']!.due, isTrue);
  });

  test('a card made on another device is noticed from the box summary', () async {
    await repo().box();
    await visit();
    expect(await visit(), isEmpty);
    server.cards = [...server.cards, _Server.card('web', 'وب', 'پرسش وب')];
    await repo().box(); // the shelf asks for this anyway
    server.take();
    expect(await visit(), {'ReviewCards': 1});
    expect(found('پرسش وب').first, 'web');
    expect(await visit(), isEmpty);
  });

  test('a refused request is retried note by note, just that one', () async {
    server.gone = 'o13';
    final asked = await visit();
    expect(asked['SearchOwnNotes'], 20);
    expect(asked['OwnNote'], 10);
    expect(found('داخل o14'), contains('o14'));
  });

  test('closing stops what was still loading; offline asks nothing more', () async {
    await visit(type: false);
    await backpack.open();
    final loading = backpack.wantTexts();
    await Future<void>.delayed(const Duration(milliseconds: 5));
    backpack.close();
    await loading;
    expect(server.take()['SearchOwnNotes'] ?? 0, lessThan(20));

    server.offline = true;
    await visit();
    expect(server.asked.length + server.take().length, lessThanOrEqualTo(1));
    expect(found('جزوهٔ o7'), contains('o7'));
  });

  test('a note edited while its text is on the way keeps the edit', () async {
    await visit(type: false);
    final own = NotesStore.instance.own!;
    final loading = own.loadMany(['o1', 'o2']);
    OwnNotesRepository.keepDraft(OwnNote(id: 'o1', title: 'جزوهٔ o1', blocks: [OwnBlock(id: 'b', type: OwnBlockType.p, text: 'نوشتهٔ تازه')]));
    await loading;
    expect(OwnNotesRepository.cached('o1')!.blocks.single.text, 'نوشتهٔ تازه');
    expect(OwnNotesRepository.hasDraft('o1'), isTrue);
    expect(OwnNotesRepository.cached('o2')!.blocks, isNotEmpty);
  });

  test('on disk the box has its own file, and everything comes back', () async {
    final dir = await Directory.systemTemp.createTemp('notes_cache');
    addTearDown(() => dir.delete(recursive: true));
    final cache = NotesCache.instance;
    await cache.openIn(dir);
    cache.put('cards', {'reviewCards': server.cards});
    cache.put('own:o1', {'id': 'o1'});
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    final box = File('${dir.path}/notes_cards_v1.json');
    expect(await box.exists(), isTrue);
    final written = await box.lastModified();
    cache.put('own:o1', {'id': 'o1', 'title': 'نو'});
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    expect(await box.lastModified(), written); // the big file isn't touched
    cache.reset();
    await cache.openIn(dir);
    expect(cache.get('own:o1')!['title'], 'نو');
    expect((cache.get('cards')!['reviewCards'] as List).length, 5000);
    await cache.clear();
    expect(dir.listSync(), isEmpty);
  });
}

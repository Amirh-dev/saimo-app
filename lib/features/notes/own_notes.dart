import 'package:simo_learn/features/notes/inline_media.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:simo_learn/data/graphql/graphql_endpoints.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/notes/note_media.dart';
import 'package:simo_learn/features/notes/notes_cache.dart';
import 'package:simo_learn/features/notes/notes_models.dart';

/// A note the student writes in «منابع»: blocks in the published-note look.
/// The server keeps the blocks as JSON (simo-backend internal/notes/own.go).

/// The block types, in the order the «بلاک تازه» sheet shows them.
enum OwnBlockType {
  h2('تیتر'),
  p('متن'),
  def('تعریف'),
  key('فرمول'),
  tip('نکته'),
  warn('دام تستی'),
  steps('مراحل'),
  ul('فهرست'),
  summary('خلاصه'),
  figure('عکس'),
  table('جدول'),
  compare('مقایسه'),
  voice('ویس'),
  test('تست');

  const OwnBlockType(this.label);

  final String label;

  static OwnBlockType parse(String? s) => values.firstWhere((t) => t.name == s, orElse: () => OwnBlockType.p);

  bool get hasItems => this == steps || this == ul || this == summary;
}

final _rand = Random();
const _idChars = 'abcdefghijkmnpqrstuvwxyz23456789';

/// Where an uploaded picture or recording of an own note is served.
String ownMediaUrl(String key) {
  final api = Uri.parse(GraphQLEndpoints.http);
  return '${api.scheme}://${api.authority}/notes/cover/$key';
}

/// A short random id for blocks and cards.
String newOwnId() => List.generate(10, (_) => _idChars[_rand.nextInt(_idChars.length)]).join();

/// Every block type can be added; voices and photos may also go inside the
/// text (inline_media.dart), but their own blocks stay (user, 10 Dec 2026).
extension OwnBlockTypeAdd on OwnBlockType {
  bool get addable => true;
}

class OwnCol {
  OwnCol({this.title = '', this.text = ''});

  String title;
  String text;

  Map<String, dynamic> toJson() => {'title': title, 'text': text};

  factory OwnCol.fromJson(Map<String, dynamic> j) => OwnCol(title: j['title'] as String? ?? '', text: j['text'] as String? ?? '');
}

/// A flashcard made from a block, with its faces ready to show.
class OwnCard {
  OwnCard({
    required this.id,
    required this.format,
    required this.kind,
    this.param = '',
    this.front = '',
    this.back = '',
    this.cloze = const [],
    this.masks = const [],
    this.image = '',
    this.ask = '',
    this.options = const [],
    this.correct,
    this.note = '',
    this.audio = '',
  });

  final String id;
  final String format;

  /// A test card: its options, the right one (0-based) and the worked answer.
  final List<String> options;
  final int? correct;
  final String note;

  /// A recording the back plays (a voice block's card).
  final String audio;

  /// The question in the student's own words: it stays on the card while
  /// the rest follows the block.
  final String ask;
  final String param;
  final ReviewKind kind;
  final String front;
  final String back;
  final List<ReviewClozePart> cloze;
  final List<ReviewMask> masks;
  final String image;

  /// What the student has to remember: the back, or the hidden words.
  String get answer {
    if (kind == ReviewKind.choice) {
      final c = correct;
      return c != null && c >= 0 && c < options.length ? options[c] : back;
    }
    if (kind == ReviewKind.cloze) return cloze.where((p) => p.blank).map((p) => p.text).join('، ');
    if (kind == ReviewKind.occlusion) return masks.where((m) => m.target).map((m) => m.label ?? '').join();
    return back;
  }

  /// The question side as one line (the flashcards tab shows only this).
  String get question {
    if (kind == ReviewKind.cloze) return cloze.map((p) => p.blank ? '…' : p.text).join();
    if (front.isNotEmpty) return front;
    return 'روی عکس';
  }

  OwnCard copyWith({String? id, String? param, String? front, String? ask, String? audio}) => OwnCard(
        id: id ?? this.id,
        format: format,
        kind: kind,
        param: param ?? this.param,
        front: front ?? this.front,
        back: back,
        cloze: cloze,
        masks: masks,
        image: image,
        ask: ask ?? this.ask,
        options: options,
        correct: correct,
        note: note,
        audio: audio ?? this.audio,
      );

  /// Only question-and-answer cards can be reworded.
  bool get canReword => kind == ReviewKind.basic && image.isEmpty;

  /// This card asking [question] instead; an empty one goes back to the
  /// made-up question on the next rebuild.
  OwnCard withAsk(String question) {
    final q = question.trim();
    if (!canReword) return this;
    return copyWith(front: q.isEmpty ? front : q, ask: q);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'format': format,
        if (param.isNotEmpty) 'param': param,
        'kind': kind.name,
        if (front.isNotEmpty) 'front': front,
        if (back.isNotEmpty) 'back': back,
        if (cloze.isNotEmpty)
          'cloze': [
            for (final p in cloze) {'text': p.text, 'blank': p.blank}
          ],
        if (masks.isNotEmpty)
          'masks': [
            for (final m in masks) {'x': m.x, 'y': m.y, 'w': m.w, 'h': m.h, if (m.label != null) 'label': m.label, 'target': m.target},
          ],
        if (image.isNotEmpty) 'image': image,
        if (ask.isNotEmpty) 'ask': ask,
        if (options.isNotEmpty) 'options': options,
        if (correct != null) 'answer': correct,
        if (note.isNotEmpty) 'note': note,
        if (audio.isNotEmpty) 'audio': audio,
      };

  factory OwnCard.fromJson(Map<String, dynamic> j) => OwnCard(
        id: j['id'] as String? ?? newOwnId(),
        format: j['format'] as String? ?? '',
        param: j['param'] as String? ?? '',
        kind: switch (j['kind']) {
          'cloze' => ReviewKind.cloze,
          'occlusion' => ReviewKind.occlusion,
          'choice' => ReviewKind.choice,
          _ => ReviewKind.basic,
        },
        front: j['front'] as String? ?? '',
        back: j['back'] as String? ?? '',
        cloze: [
          for (final p in (j['cloze'] as List? ?? const []))
            if (p is Map<String, dynamic>) ReviewClozePart(text: p['text'] as String? ?? '', blank: p['blank'] as bool? ?? false),
        ],
        masks: [
          for (final m in (j['masks'] as List? ?? const []))
            if (m is Map<String, dynamic>)
              ReviewMask(
                x: (m['x'] as num? ?? 0).toDouble(),
                y: (m['y'] as num? ?? 0).toDouble(),
                w: (m['w'] as num? ?? 0).toDouble(),
                h: (m['h'] as num? ?? 0).toDouble(),
                label: m['label'] as String?,
                target: m['target'] as bool? ?? false,
              ),
        ],
        image: j['image'] as String? ?? '',
        ask: j['ask'] as String? ?? '',
        options: [for (final o in (j['options'] as List? ?? const [])) '$o'],
        correct: (j['answer'] as num?)?.toInt(),
        note: j['note'] as String? ?? '',
        audio: j['audio'] as String? ?? '',
      );
}

/// One block. Mutable: the editor changes it in place and autosaves.
class OwnBlock {
  OwnBlock({
    String? id,
    required this.type,
    this.label = '',
    this.text = '',
    this.term = '',
    this.sub = '',
    List<String>? items,
    List<List<String>>? rows,
    List<OwnCol>? cols,
    this.image = '',
    this.imageUrl,
    this.audio = '',
    this.secs = 0,
    List<int>? wave,
    this.answer,
    List<OwnCard>? cards,
  })  : id = id ?? newOwnId(),
        items = items ?? [],
        rows = rows ?? [],
        cols = cols ?? [],
        wave = wave ?? [],
        cards = cards ?? [];

  final String id;
  OwnBlockType type;
  String label;
  String text;
  String term;
  String sub;
  List<String> items;
  List<List<String>> rows;
  List<OwnCol> cols;
  String image;

  /// The picture's address while editing (not saved: the server knows it).
  String? imageUrl;

  /// voice: the recording's key, its length in seconds and loudness bars
  /// (0-100) to draw.
  String audio;
  int secs;
  List<int> wave;

  /// test: [text] is the question, [items] the options, [answer] the right
  /// one (0-based), [sub] the worked answer and [label] the source.
  int? answer;
  List<OwnCard> cards;

  /// Where the picture is shown from: the address known since upload, or
  /// the one its key makes.
  String? get pictureUrl => imageUrl ?? (picture.isEmpty ? null : ownMediaUrl(picture));

  /// The picture cards are drawn on: a photo block's, else the first photo
  /// inside the block's text.
  String get picture {
    if (image.isNotEmpty) return image;
    for (final m in inlineMedia) {
      if (m is InlinePhoto) return m.key;
    }
    return '';
  }

  /// Every text the student typed in this block.
  Iterable<String> get texts sync* {
    yield text;
    yield term;
    yield sub;
    yield* items;
    for (final r in rows) {
      yield* r;
    }
    for (final c in cols) {
      yield c.title;
      yield c.text;
    }
  }

  /// The voices and photos inside the block's text.
  List<InlineMedia> get inlineMedia => [for (final t in texts) ...inlineMediaIn(t)];

  /// Nothing written yet: the block shows its example instead.
  bool get isEmpty => switch (type) {
        OwnBlockType.def => term.trim().isEmpty && text.trim().isEmpty,
        OwnBlockType.steps || OwnBlockType.ul || OwnBlockType.summary => items.every((i) => i.trim().isEmpty),
        OwnBlockType.figure => image.isEmpty,
        OwnBlockType.table => rows.every((r) => r.every((c) => c.trim().isEmpty)),
        OwnBlockType.compare => cols.every((c) => c.title.trim().isEmpty && c.text.trim().isEmpty),
        OwnBlockType.voice => audio.isEmpty,
        OwnBlockType.test => text.trim().isEmpty && items.every((i) => i.trim().isEmpty),
        _ => text.trim().isEmpty,
      };

  OwnBlock clone() => OwnBlock.fromJson(jsonDecode(jsonEncode(toJson())) as Map<String, dynamic>)..imageUrl = imageUrl;

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        if (label.isNotEmpty) 'label': label,
        if (text.isNotEmpty) 'text': text,
        if (term.isNotEmpty) 'term': term,
        if (sub.isNotEmpty) 'sub': sub,
        if (items.isNotEmpty) 'items': items,
        if (rows.isNotEmpty) 'rows': rows,
        if (cols.isNotEmpty) 'cols': [for (final c in cols) c.toJson()],
        if (image.isNotEmpty) 'image': image,
        if (audio.isNotEmpty) 'audio': audio,
        if (secs > 0) 'secs': secs,
        if (wave.isNotEmpty) 'wave': wave,
        if (answer != null) 'answer': answer,
        if (cards.isNotEmpty) 'cards': [for (final c in cards) c.toJson()],
      };

  factory OwnBlock.fromJson(Map<String, dynamic> j) => OwnBlock(
        id: j['id'] as String?,
        type: OwnBlockType.parse(j['type'] as String?),
        label: j['label'] as String? ?? '',
        text: j['text'] as String? ?? '',
        term: j['term'] as String? ?? '',
        sub: j['sub'] as String? ?? '',
        items: [for (final i in (j['items'] as List? ?? const [])) '$i'],
        rows: [
          for (final r in (j['rows'] as List? ?? const []))
            if (r is List) [for (final c in r) '$c'],
        ],
        cols: [
          for (final c in (j['cols'] as List? ?? const []))
            if (c is Map<String, dynamic>) OwnCol.fromJson(c),
        ],
        image: j['image'] as String? ?? '',
        audio: j['audio'] as String? ?? '',
        secs: (j['secs'] as num? ?? 0).toInt(),
        wave: [for (final v in (j['wave'] as List? ?? const [])) if (v is num) v.toInt()],
        answer: (j['answer'] as num?)?.toInt(),
        cards: [
          for (final c in (j['cards'] as List? ?? const []))
            if (c is Map<String, dynamic>) OwnCard.fromJson(c),
        ],
      );

  /// A fresh block of [type], ready for its example to show.
  factory OwnBlock.empty(OwnBlockType type) => switch (type) {
        OwnBlockType.steps || OwnBlockType.ul || OwnBlockType.summary => OwnBlock(type: type, items: ['', '']),
        OwnBlockType.table => OwnBlock(type: type, rows: [
            ['', ''],
            ['', ''],
          ]),
        OwnBlockType.compare => OwnBlock(type: type, cols: [OwnCol(), OwnCol()]),
        OwnBlockType.test => OwnBlock(type: type, items: ['', '', '', '']),
        _ => OwnBlock(type: type),
      };
}

class OwnNote {
  OwnNote({
    required this.id,
    required this.title,
    this.subject = '',
    this.cover = '',
    this.coverUrl,
    this.blockCount = 0,
    this.cardCount = 0,
    this.updatedAt = '',
    this.chapter = '',
    this.createdAt = '',
    this.chapterOrder = 0,
    List<OwnBlock>? blocks,
  }) : blocks = blocks ?? [];

  /// The server's last-saved time, as sent; tells whether a kept copy is
  /// still current.
  String updatedAt;

  final String id;
  String title;
  String subject;
  String cover;
  String? coverUrl;
  int blockCount;
  int cardCount;
  List<OwnBlock> blocks;

  /// The chapter the student typed; with [subject] it puts the note in a
  /// binder on the shelf. Empty: no chapter.
  String chapter;

  /// When it was made (ISO time; empty from an older server). A binder
  /// lists its topics in this order.
  final String createdAt;

  /// Where its chapter sits in the binder as the student arranged it (1 =
  /// first); 0 = never moved (or an older server): by when it was made.
  int chapterOrder;

  /// The cover to draw: the uploaded picture's address, or the preset key.
  String? get coverForView => coverUrl ?? (cover.isEmpty ? null : cover);

  int get cards => blocks.fold(0, (n, b) => n + b.cards.length);

  static const fields = 'id title subject cover coverURL blockCount cardCount updatedAt';

  /// With the chapter and the time it was made (servers since binders,
  /// Dec 2026).
  static const fieldsV3 = '$fields chapter createdAt';

  /// With the chapter's place in the binder (Dec 2026).
  static const fieldsV4 = '$fieldsV3 chapterOrder';

  factory OwnNote.fromJson(Map<String, dynamic> j) {
    final raw = j['blocksJSON'] as String? ?? '';
    final blocks = <OwnBlock>[];
    if (raw.isNotEmpty) {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        for (final b in decoded) {
          if (b is Map<String, dynamic>) blocks.add(OwnBlock.fromJson(b));
        }
      }
    }
    return OwnNote(
      id: j['id'] as String,
      title: j['title'] as String? ?? '',
      subject: j['subject'] as String? ?? '',
      cover: j['cover'] as String? ?? '',
      coverUrl: j['coverURL'] as String?,
      blockCount: (j['blockCount'] as num? ?? 0).toInt(),
      cardCount: (j['cardCount'] as num? ?? 0).toInt(),
      updatedAt: j['updatedAt'] as String? ?? '',
      chapter: j['chapter'] as String? ?? '',
      createdAt: j['createdAt'] as String? ?? '',
      chapterOrder: (j['chapterOrder'] as num? ?? 0).toInt(),
      blocks: blocks,
    );
  }

  String blocksJson() => jsonEncode([for (final b in blocks) b.toJson()]);

  /// The API's shape, with the blocks: what the cache keeps.
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subject': subject,
        'cover': cover,
        'coverURL': coverUrl,
        'blockCount': blocks.length,
        'cardCount': cards,
        'updatedAt': updatedAt,
        'chapter': chapter,
        'createdAt': createdAt,
        'chapterOrder': chapterOrder,
        'blocksJSON': blocksJson(),
      };
}

/// The own-notes API.
class OwnNotesRepository {
  OwnNotesRepository(this._graphql, {http.Client? client}) : _client = client ?? http.Client();

  final GraphQLRepository _graphql;
  final http.Client _client;

  Future<Map<String, dynamic>> _q(String query, [Map<String, dynamic> variables = const {}]) => _graphql.rawRequest(query: query, variables: variables);

  static NotesCache get _cache => NotesCache.instance;
  static const _listKey = 'ownNotes';

  /// The shelf's list as last fetched.
  static List<OwnNote>? cachedList() {
    final data = _cache.get(_listKey);
    if (data == null) return null;
    return [
      for (final n in (data['ownNotes'] as List? ?? const []))
        if (n is Map<String, dynamic>) OwnNote.fromJson(n),
    ];
  }

  static bool listFresh(Duration maxAge) => _cache.isFresh(_listKey, maxAge);

  /// The note with its blocks as last fetched or saved here.
  static OwnNote? cached(String id) {
    final data = _cache.get('own:$id');
    return data == null ? null : OwnNote.fromJson(data);
  }

  static void _keep(OwnNote note) {
    _cache.put('own:${note.id}', note.toJson());
    _setDraft(note.id, false);
  }

  static const _draftsKey = 'ownDrafts';

  static List<String> _drafts() => [for (final id in (_cache.get(_draftsKey)?['ids'] as List? ?? const [])) '$id'];

  static void _setDraft(String id, bool pending) {
    final ids = _drafts();
    if (ids.contains(id) == pending) return;
    pending ? ids.add(id) : ids.remove(id);
    _cache.put(_draftsKey, {'ids': ids});
  }

  /// Keeps a note changed on the phone that the server doesn't have yet
  /// (offline, or the save failed); it's sent with [syncDrafts].
  static void keepDraft(OwnNote note) {
    _cache.put('own:${note.id}', note.toJson());
    _setDraft(note.id, true);
  }

  /// Whether the kept copy of note [id] has changes the server lacks.
  static bool hasDraft(String id) => _drafts().contains(id);

  /// Sends the notes changed on the phone while saving failed.
  Future<void> syncDrafts({Set<String> skip = const {}}) async {
    for (final id in _drafts()) {
      if (skip.contains(id)) continue;
      final note = cached(id);
      if (note == null) {
        _setDraft(id, false);
        continue;
      }
      try {
        await save(note);
      } catch (_) {
        return;
      }
    }
  }

  /// Asks with the newest note fields, then with older sets on a server that
  /// doesn't know them yet.
  Future<Map<String, dynamic>> _withOlder(Future<Map<String, dynamic>> Function(String fields) ask) async {
    for (final f in const [OwnNote.fieldsV4, OwnNote.fieldsV3]) {
      try {
        return await ask(f);
      } on Object catch (e) {
        if (!_oldField(e)) rethrow;
      }
    }
    // A server from before binders (Dec 2026).
    return ask(OwnNote.fields);
  }

  Future<List<OwnNote>> list() async {
    Map<String, dynamic> data;
    data = await _withOlder((f) => _q('query OwnNotes { ownNotes { $f } }'));
    _cache.put(_listKey, data);
    return [
      for (final n in (data['ownNotes'] as List? ?? const []))
        if (n is Map<String, dynamic>) OwnNote.fromJson(n),
    ];
  }

  Future<OwnNote> open(String id) async {
    Map<String, dynamic> data;
    data = await _withOlder((f) => _q(r'query OwnNote($id: ID!) { ownNote(id: $id) { ' + f + r' blocksJSON } }', {'id': id}));
    final note = OwnNote.fromJson(data['ownNote'] as Map<String, dynamic>);
    _keep(note);
    return note;
  }

  /// Fetches several notes with their blocks in one request and keeps them.
  /// A note changed on the phone meanwhile stays as it is here.
  Future<void> loadMany(List<String> ids) async {
    final before = {for (final id in ids) id: _cache.get('own:$id')};
    final vars = [for (var i = 0; i < ids.length; i++) '\$i$i: ID!'].join(', ');
    final data = await _withOlder((f) => _q(
          'query SearchOwnNotes($vars) { ${[for (var i = 0; i < ids.length; i++) 'n$i: ownNote(id: \$i$i) { $f blocksJSON }'].join(' ')} }',
          {for (final (i, id) in ids.indexed) 'i$i': id},
        ));
    for (final (i, id) in ids.indexed) {
      final note = data['n$i'];
      if (note is! Map<String, dynamic> || hasDraft(id) || !identical(before[id], _cache.get('own:$id'))) continue;
      _cache.put('own:$id', OwnNote.fromJson(note).toJson(), slow: true);
    }
  }

  /// Where each card of a note stands in the box, by card id. Older servers
  /// don't have it: the flashcards tab then shows no filters.
  Future<Map<String, OwnCardState>> cardStates(String id) async {
    final data = await _q(r'query OwnCardStates($id: ID!) { ownCardStates(id: $id) { key level due hard } }', {'id': id});
    return {
      for (final m in (data['ownCardStates'] as List? ?? const []))
        if (m is Map<String, dynamic>) '${m['key']}': OwnCardState.fromJson(m),
    };
  }

  /// Asks cards [keys] of note [id] today (missed in its self-test) instead
  /// of on their later day; what they remember of their reviews stays.
  Future<void> reviewToday(String id, List<String> keys) async {
    await _q(r'mutation ReviewOwnCardsToday($id: ID!, $keys: [String!]!) { reviewOwnCardsToday(id: $id, keys: $keys) }', {'id': id, 'keys': keys});
    _cache.stale('box');
  }

  /// Starts a note; [chapter] groups it in its subject's binder (an older
  /// server drops it).
  Future<OwnNote> create({required String title, String subject = '', String chapter = '', String cover = '', List<OwnBlock> blocks = const []}) async {
    final vars = {
      'title': title,
      'subject': subject,
      'cover': cover,
      'blocks': jsonEncode([for (final b in blocks) b.toJson()])
    };
    Map<String, dynamic> data;
    try {
      data = await _q(
        r'mutation CreateOwnNote($title: String!, $subject: String, $cover: String, $blocks: String, $chapter: String) { createOwnNote(title: $title, subject: $subject, cover: $cover, blocksJSON: $blocks, chapter: $chapter) { ' +
            OwnNote.fieldsV3 +
            r' blocksJSON } }',
        {...vars, 'chapter': chapter},
      );
    } on Object catch (e) {
      if (!_oldField(e)) rethrow;
      data = await _q(
        r'mutation CreateOwnNote($title: String!, $subject: String, $cover: String, $blocks: String) { createOwnNote(title: $title, subject: $subject, cover: $cover, blocksJSON: $blocks) { ' +
            OwnNote.fields +
            r' blocksJSON } }',
        vars,
      );
    }
    final note = OwnNote.fromJson(data['createOwnNote'] as Map<String, dynamic>);
    _keep(note);
    _cache.stale(_listKey);
    return note;
  }

  /// The server doesn't know an argument yet (an older deploy).
  static bool _unknownArg(Object e) => e.toString().contains('Unknown argument');

  /// The server doesn't know a field or argument yet (an older deploy).
  static bool _oldField(Object e) => _unknownArg(e) || e.toString().contains('Cannot query field');

  /// Puts note [id] in the binder of [subject], under [chapter] (both the
  /// student's own words; empty = none). Throws [OwnNoteException] when the
  /// server is older than binders.
  Future<void> setPlace(String id, {required String subject, required String chapter}) async {
    try {
      await _q(
        r'mutation SetOwnNotePlace($id: ID!, $subject: String!, $chapter: String!) { setOwnNotePlace(id: $id, subject: $subject, chapter: $chapter) { id } }',
        {'id': id, 'subject': subject, 'chapter': chapter},
      );
    } on Object catch (e) {
      if (_oldField(e)) throw const OwnNoteException('old server');
      rethrow;
    }
    final kept = cached(id);
    if (kept != null) {
      kept
        ..subject = subject.trim()
        ..chapter = chapter.trim();
      _cache.put('own:$id', kept.toJson());
    }
    _cache.stale(_listKey);
  }

  /// Puts a binder's chapters in [order] (each chapter = its notes); the
  /// first gets 1. Throws [OwnNoteException] on a server older than this.
  Future<void> setChapterOrder(List<List<OwnNote>> order) async {
    final ids = <String>[], orders = <int>[];
    for (var i = 0; i < order.length; i++) {
      for (final n in order[i]) {
        ids.add(n.id);
        orders.add(i + 1);
      }
    }
    try {
      await _q(r'mutation SetOwnChapterOrders($ids: [ID!]!, $orders: [Int!]!) { setOwnChapterOrders(ids: $ids, orders: $orders) }', {'ids': ids, 'orders': orders});
    } on Object catch (e) {
      if (_oldField(e)) throw const OwnNoteException('old server');
      rethrow;
    }
    for (var i = 0; i < order.length; i++) {
      for (final n in order[i]) {
        n.chapterOrder = i + 1;
        final kept = cached(n.id);
        if (kept != null) {
          kept.chapterOrder = i + 1;
          _cache.put('own:${n.id}', kept.toJson());
        }
      }
    }
    _cache.stale(_listKey);
  }

  static String _sentState(OwnNote note) => jsonEncode([note.title, note.blocksJson()]);

  /// Saves the whole note. [reset] are cards whose answer changed and should
  /// start over in the box. Cards of deleted blocks stay in the box (they are
  /// copies); [unbox] are cards the student switched off, which leave it.
  Future<void> save(OwnNote note, {List<String> reset = const [], List<String> unbox = const []}) async {
    final sent = _sentState(note);
    final vars = {'id': note.id, 'title': note.title, 'subject': note.subject, 'cover': note.cover, 'blocks': note.blocksJson(), 'reset': reset};
    Map<String, dynamic> data;
    try {
      data = await _q(
        r'mutation SaveOwnNote($id: ID!, $title: String!, $subject: String, $cover: String, $blocks: String!, $reset: [String!], $unbox: [String!]) { saveOwnNote(id: $id, title: $title, subject: $subject, cover: $cover, blocksJSON: $blocks, resetCards: $reset, keepCards: true, unboxCards: $unbox) { id updatedAt } }',
        {...vars, 'unbox': unbox},
      );
    } on Object catch (e) {
      if (!_unknownArg(e)) rethrow;
      // A server from before card copies (Dec 2026).
      data = await _q(
        r'mutation SaveOwnNote($id: ID!, $title: String!, $subject: String, $cover: String, $blocks: String!, $reset: [String!]) { saveOwnNote(id: $id, title: $title, subject: $subject, cover: $cover, blocksJSON: $blocks, resetCards: $reset) { id updatedAt } }',
        vars,
      );
    }
    final updated = (data['saveOwnNote'] as Map<String, dynamic>?)?['updatedAt'] as String?;
    if (updated != null) note.updatedAt = updated;
    // Changed again while this was on its way: still a draft.
    _sentState(note) == sent ? _keep(note) : keepDraft(note);
    _cache.stale(_listKey);
    _cache.stale('box');
  }

  /// «بذار تو جزوه خودم»: copies a bought note's block (the one carrying
  /// card [cardKey]) to the end of own note [into], or a new one.
  Future<OwnNote> copyFrom({required String noteId, required String cardKey, String? into, bool withCard = true}) async {
    final data = await _q(
      r'mutation CopyToOwnNote($note: ID!, $card: String!, $into: ID, $withCard: Boolean!) { copyToOwnNote(noteID: $note, cardKey: $card, ownNoteID: $into, withCard: $withCard) { ' +
          OwnNote.fields +
          r' } }',
      {'note': noteId, 'card': cardKey, 'into': into, 'withCard': withCard},
    );
    final note = OwnNote.fromJson(data['copyToOwnNote'] as Map<String, dynamic>);
    // Its blocks aren't in this answer: open it fresh next time.
    _cache.remove('own:${note.id}');
    _cache.stale(_listKey);
    _cache.stale('box');
    return note;
  }

  /// Deletes the note; its cards stay in the box under its name.
  Future<void> delete(String id) async {
    try {
      await _q(r'mutation DeleteOwnNote($id: ID!) { deleteOwnNote(id: $id, keepCards: true) }', {'id': id});
    } on Object catch (e) {
      if (!_unknownArg(e)) rethrow;
      await _q(r'mutation DeleteOwnNote($id: ID!) { deleteOwnNote(id: $id) }', {'id': id});
    }
    _cache.remove('own:$id');
    _cache.stale(_listKey);
    _cache.stale('box');
  }

  /// Uploads a picture (a picture block, a picture card or a cover) and
  /// returns its key and address.
  Future<({String key, String url})> uploadImage(Uint8List bytes) async {
    // Small and JPEG before it goes (see note_media.dart).
    try {
      bytes = await prepareNoteImage(bytes);
    } on NoteImageException catch (e) {
      throw OwnNoteException(e.message);
    }
    return _upload('/uploads/notes/own/image', bytes, 'note.jpg', tooBig: 'این عکس خیلی بزرگه. یه عکس دیگه امتحان کن.', failed: 'عکس ذخیره نشد. دوباره امتحان کن.');
  }

  /// A voice block's recording ([fileName] tells its kind: voice.m4a, .webm
  /// or .wav).
  Future<({String key, String url})> uploadAudio(Uint8List bytes, String fileName) =>
      _upload('/uploads/notes/own/audio', bytes, fileName, tooBig: 'این ویس خیلی بزرگه.', failed: 'ویس ذخیره نشد. دوباره امتحان کن.');

  Future<({String key, String url})> _upload(String path, Uint8List bytes, String fileName, {required String tooBig, required String failed}) async {
    final endpoint = Uri.parse(GraphQLEndpoints.http).replace(path: path);
    for (var attempt = 0; attempt < 2; attempt++) {
      final token = await _graphql.ensureValidAccessToken(forceRefresh: attempt > 0);
      if (token == null || token.isEmpty) throw const OwnNoteException('لطفاً دوباره وارد حسابت شو.');
      final request = http.MultipartRequest('POST', endpoint)
        ..headers['Authorization'] = 'Bearer $token'
        ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: fileName));
      final http.Response response;
      try {
        response = await http.Response.fromStream(await _client.send(request).timeout(const Duration(seconds: 60)));
      } on TimeoutException {
        throw const OwnNoteException('بارگذاری خیلی طول کشید. دوباره امتحان کن.');
      } on http.ClientException {
        throw const OwnNoteException('اینترنتت رو چک کن و دوباره امتحان کن.');
      }
      if (response.statusCode == 401 && attempt == 0) continue;
      Object? body;
      try {
        body = jsonDecode(utf8.decode(response.bodyBytes));
      } catch (_) {}
      final data = body is Map ? body['data'] : null;
      if (response.statusCode == 200 && data is Map && data['key'] is String) {
        return (key: data['key'] as String, url: data['url'] as String? ?? '');
      }
      throw OwnNoteException(response.statusCode == 413 ? tooBig : failed);
    }
    throw const OwnNoteException('لطفاً دوباره وارد حسابت شو.');
  }
}

/// One card's place in the box: compartment 1-5, asked today, and forgotten
/// lately.
class OwnCardState {
  const OwnCardState({this.level = 1, this.due = false, this.hard = false});

  final int level;
  final bool due;
  final bool hard;

  factory OwnCardState.fromJson(Map<String, dynamic> j) =>
      OwnCardState(level: (j['level'] as num?)?.toInt() ?? 1, due: j['due'] == true, hard: j['hard'] == true);
}

class OwnNoteException implements Exception {
  const OwnNoteException(this.message);

  final String message;

  @override
  String toString() => message;
}

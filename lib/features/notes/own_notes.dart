import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:simo_learn/data/graphql/graphql_endpoints.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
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
  compare('مقایسه');

  const OwnBlockType(this.label);

  final String label;

  static OwnBlockType parse(String? s) => values.firstWhere((t) => t.name == s, orElse: () => OwnBlockType.p);

  bool get hasItems => this == steps || this == ul || this == summary;
}

final _rand = Random();
const _idChars = 'abcdefghijkmnpqrstuvwxyz23456789';

/// A short random id for blocks and cards.
String newOwnId() => List.generate(10, (_) => _idChars[_rand.nextInt(_idChars.length)]).join();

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
  });

  final String id;
  final String format;
  final String param;
  final ReviewKind kind;
  final String front;
  final String back;
  final List<ReviewClozePart> cloze;
  final List<ReviewMask> masks;
  final String image;

  /// What the student has to remember: the back, or the hidden words.
  String get answer {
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

  OwnCard copyWith({String? id}) =>
      OwnCard(id: id ?? this.id, format: format, kind: kind, param: param, front: front, back: back, cloze: cloze, masks: masks, image: image);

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
      };

  factory OwnCard.fromJson(Map<String, dynamic> j) => OwnCard(
        id: j['id'] as String? ?? newOwnId(),
        format: j['format'] as String? ?? '',
        param: j['param'] as String? ?? '',
        kind: switch (j['kind']) {
          'cloze' => ReviewKind.cloze,
          'occlusion' => ReviewKind.occlusion,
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
    List<OwnCard>? cards,
  })  : id = id ?? newOwnId(),
        items = items ?? [],
        rows = rows ?? [],
        cols = cols ?? [],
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
  List<OwnCard> cards;

  /// Nothing written yet: the block shows its example instead.
  bool get isEmpty => switch (type) {
        OwnBlockType.def => term.trim().isEmpty && text.trim().isEmpty,
        OwnBlockType.steps || OwnBlockType.ul || OwnBlockType.summary => items.every((i) => i.trim().isEmpty),
        OwnBlockType.figure => image.isEmpty,
        OwnBlockType.table => rows.every((r) => r.every((c) => c.trim().isEmpty)),
        OwnBlockType.compare => cols.every((c) => c.title.trim().isEmpty && c.text.trim().isEmpty),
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

  /// The cover to draw: the uploaded picture's address, or the preset key.
  String? get coverForView => coverUrl ?? (cover.isEmpty ? null : cover);

  int get cards => blocks.fold(0, (n, b) => n + b.cards.length);

  static const fields = 'id title subject cover coverURL blockCount cardCount updatedAt';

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

  static void _keep(OwnNote note) => _cache.put('own:${note.id}', note.toJson());

  Future<List<OwnNote>> list() async {
    final data = await _q('query OwnNotes { ownNotes { ${OwnNote.fields} } }');
    _cache.put(_listKey, data);
    return [
      for (final n in (data['ownNotes'] as List? ?? const []))
        if (n is Map<String, dynamic>) OwnNote.fromJson(n),
    ];
  }

  Future<OwnNote> open(String id) async {
    final data = await _q(r'query OwnNote($id: ID!) { ownNote(id: $id) { ' + OwnNote.fields + r' blocksJSON } }', {'id': id});
    final note = OwnNote.fromJson(data['ownNote'] as Map<String, dynamic>);
    _keep(note);
    return note;
  }

  Future<OwnNote> create({required String title, String subject = '', String cover = '', List<OwnBlock> blocks = const []}) async {
    final data = await _q(
      r'mutation CreateOwnNote($title: String!, $subject: String, $cover: String, $blocks: String) { createOwnNote(title: $title, subject: $subject, cover: $cover, blocksJSON: $blocks) { ' +
          OwnNote.fields +
          r' blocksJSON } }',
      {
        'title': title,
        'subject': subject,
        'cover': cover,
        'blocks': jsonEncode([for (final b in blocks) b.toJson()])
      },
    );
    final note = OwnNote.fromJson(data['createOwnNote'] as Map<String, dynamic>);
    _keep(note);
    _cache.stale(_listKey);
    return note;
  }

  /// Saves the whole note. [reset] are cards whose answer changed and should
  /// start over in the box.
  Future<void> save(OwnNote note, {List<String> reset = const []}) async {
    final data = await _q(
      r'mutation SaveOwnNote($id: ID!, $title: String!, $subject: String, $cover: String, $blocks: String!, $reset: [String!]) { saveOwnNote(id: $id, title: $title, subject: $subject, cover: $cover, blocksJSON: $blocks, resetCards: $reset) { id updatedAt } }',
      {'id': note.id, 'title': note.title, 'subject': note.subject, 'cover': note.cover, 'blocks': note.blocksJson(), 'reset': reset},
    );
    final updated = (data['saveOwnNote'] as Map<String, dynamic>?)?['updatedAt'] as String?;
    if (updated != null) note.updatedAt = updated;
    _keep(note);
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

  Future<void> delete(String id) async {
    await _q(r'mutation DeleteOwnNote($id: ID!) { deleteOwnNote(id: $id) }', {'id': id});
    _cache.remove('own:$id');
    _cache.stale(_listKey);
    _cache.stale('box');
  }

  /// Uploads a picture (a picture block, a picture card or a cover) and
  /// returns its key and address.
  Future<({String key, String url})> uploadImage(Uint8List bytes) async {
    final endpoint = Uri.parse(GraphQLEndpoints.http).replace(path: '/uploads/notes/own/image');
    for (var attempt = 0; attempt < 2; attempt++) {
      final token = await _graphql.ensureValidAccessToken(forceRefresh: attempt > 0);
      if (token == null || token.isEmpty) throw const OwnNoteException('لطفاً دوباره وارد حسابت شو.');
      final request = http.MultipartRequest('POST', endpoint)
        ..headers['Authorization'] = 'Bearer $token'
        ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: 'note.jpg'));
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
      throw OwnNoteException(response.statusCode == 413 ? 'عکس بیشتر از ۶ مگابایته.' : 'عکس ذخیره نشد. دوباره امتحان کن.');
    }
    throw const OwnNoteException('لطفاً دوباره وارد حسابت شو.');
  }
}

class OwnNoteException implements Exception {
  const OwnNoteException(this.message);

  final String message;

  @override
  String toString() => message;
}

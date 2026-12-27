import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/own_card_formats.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/widgets/math_text.dart';

/// One search over the backpack: the student's own notes (every block), the
/// bought notes (their titles and sections), the decks and every flashcard in
/// the box. Plain text matching on the phone, no AI and no request per search:
/// [SearchIndex] reads every text once, so a search only looks words up.

enum SearchKind { own, bought, deck, card }

/// Something that can be found.
class SearchDoc {
  const SearchDoc({
    required this.kind,
    required this.noteId,
    required this.source,
    required this.text,
    this.blockId,
    this.sectionKey,
    this.card,
    this.deck,
    this.heading = false,
    this.head,
  });

  final SearchKind kind;
  final String noteId;

  /// Where it is, shown above the match: «جزوه، بخش».
  final String source;
  final String text;

  /// An own note's block (null: the note's title).
  final String? blockId;

  /// A bought note's section (null: the note's title).
  final String? sectionKey;
  final ReviewItem? card;

  /// A deck, found by its name.
  final ReviewBoxNote? deck;

  /// A heading inside a note, or a bought note's section title.
  final bool heading;

  /// How much of [text] is its beginning that counts more (a card's
  /// question); null: all of it.
  final int? head;

  /// The name of a note, an exam or a deck.
  bool get title => blockId == null && sectionKey == null && card == null;
}

class SearchHit {
  SearchHit({required this.doc, required this.score, required String query, required bool loose})
      : _query = query,
        _loose = loose;

  final SearchDoc doc;

  /// Smaller is better (see [SearchIndex.search]).
  final int score;
  final String _query;
  final bool _loose;

  // Cut only for the hits that are shown.
  late final _cut = _snip(doc, searchMatch(doc.text, _query, loose: _loose)?.marks ?? const []);

  /// A piece of the text around the match, and where the matches are in it.
  String get snippet => _cut.$1;
  List<(int, int)> get marks => _cut.$2;

  int get start => marks.first.$1;
  int get end => marks.first.$2;
}

const _same = {
  'ي': 'ی',
  'ى': 'ی',
  'ئ': 'ی',
  'ك': 'ک',
  'ة': 'ه',
  'ۀ': 'ه',
  'أ': 'ا',
  'إ': 'ا',
  'آ': 'ا',
  'ٱ': 'ا',
  'ؤ': 'و',
};

bool _dropped(int c) =>
    c == 0x200C || c == 0x200D || c == 0x200F || c == 0x200E || c == 0x0640 || (c >= 0x064B && c <= 0x065F) || c == 0x0670;

final _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// What each UTF-16 unit becomes, worked out the first time it is seen:
/// the unit it compares as, plus [_isLetter]; [_isDropped] for none.
final _units = Uint32List(0x10000);
const _isLetter = 1 << 16, _isDropped = 1 << 17, _known = 1 << 18;

int _unit(int c) {
  final u = _units[c];
  return u != 0 ? u : _units[c] = _workOut(c);
}

int _workOut(int c) {
  if (_dropped(c)) return _known | _isDropped;
  var to = c;
  if (c >= 0x06F0 && c <= 0x06F9) {
    to = 0x30 + c - 0x06F0;
  } else if (c >= 0x0660 && c <= 0x0669) {
    to = 0x30 + c - 0x0660;
  } else if (c < 0xD800 || c > 0xDFFF) {
    final ch = String.fromCharCode(c);
    final low = _same[ch] ?? ch.toLowerCase();
    if (low.length == 1) to = low.codeUnitAt(0);
  }
  return _known | to | (_letterOrDigit.hasMatch(String.fromCharCode(to)) ? _isLetter : 0);
}

/// [s] made comparable (Arabic letters, half-spaces, harakat, digits, case),
/// with each kept character's place in [s].
({String text, List<int> at}) searchNormal(String s) {
  final at = <int>[];
  return (text: _normal(s, at), at: at);
}

String _normal(String s, [List<int>? at]) {
  final out = Uint16List(s.length);
  var n = 0;
  for (var i = 0; i < s.length; i++) {
    final u = _unit(s.codeUnitAt(i));
    if (u & _isDropped != 0) continue;
    out[n++] = u & 0xFFFF;
    at?.add(i);
  }
  return String.fromCharCodes(out, 0, n);
}

/// Calls [word] with the start and end of each word in [normal].
void _eachWord(String normal, void Function(int from, int to) word) {
  var from = -1;
  for (var i = 0; i < normal.length;) {
    final c = normal.codeUnitAt(i);
    var size = 1;
    bool letter;
    if (c >= 0xD800 && c <= 0xDBFF && i + 1 < normal.length) {
      // Two units: an emoji, or a letter such as «𝑥».
      size = 2;
      letter = _letterOrDigit.hasMatch(normal.substring(i, i + 2));
    } else {
      letter = _unit(c) & _isLetter != 0;
    }
    if (letter) {
      if (from < 0) from = i;
    } else if (from >= 0) {
      word(from, i);
      from = -1;
    }
    i += size;
  }
  if (from >= 0) word(from, normal.length);
}

/// The words of a text, normalized, with their places in it. A half-space
/// doesn't split a word («گویچه‌های» is one), as in [searchNormal].
class _Word {
  const _Word(this.text, this.from, this.to);
  final String text;
  final int from;
  final int to;
}

List<_Word> _wordsIn(({String text, List<int> at}) n) {
  final out = <_Word>[];
  _eachWord(n.text, (from, to) => out.add(_Word(n.text.substring(from, to), n.at[from], n.at[to - 1] + 1)));
  return out;
}

/// The normalized words of [text].
List<String> searchWords(String text) => _split(_normal(text));

List<String> _split(String normal) {
  final out = <String>[];
  _eachWord(normal, (from, to) => out.add(normal.substring(from, to)));
  return out;
}

/// Words that say nothing about what a text is about.
const searchFiller = {
  'و', 'در', 'به', 'از', 'که', 'را', 'رو', 'با', 'یا', 'تا', 'هر', 'این', 'ان', 'است', 'یک', 'یه', 'برای', 'بر', 'ها', 'های', //
  'چه', 'چی', 'چیه', 'چیست', 'یعنی', 'کدام', 'کدوم', 'کجا', 'چرا', 'چند', 'چگونه', 'می', 'شود', 'میشود', 'میشه', 'دارد', 'نام', 'هم', 'ایا',
};

const _endings = ['هایی', 'هایش', 'های', 'ها', 'ترین', 'تر', 'ات', 'ان', 'ی'];

/// [word] without a plural or comparative ending: «گویچههای» → «گویچه».
/// Short words stay whole.
String searchStem(String word) {
  for (final e in _endings) {
    if (word.endsWith(e) && word.length - e.length >= 3) return word.substring(0, word.length - e.length);
  }
  return word;
}

/// How well the query word [q] fits [w]: 0 the same, 1 its beginning, 2 with
/// another ending, 3 somewhere inside; null when it doesn't.
int? _fit(String q, String w, {String? qStem, String? wStem}) {
  if (q == w) return 0;
  // One letter («v» in «سرعت v») only as a word of its own.
  if (q.length < 2) return null;
  if (w.startsWith(q)) return 1;
  final stem = qStem ?? searchStem(q);
  if (stem.length >= 3 && stem != q && (w == stem || (wStem ?? searchStem(w)) == stem)) return 2;
  return w.contains(q) ? 3 : null;
}

/// One letter wrong, missing, extra or swapped.
bool _nearly(String a, String b) {
  if ((a.length - b.length).abs() > 1) return false;
  var i = 0;
  while (i < a.length && i < b.length && a[i] == b[i]) {
    i++;
  }
  if (a.length == b.length) {
    if (a.substring(math.min(i + 1, a.length)) == b.substring(math.min(i + 1, b.length))) return true;
    return i + 1 < a.length && a[i] == b[i + 1] && a[i + 1] == b[i] && a.substring(i + 2) == b.substring(i + 2);
  }
  return a.length > b.length ? a.substring(i + 1) == b.substring(i) : a.substring(i) == b.substring(i + 1);
}

String _phrase(String query) => _normal(query.trim()).replaceAll(RegExp(r'\s+'), ' ');

/// The words of [phrase] a text must have.
List<String> _needed(String phrase) {
  final all = _split(phrase);
  final asked = [for (final w in all) if (!searchFiller.contains(w)) w];
  return asked.isEmpty ? all : asked;
}

/// The [length] units at [at] don't cut a word in [normal].
bool _wholeAt(String normal, int at, int length) =>
    (at == 0 || _unit(normal.codeUnitAt(at - 1)) & _isLetter == 0) &&
    (at + length >= normal.length || _unit(normal.codeUnitAt(at + length)) & _isLetter == 0);

/// Where [query] is in [text]: every word of it, in any order and with any
/// ending. Null when a word is missing. [loose] forgives one wrong letter.
({List<(int, int)> marks, int score})? searchMatch(String text, String query, {bool loose = false}) {
  final n = searchNormal(text);
  final phrase = _phrase(query);
  if (phrase.isEmpty) return null;
  final hit = n.text.indexOf(phrase);
  if (hit >= 0) {
    return (marks: [(n.at[hit], n.at[hit + phrase.length - 1] + 1)], score: _wholeAt(n.text, hit, phrase.length) ? 0 : 1);
  }
  final need = _needed(phrase);
  if (need.isEmpty) return null;
  final words = _wordsIn(n);
  final marks = <(int, int)>{};
  var worst = 0;
  for (final q in need) {
    int? best;
    final at = <(int, int)>[];
    for (final w in words) {
      final f = _fit(q, w.text) ?? (loose && q.length >= 4 && (_nearly(q, w.text) || _nearly(searchStem(q), searchStem(w.text))) ? 5 : null);
      if (f == null || (best != null && f > best)) continue;
      if (best == null || f < best) at.clear();
      best = f;
      at.add((w.from, w.to));
    }
    if (best == null) {
      // «میشود» for «می شود», «همجهت» for «هم جهت»: two words written as one.
      for (var i = 0; i + 1 < words.length; i++) {
        if (words[i].text + words[i + 1].text == q) {
          best = 4;
          at.add((words[i].from, words[i + 1].to));
        }
      }
    }
    if (best == null) return null;
    marks.addAll(at);
    worst = math.max(worst, best);
  }
  return (marks: _joined(marks.toList(), text), score: 2 + worst);
}

/// Every place in [text] a word of [query] is, for marking: [searchMatch]
/// when all of them are there, else the ones that are (a card's question and
/// answer are marked apart).
List<(int, int)> searchMarks(String text, String query) {
  if (query.trim().isEmpty) return const [];
  for (final loose in [false, true]) {
    final whole = searchMatch(text, query, loose: loose);
    if (whole != null) return whole.marks;
    final marks = <(int, int)>{
      for (final w in searchWords(query))
        if (w.length > 1 && !searchFiller.contains(w)) ...?searchMatch(text, w, loose: loose)?.marks
    };
    if (marks.isNotEmpty) return _joined(marks.toList(), text);
  }
  return const [];
}

/// The places in order, neighbours with only a space between as one.
List<(int, int)> _joined(List<(int, int)> marks, String text) {
  marks.sort((a, b) => a.$1.compareTo(b.$1));
  final out = <(int, int)>[];
  for (final m in marks) {
    if (out.isNotEmpty && (m.$1 <= out.last.$2 || text.substring(out.last.$2, m.$1).trim().isEmpty)) {
      out.last = (out.last.$1, math.max(out.last.$2, m.$2));
    } else {
      out.add(m);
    }
  }
  return out;
}

/// Everything that can be found, read once: each text is kept as the numbers
/// of its words, so a search compares the query with every *different* word
/// once and then only walks numbers. Texts come in groups ([put]), and a group
/// is replaced or dropped without reading the others again.
class SearchIndex {
  final _groups = <String, _Group>{};
  final _ids = <String, int>{};
  final _words = <String>[];
  final _stems = <String>[];

  /// How many texts there are.
  int get length => _groups.values.fold(0, (n, g) => n + g.docs.length);
  Iterable<String> get keys => _groups.keys;

  // Time spent reading since the last pause, over all groups.
  final _slice = Stopwatch()..start();

  /// Reads [docs] as group [key], in place of the last one, in slices of a few
  /// milliseconds with room for a frame between them.
  Future<void> put(String key, Iterable<SearchDoc> docs) async {
    final g = _Group();
    for (final d in docs) {
      _read(g, d);
      if (_slice.elapsedMilliseconds < 6) continue;
      await Future<void>.delayed(Duration.zero);
      _slice.reset();
    }
    _groups[key] = g;
  }

  /// [put] in one go, for a small group.
  void putNow(String key, Iterable<SearchDoc> docs) {
    final g = _Group();
    for (final d in docs) {
      _read(g, d);
    }
    _groups[key] = g;
  }

  void remove(String key) => _groups.remove(key);

  void clear() {
    _groups.clear();
    _ids.clear();
    _words.clear();
    _stems.clear();
  }

  void _read(_Group g, SearchDoc d) {
    final text = _normal(d.text);
    final headEnd = d.head == null ? text.length : _normal(d.text.substring(0, d.head)).length;
    final words = <int>[];
    var head = 0;
    _eachWord(text, (from, to) {
      final w = text.substring(from, to);
      words.add(_ids[w] ??= _learn(w));
      if (to <= headEnd) head = words.length;
    });
    g.docs.add(d);
    g.texts.add(text);
    g.words.add(Uint32List.fromList(words));
    g.heads.add(head);
  }

  int _learn(String w) {
    _words.add(w);
    _stems.add(searchStem(w));
    return _words.length - 1;
  }

  /// The hits for [query], best first. The names of notes, exams and decks
  /// come before anything else, then headings, then a card's question and a
  /// note's text, then a card's answer. In each: the words as typed, then the
  /// words apart or with other endings; then own notes, bought ones, decks and
  /// cards in the order they were put. Only when nothing fits, words with one
  /// wrong letter.
  List<SearchHit> search(String query) {
    final phrase = _phrase(query);
    if (phrase.length < 2) return const [];
    final need = _needed(phrase);
    for (final loose in [false, true]) {
      final hits = _pass(query, phrase, need, loose);
      if (hits.isNotEmpty) return hits;
    }
    return const [];
  }

  static const _none = 255;

  List<SearchHit> _pass(String query, String phrase, List<String> need, bool loose) {
    final fits = [for (final q in need) _fits(q, loose)];
    final pairs = [for (final q in need) _pairs(q)];
    // Nothing long enough to look up by («x», «=»): the phrase itself.
    final all = need.every((q) => q.length < 2);
    if (!all) {
      for (var i = 0; i < need.length; i++) {
        if (need[i].length > 1 && fits[i] == null && pairs[i].isEmpty) return const [];
      }
    }
    // By score, then by kind; each list is already in order.
    final found = <int, List<SearchHit>>{};
    for (final g in _groups.values) {
      docs:
      for (var d = 0; d < g.docs.length; d++) {
        final words = g.words[d];
        final head = g.heads[d];
        var worst = 0;
        var inHead = true, short = false;
        for (var i = 0; i < need.length; i++) {
          final fit = fits[i];
          var best = _none, bestHead = _none;
          if (fit != null) {
            for (var w = 0; w < words.length; w++) {
              final f = fit[words[w]];
              if (f < best) best = f;
              if (w < head && f < bestHead) bestHead = f;
            }
          }
          if (best == _none) {
            for (final (a, b) in pairs[i]) {
              for (var w = 0; w + 1 < words.length; w++) {
                if (words[w] != a || words[w + 1] != b) continue;
                best = 4;
                if (w + 1 < head) bestHead = 4;
              }
            }
          }
          if (best == _none) {
            // One letter may still be the start of the phrase's last word.
            if (need[i].length > 1) continue docs;
            short = true;
            continue;
          }
          if (bestHead == _none) inHead = false;
          if (best > worst) worst = best;
        }
        final at = g.texts[d].indexOf(phrase);
        if (at < 0 && (short || need.isEmpty)) continue;
        final doc = g.docs[d];
        final tier = doc.title ? 0 : (doc.heading ? 10 : (inHead ? 20 : 30));
        final score = tier + (at < 0 ? 2 + worst : (_wholeAt(g.texts[d], at, phrase.length) ? 0 : 1));
        (found[score * 8 + doc.kind.index] ??= []).add(SearchHit(doc: doc, score: score, query: query, loose: loose));
      }
    }
    return [for (final k in found.keys.toList()..sort()) ...found[k]!];
  }

  /// How well [q] fits each known word (see [_fit]); null when it fits none.
  Uint8List? _fits(String q, bool loose) {
    final out = Uint8List(_words.length);
    final stem = searchStem(q);
    final near = loose && q.length >= 4;
    var any = false;
    for (var i = 0; i < out.length; i++) {
      final w = _words[i];
      final f = _fit(q, w, qStem: stem, wStem: _stems[i]) ?? (near && (_nearly(q, w) || _nearly(stem, _stems[i])) ? 5 : _none);
      out[i] = f;
      if (f != _none) any = true;
    }
    return any ? out : null;
  }

  /// The two words [q] may be written as: «همجهت» for «هم جهت».
  List<(int, int)> _pairs(String q) => [
        for (var i = 1; i < q.length; i++)
          if ((_ids[q.substring(0, i)], _ids[q.substring(i)]) case (final int a, final int b)) (a, b),
      ];
}

class _Group {
  final docs = <SearchDoc>[];
  final texts = <String>[];

  /// Each text's words, by number, and how many are in its [SearchDoc.head].
  final words = <Uint32List>[];
  final heads = <int>[];
}

/// [SearchIndex.search] over a few [docs].
List<SearchHit> searchDocs(List<SearchDoc> docs, String query) => (SearchIndex()..putNow('', docs)).search(query);

const _around = 34;

(String, List<(int, int)>) _snip(SearchDoc d, List<(int, int)> marks) {
  final t = d.text.replaceAll('\n', ' ');
  if (marks.isEmpty) return (t, marks);
  final (from, to) = marks.first;
  var s = from - _around, e = to + _around;
  if (s <= 0) {
    s = 0;
  } else {
    final space = t.indexOf(' ', s);
    if (space >= 0 && space < from) s = space + 1;
  }
  if (e >= t.length) {
    e = t.length;
  } else {
    final space = t.lastIndexOf(' ', e);
    if (space > to) e = space;
  }
  final lead = s > 0 ? '…' : '';
  final tail = e < t.length ? '…' : '';
  final by = lead.length - s;
  return (
    '$lead${t.substring(s, e)}$tail',
    [
      for (final (a, b) in marks)
        if (b <= e) (a + by, b + by)
    ],
  );
}

// ---------------------------------------------------------------- building the docs

/// An own note's block as plain text.
String ownBlockText(OwnBlock b) {
  final parts = <String>[
    if (b.term.trim().isNotEmpty) b.term.trim(),
    if (b.text.trim().isNotEmpty) b.text.trim(),
    for (final it in b.items) if (it.trim().isNotEmpty) it.trim(),
    for (final r in b.rows) r.where((c) => c.trim().isNotEmpty).join('، '),
    for (final c in b.cols) [c.title, c.text].where((x) => x.trim().isNotEmpty).join(': '),
    if (b.sub.trim().isNotEmpty) b.sub.trim(),
  ];
  return plainText(parts.where((p) => p.isNotEmpty).join(b.type == OwnBlockType.def ? ': ' : '، '));
}

SearchDoc ownNoteTitle(OwnNote note) => SearchDoc(kind: SearchKind.own, noteId: note.id, source: 'جزوهٔ خودم', text: note.title);

/// What's written in an own note, without its title.
Iterable<SearchDoc> ownNoteBlocks(OwnNote note) sync* {
  var heading = '';
  for (final b in note.blocks) {
    final h2 = b.type == OwnBlockType.h2;
    if (h2) heading = plainText(b.text);
    final text = ownBlockText(b);
    if (text.isEmpty) continue;
    yield SearchDoc(
      kind: SearchKind.own,
      noteId: note.id,
      blockId: b.id,
      heading: h2,
      source: h2 || heading.isEmpty ? note.title : '${note.title}، $heading',
      text: text,
    );
  }
}

SearchDoc boughtNoteTitle(StoreNote note) {
  final kind = note.isExam ? 'آزمون' : (note.isDeck ? 'فلش‌کارت' : 'جزوه');
  return SearchDoc(kind: SearchKind.bought, noteId: note.id, source: note.subject.isEmpty ? kind : '$kind، ${note.subject}', text: note.title);
}

Iterable<SearchDoc> boughtNoteSections(StoreNote note, List<NoteSection> sections) => [
      for (final s in sections)
        if (s.title.trim().isNotEmpty && !s.locked)
          SearchDoc(kind: SearchKind.bought, noteId: note.id, sectionKey: s.key, heading: true, source: note.title, text: s.title.trim()),
    ];

SearchDoc deckTitle(ReviewBoxNote deck) => SearchDoc(kind: SearchKind.deck, noteId: deck.noteId, source: 'دستهٔ فلش‌کارت', text: deck.displayTitle, deck: deck);

/// A card's question as plain text; a blank shows as «…» unless [filled].
String cardQuestion(ReviewItem c, {bool filled = false}) =>
    filled && c.kind == ReviewKind.cloze ? plainMath(c.cloze.map((p) => p.text).join()).trim() : plainMath(cardQuestionRaw(c));

/// [cardQuestion] with its formulas as written, for typesetting.
String cardQuestionRaw(ReviewItem c) => (c.kind == ReviewKind.cloze ? c.cloze.map((p) => p.blank ? '…' : p.text).join() : c.front).trim();

/// [cardAnswer] with its formulas as written, for typesetting.
String cardAnswerRaw(ReviewItem c) {
  final a = _answerOf(c).trim();
  return a.isEmpty ? c.back.trim() : a;
}

String _answerOf(ReviewItem c) => switch (c.kind) {
      ReviewKind.cloze => c.cloze.where((p) => p.blank).map((p) => p.text).join('، '),
      ReviewKind.occlusion => c.masks.where((m) => m.target && (m.label ?? '').trim().isNotEmpty).map((m) => m.label!.trim()).join('، '),
      ReviewKind.choice when c.back.trim().isEmpty && c.correctChoice != null && c.correctChoice! < c.options.length => c.options[c.correctChoice!].text ?? '',
      _ => c.back,
    };

/// A card's answer as plain text: the back, the blanks, the names on a
/// picture or the right option.
String cardAnswer(ReviewItem c) => plainMath(cardAnswerRaw(c));

/// A card's question and answer as one text. A picture card says every name
/// on its picture; a card with no words at all goes by its deck's name.
String cardText(ReviewItem c) => _cardText(c).$1;

/// [cardText], and how much of it is the question.
(String, int) _cardText(ReviewItem c) {
  final q = cardQuestion(c, filled: true);
  final a = switch (c.kind) {
    ReviewKind.cloze => '',
    ReviewKind.occlusion => c.masks.map((m) => (m.label ?? '').trim()).where((l) => l.isNotEmpty).toSet().join('، '),
    _ => cardAnswer(c),
  };
  final one = q.isEmpty ? (a.isEmpty ? cardDeckName(c) : a) : q;
  if (q.isEmpty || a.isEmpty) return (one, one.length);
  // After a question mark the answer just follows; otherwise «؛».
  return (_sentenceEnd.hasMatch(q) ? '$q $a' : '$q؛ $a', q.length);
}

final _sentenceEnd = RegExp(r'[؟?!.:]$');

/// The deck a card is in, as the backpack calls it.
String cardDeckName(ReviewItem c) => c.free ? (c.subject.trim().isEmpty ? 'کارت‌های آزاد' : c.subject.trim()) : c.noteTitle;

Iterable<SearchDoc> cardDocs(Iterable<ReviewItem> cards) sync* {
  for (final c in cards) {
    final (text, head) = _cardText(c);
    if (text.isEmpty) continue;
    final deck = cardDeckName(c);
    yield SearchDoc(kind: SearchKind.card, noteId: c.noteId, source: deck.isEmpty ? 'فلش‌کارت' : 'فلش‌کارت، $deck', text: text, head: head, card: c);
  }
}

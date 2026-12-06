import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/own_card_formats.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/widgets/math_text.dart';

/// One search over the backpack: the student's own notes (every block), the
/// bought notes (their titles and sections) and every flashcard in the box.
/// Plain text matching on the phone, no AI.

enum SearchKind { own, bought, card }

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
}

class SearchHit {
  const SearchHit({required this.doc, required this.snippet, required this.start, required this.end});

  final SearchDoc doc;

  /// A piece of the text around the match, and where the match is in it.
  final String snippet;
  final int start;
  final int end;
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

/// [s] made comparable (Arabic letters, half-spaces, harakat, digits, case),
/// with each kept character's place in [s].
({String text, List<int> at}) searchNormal(String s) {
  final out = StringBuffer();
  final at = <int>[];
  for (var i = 0; i < s.length; i++) {
    final c = s.codeUnitAt(i);
    if (_dropped(c)) continue;
    var ch = s[i];
    if (c >= 0x06F0 && c <= 0x06F9) {
      ch = String.fromCharCode(0x30 + c - 0x06F0);
    } else if (c >= 0x0660 && c <= 0x0669) {
      ch = String.fromCharCode(0x30 + c - 0x0660);
    } else {
      ch = _same[ch] ?? ch.toLowerCase();
    }
    out.write(ch);
    at.add(i);
  }
  return (text: out.toString(), at: at);
}

/// The hits for [query] in [docs], best first: titles and whole-word
/// matches ahead, then in the given order. At most [limit].
List<SearchHit> searchDocs(List<SearchDoc> docs, String query, {int limit = 80}) {
  final q = searchNormal(query.trim()).text.replaceAll(RegExp(r'\s+'), ' ');
  if (q.length < 2) return const [];
  final scored = <(int, int, SearchHit)>[];
  for (final (i, d) in docs.indexed) {
    final n = searchNormal(d.text);
    final hit = n.text.indexOf(q);
    if (hit < 0) continue;
    final from = n.at[hit], to = n.at[hit + q.length - 1] + 1;
    final before = hit == 0 ? ' ' : n.text[hit - 1];
    final after = hit + q.length >= n.text.length ? ' ' : n.text[hit + q.length];
    final word = !_letter(before) && !_letter(after);
    final title = d.blockId == null && d.sectionKey == null && d.card == null;
    final score = (title ? 0 : 2) + (word ? 0 : 1);
    scored.add((score, i, _snip(d, from, to)));
  }
  scored.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
  return [for (final s in scored.take(limit)) s.$3];
}

bool _letter(String ch) => RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(ch);

const _around = 34;

SearchHit _snip(SearchDoc d, int from, int to) {
  final t = d.text.replaceAll('\n', ' ');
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
  return SearchHit(doc: d, snippet: '$lead${t.substring(s, e)}$tail', start: lead.length + from - s, end: lead.length + to - s);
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

List<SearchDoc> ownNoteDocs(OwnNote note) {
  final out = <SearchDoc>[SearchDoc(kind: SearchKind.own, noteId: note.id, source: 'جزوهٔ خودم', text: note.title)];
  var heading = '';
  for (final b in note.blocks) {
    if (b.type == OwnBlockType.h2) heading = plainText(b.text);
    final text = ownBlockText(b);
    if (text.isEmpty) continue;
    out.add(SearchDoc(
      kind: SearchKind.own,
      noteId: note.id,
      blockId: b.id,
      source: b.type == OwnBlockType.h2 || heading.isEmpty ? note.title : '${note.title}، $heading',
      text: text,
    ));
  }
  return out;
}

List<SearchDoc> boughtNoteDocs(StoreNote note, List<NoteSection> sections) => [
      SearchDoc(kind: SearchKind.bought, noteId: note.id, source: note.subject.isEmpty ? 'جزوه' : note.subject, text: note.title),
      for (final s in sections)
        if (s.title.trim().isNotEmpty && !s.locked)
          SearchDoc(kind: SearchKind.bought, noteId: note.id, sectionKey: s.key, source: note.title, text: s.title.trim()),
    ];

/// A card's question and answer as one text.
String cardText(ReviewItem c) {
  final q = c.kind == ReviewKind.cloze ? c.cloze.map((p) => p.text).join() : c.front;
  final a = c.kind == ReviewKind.cloze ? '' : c.back;
  final parts = [q.trim(), a.trim()].where((s) => s.isNotEmpty).toList();
  if (parts.length < 2) return parts.join();
  // After a question mark the answer just follows; otherwise «؛».
  return RegExp(r'[؟?!.:]$').hasMatch(parts[0]) ? '${parts[0]} ${parts[1]}' : '${parts[0]}؛ ${parts[1]}';
}

List<SearchDoc> cardDocs(List<ReviewItem> cards) => [
      for (final c in cards)
        if (cardText(c).isNotEmpty)
          SearchDoc(
            kind: SearchKind.card,
            noteId: c.noteId,
            source: c.noteTitle.isEmpty ? 'فلش‌کارت' : 'فلش‌کارت، ${c.noteTitle}',
            text: plainMath(cardText(c)),
            card: c,
          ),
    ];

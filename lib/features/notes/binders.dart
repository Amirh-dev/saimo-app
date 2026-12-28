import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/own_notes.dart';

/// «دفتر»s: the shelf keeps one binder per subject and, inside it, notes by
/// chapter. Binder, chapter and topic are all the student's own words: there
/// is no shared structure. Bought notes go by their store subject.

/// The same name however it was typed: spaces, Arabic ي/ك, half-spaces and
/// digits don't make a new binder.
String placeKey(String s) {
  var t = s.trim().replaceAll('ي', 'ی').replaceAll('ك', 'ک').replaceAll('‌', ' ').replaceAll(RegExp(r'\s+'), ' ');
  const fa = '۰۱۲۳۴۵۶۷۸۹', ar = '٠١٢٣٤٥٦٧٨٩';
  for (var i = 0; i < 10; i++) {
    t = t.replaceAll(fa[i], '$i').replaceAll(ar[i], '$i');
  }
  return t.toLowerCase();
}

/// A topic the student named but hasn't written yet: a note with no blocks.
/// The binder shows it faded, with «بنویس».
bool isPending(OwnNote n) => n.blockCount == 0;

/// One chapter of a binder.
class BinderChapter {
  BinderChapter(this.name);

  /// Empty: notes without a chapter.
  final String name;
  final own = <OwnNote>[];
  final bought = <StoreNote>[];
  int get count => own.length + bought.length;

  /// Topics named but not written yet.
  List<OwnNote> get pending => [
        for (final n in own)
          if (isPending(n)) n
      ];

  int get written => count - pending.length;

  /// Its place as the student arranged it (1 = first); 0 = never moved.
  int get order => own.fold(0, (m, n) => n.chapterOrder > m ? n.chapterOrder : m);

  /// When its first topic was made (ISO time; empty from an older server).
  String get _since {
    var t = '';
    for (final n in own) {
      if (n.createdAt.isNotEmpty && (t.isEmpty || n.createdAt.compareTo(t) < 0)) t = n.createdAt;
    }
    return t;
  }
}

/// One subject's notes: the student's own and the bought ones.
class Binder {
  Binder(this.label);

  /// The subject as first written; empty for «بقیه».
  final String label;
  final _chapters = <String, BinderChapter>{};

  bool get loose => label.isEmpty;
  String get key => placeKey(label);

  List<OwnNote> get own => [for (final c in _chapters.values) ...c.own];
  List<StoreNote> get bought => [for (final c in _chapters.values) ...c.bought];
  int get count => _chapters.values.fold(0, (s, c) => s + c.count);

  /// Whether note [id] (own or bought) is in this binder.
  bool holds(String id) => _chapters.values.any((c) => c.own.any((n) => n.id == id) || c.bought.any((n) => n.id == id));

  /// Notes without a chapter first (bought ones; the page shows them with no
  /// heading), then the chapters: as the student arranged them, and those
  /// never moved in the order they were made (two numbered ones by their
  /// number: «فصل ۲» before «فصل ۱۰»).
  List<BinderChapter> get chapters {
    final named = [
      for (final c in _chapters.values)
        if (c.name.isNotEmpty) c
    ];
    final placed = [
      for (final c in named)
        if (c.order > 0) c
    ]..sort((a, b) => a.order != b.order ? a.order.compareTo(b.order) : _byMadeOrName(a, b));
    final rest = [
      for (final c in named)
        if (c.order == 0) c
    ]..sort(_byMadeOrName);
    // Numbered chapters keep their number order in the places they hold.
    final slots = [
      for (var i = 0; i < rest.length; i++)
        if (_number(rest[i].name) != null) i
    ];
    final numbered = [for (final i in slots) rest[i]]..sort((a, b) => _number(a.name)!.compareTo(_number(b.name)!));
    for (var k = 0; k < slots.length; k++) {
      rest[slots[k]] = numbered[k];
    }
    final none = _chapters[''];
    return [if (none != null) none, ...placed, ...rest];
  }

  /// The named chapters only, in page order.
  List<BinderChapter> get named => [
        for (final c in chapters)
          if (c.name.isNotEmpty) c
      ];

  int get namedChapters => _chapters.keys.where((k) => k.isNotEmpty).length;

  /// Topics named but not written yet, in all chapters.
  int get pendingCount => _chapters.values.fold(0, (s, c) => s + c.pending.length);

  BinderChapter _chapter(String name) => _chapters[placeKey(name)] ??= BinderChapter(name.trim());
}

int _byMadeOrName(BinderChapter a, BinderChapter b) {
  final ta = a._since, tb = b._since;
  // Only bought notes, or an older server: chapters with a time first.
  if (ta.isNotEmpty != tb.isNotEmpty) return ta.isNotEmpty ? -1 : 1;
  if (ta != tb) return ta.compareTo(tb);
  return placeKey(a.name).compareTo(placeKey(b.name));
}

void _stableSort<T>(List<T> list, int Function(T, T) cmp) {
  final at = {for (var i = 0; i < list.length; i++) list[i]: i};
  list.sort((a, b) {
    final c = cmp(a, b);
    return c != 0 ? c : at[a]!.compareTo(at[b]!);
  });
}

/// Topics in the order they were made, so a typed list stays in its order.
int _byMade(OwnNote a, OwnNote b) {
  if (a.createdAt.isEmpty || b.createdAt.isEmpty) return 0;
  return a.createdAt.compareTo(b.createdAt);
}

int? _number(String s) {
  final m = RegExp(r'\d+').firstMatch(placeKey(s));
  return m == null ? null : int.tryParse(m.group(0)!);
}

/// The shelf's binders: subjects in the order their newest note was touched
/// (own notes come newest first), then «بقیه» for notes without a subject.
List<Binder> buildBinders(List<OwnNote> own, List<StoreNote> bought) {
  final byKey = <String, Binder>{};
  final loose = Binder('');
  Binder target(String subject) {
    final key = placeKey(subject);
    if (key.isEmpty) return loose;
    return byKey[key] ??= Binder(subject.trim());
  }

  for (final n in own) {
    target(n.subject)._chapter(n.chapter).own.add(n);
  }
  for (final n in bought) {
    target(n.subject)._chapter('').bought.add(n);
  }
  for (final b in [...byKey.values, loose]) {
    for (final c in b._chapters.values) {
      _stableSort(c.own, _byMade);
    }
  }
  return [...byKey.values, if (loose.count > 0) loose];
}

/// Where a note goes: its binder and chapter ('' = none).
typedef NotePlace = ({String subject, String chapter});

bool samePlace(NotePlace a, NotePlace b) => placeKey(a.subject) == placeKey(b.subject) && placeKey(a.chapter) == placeKey(b.chapter);

/// The places written in last, newest first: of all [binders], or only of
/// the one named [subject]. Notes without a binder don't count.
List<NotePlace> recentPlaces(List<Binder> binders, {String? subject, int limit = 2}) {
  final notes = [
    for (final b in binders)
      if (subject == null ? !b.loose : b.key == placeKey(subject)) ...b.own
  ];
  // No time from an older server: the binders' own order.
  _stableSort(notes, (a, b) => b.updatedAt.compareTo(a.updatedAt));
  final out = <NotePlace>[];
  for (final n in notes) {
    final at = (subject: n.subject.trim(), chapter: n.chapter.trim());
    if (!out.any((p) => samePlace(p, at))) out.add(at);
    if (out.length == limit) break;
  }
  return out;
}

/// Subjects offered for a new binder, after the student's own.
const kSubjectSuggestions = ['زیست', 'شیمی', 'فیزیک', 'ریاضی', 'ادبیات', 'عربی', 'دینی', 'زبان'];

/// One chip. [extra] draws it a little apart (unused since the shared
/// structure went away; kept for the chip's look).
typedef PlaceChip = ({String name, bool extra});

List<PlaceChip> _chips(Iterable<String> names) {
  final out = <PlaceChip>[];
  final seen = <String>{};
  for (final s in names) {
    if (placeKey(s).isNotEmpty && seen.add(placeKey(s))) out.add((name: s.trim(), extra: false));
  }
  return out;
}

/// Names by how many notes use them, most first.
List<String> _byUse(Iterable<String> names) {
  final counts = <String, int>{}, first = <String, String>{};
  for (final s in names) {
    final k = placeKey(s);
    if (k.isEmpty) continue;
    first.putIfAbsent(k, () => s.trim());
    counts[k] = (counts[k] ?? 0) + 1;
  }
  final keys = counts.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
  return [for (final k in keys) first[k]!];
}

/// Subject chips: the student's binders (most notes first), then the usual
/// school subjects.
List<PlaceChip> subjectSuggestions(List<OwnNote> own, List<StoreNote> bought) => _chips([
      ..._byUse([...own.map((n) => n.subject), ...bought.map((n) => n.subject)]),
      ...kSubjectSuggestions
    ]);

/// Chapter chips for [subject]: the chapters the student made there.
List<PlaceChip> chapterSuggestions(String subject, List<OwnNote> own) {
  final key = placeKey(subject);
  if (key.isEmpty) return const [];
  return _chips(_byUse([
    for (final n in own)
      if (placeKey(n.subject) == key) n.chapter,
  ]));
}

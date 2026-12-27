import 'dart:math' as math;

import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_search.dart';

/// Choosing a deck («دسته») for the student's own cards: a deck is only a
/// name, so everything here works on names and on the words of the cards
/// already in them. All on the phone, no AI.

class DeckChoice {
  const DeckChoice({required this.name, this.count = 0});
  final String name;

  /// Cards in it now; 0 for a name that has no deck yet.
  final int count;
}

/// The student's own decks, the ones used last ([recent], newest first)
/// ahead, then by size. [extra] names (subjects) follow only while the
/// student has fewer than [few] decks.
List<DeckChoice> deckChoices(List<ReviewBoxNote> box, {List<String> recent = const [], List<String> extra = const [], int few = 4}) {
  final own = <DeckChoice>[
    for (final d in box)
      if (d.free && d.subject.trim().isNotEmpty) DeckChoice(name: d.subject.trim(), count: d.total)
  ];
  final known = {for (final d in own) d.name};
  // A deck just made isn't in the box's answer yet.
  for (final r in recent) {
    if (r.trim().isNotEmpty && known.add(r.trim())) own.add(DeckChoice(name: r.trim()));
  }
  int place(DeckChoice d) {
    final i = recent.indexOf(d.name);
    return i < 0 ? recent.length : i;
  }

  own.sort((a, b) => place(a) != place(b) ? place(a).compareTo(place(b)) : b.count.compareTo(a.count));
  return [
    ...own,
    if (own.length < few)
      for (final e in extra)
        if (known.add(e.trim())) DeckChoice(name: e.trim()),
  ];
}

/// Two names are the same deck: letters, half-spaces and spaces aside.
String deckNameKey(String s) => searchNormal(s).text.replaceAll(RegExp(r'\s+'), '');

/// The decks for what is typed so far: names starting with it, then names
/// with a word starting with it, then the rest; equals keep their order.
List<DeckChoice> matchDecks(String typed, List<DeckChoice> decks) {
  final q = searchNormal(typed.trim()).text.replaceAll(RegExp(r'\s+'), ' ');
  if (q.isEmpty) return decks;
  final flat = q.replaceAll(' ', '');
  final scored = <(int, int, DeckChoice)>[];
  for (final (i, d) in decks.indexed) {
    final n = searchNormal(d.name).text;
    final int score;
    if (deckNameKey(d.name) == flat) {
      score = 0;
    } else if (n.startsWith(q)) {
      score = 1;
    } else if (n.contains(' $q')) {
      score = 2;
    } else if (n.replaceAll(' ', '').contains(flat)) {
      score = 3;
    } else if (q.contains(' ') && searchMatch(d.name, typed) != null) {
      score = 4;
    } else {
      continue;
    }
    scored.add((score, i, d));
  }
  scored.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
  return [for (final s in scored) s.$3];
}

/// Decks a new name may be meant for: one wrong letter apart, or sharing a
/// telling word («گردش خون» and «گردش مواد در بدن»). At most three.
List<DeckChoice> similarDecks(String typed, List<DeckChoice> decks) {
  final key = deckNameKey(typed);
  if (key.length < 3) return const [];
  Set<String> telling(String s) => {
        for (final w in searchWords(s))
          if (w.length >= 3 && !searchFiller.contains(w)) searchStem(w)
      };
  final asked = telling(typed);
  final scored = <(double, int, DeckChoice)>[];
  for (final (i, d) in decks.indexed) {
    if (d.count == 0 || deckNameKey(d.name) == key) continue;
    final loose = key.length >= 4 && searchMatch(d.name, typed, loose: true) != null;
    final shared = telling(d.name).intersection(asked).length;
    if (!loose && shared == 0) continue;
    scored.add(((loose ? 2 : 0) + shared.toDouble(), i, d));
  }
  scored.sort((a, b) => a.$1 != b.$1 ? b.$1.compareTo(a.$1) : a.$2.compareTo(b.$2));
  return [for (final s in scored.take(3)) s.$3];
}

/// Which deck a new card belongs to, by the words it shares with the cards
/// already in the student's own decks. Built once, asked on every change.
class DeckGuess {
  DeckGuess(List<ReviewItem> cards) {
    for (final c in cards) {
      if (!c.free || c.subject.trim().isEmpty) continue;
      final words = _telling(cardText(c));
      if (words.isEmpty) continue;
      _cards.add((c.subject.trim(), words));
      for (final w in words) {
        _seen[w] = (_seen[w] ?? 0) + 1;
      }
    }
  }

  final _cards = <(String, Set<String>)>[];
  final _seen = <String, int>{};

  static Set<String> _telling(String text) => {
        for (final w in searchWords(text))
          if (w.length >= 3 && !searchFiller.contains(w)) searchStem(w)
      };

  /// The deck and how many of its cards are like [text]; null when unsure.
  ({String deck, int alike})? of(String text) {
    final asked = _telling(text);
    if (asked.isEmpty || _cards.isEmpty) return null;
    // A word on a tenth of all cards says little about one deck.
    final common = math.max(4, _cards.length ~/ 10);
    final weight = <String, double>{};
    final alike = <String, int>{};
    for (final (deck, words) in _cards) {
      var w = 0.0, rare = 0, shared = 0;
      for (final a in asked) {
        if (!words.contains(a)) continue;
        shared++;
        final n = _seen[a]!;
        if (n <= common && a.length >= 4) rare++;
        w += 1 / math.sqrt(n);
      }
      if (rare == 0 && shared < 2) continue;
      weight[deck] = (weight[deck] ?? 0) + w;
      alike[deck] = (alike[deck] ?? 0) + 1;
    }
    if (weight.isEmpty) return null;
    final order = weight.keys.toList()..sort((a, b) => weight[b]!.compareTo(weight[a]!));
    // Two decks about as likely: better no suggestion than a wrong one.
    if (order.length > 1 && weight[order[1]]! > weight[order[0]]! * 0.8) return null;
    return (deck: order.first, alike: alike[order.first]!);
  }
}

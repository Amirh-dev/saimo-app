import 'package:simo_learn/features/notes/own_card_formats.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/features/notes/own_quiz.dart';

/// Cards a block makes with nothing to fill in, for making cards from
/// several blocks at once: its first kind that needs no input, else its
/// highlights as blanks, a formula or a trap as a question. Plain text with
/// nothing highlighted has none: the student picks its words themselves.
typedef AutoCards = ({OwnBlock block, String title, String kind, List<OwnCard> cards});

AutoCards? autoCards(OwnBlock b, {String heading = ''}) {
  if (b.type == OwnBlockType.h2 || b.isEmpty) return null;
  AutoCards made(String kind, List<OwnCard> cards) => (block: b, title: autoTitle(b, heading: heading), kind: kind, cards: cards);
  for (final f in usableFormats(b, heading: heading)) {
    if (f.input != FormatInput.none) continue;
    return made(_kinds[f.key] ?? f.label, makeCards(b, f, heading: heading));
  }
  final parts = quizItems([b]);
  if (parts.isEmpty) return null;
  final cards = {
    for (final q in parts)
      for (final c in quizCards(q, b, heading: heading)) c.id: c
  }.values.toList();
  if (cards.isEmpty) return null;
  return made(parts.first.part == QuizPart.highlight ? 'جای خالی' : 'پرسش و پاسخ', cards);
}

/// The blocks of a note without a card that can have one straight away.
List<AutoCards> blocksWithoutCards(List<OwnBlock> blocks) => [
      for (final b in blocks)
        if (b.cards.isEmpty)
          if (autoCards(b, heading: headingBefore(blocks, b)) case final a?) a,
    ];

const _kinds = {
  'term': 'واژه و معنی',
  'meaning': 'معنی و واژه',
  'name': 'نام و فرمول',
  'next': 'ترتیب مراحل',
  'order': 'ترتیب مراحل',
  'each': 'هر مرحله و توضیح آن',
  'all': 'همهٔ موردها',
  'lines': 'هر خط یک کارت',
  'rows': 'هر سطر یک کارت',
  'cells': 'هر خانه یک کارت',
  'side': 'مقایسهٔ دو طرف',
  'diff': 'مقایسهٔ دو طرف',
  'caption': 'عکس و زیرنویس',
  'explain': 'توضیح با صدای خودتان',
  'choice': 'همین تست',
};

/// A block's name in a list: its own word or caption, else the heading over
/// it (lists and tables), else how it starts.
String autoTitle(OwnBlock b, {String heading = ''}) {
  String first(Iterable<String> options) => options.map(plainText).firstWhere((s) => s.isNotEmpty, orElse: () => b.type.label);
  return switch (b.type) {
    OwnBlockType.def => first([b.term, b.text]),
    OwnBlockType.key || OwnBlockType.figure => first([b.sub, b.text, heading]),
    OwnBlockType.steps || OwnBlockType.ul || OwnBlockType.summary => first([heading, ...b.items, b.text]),
    OwnBlockType.table || OwnBlockType.compare => first([heading, for (final r in b.rows) ...r, for (final c in b.cols) c.title]),
    _ => first([b.text, heading]),
  };
}

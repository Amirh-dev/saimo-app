import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/own_card_formats.dart';
import 'package:simo_learn/features/notes/own_notes.dart';

/// «خودت رو بسنج»: an own note with its key parts covered. No AI: what gets
/// covered follows from the block types and the student's highlights.
///
/// - a definition's meaning (the term stays as the question);
/// - a formula (its caption, if any, stays as the hint);
/// - a «دام تستی» with nothing highlighted, whole;
/// - every ==highlighted== phrase in a text, tip or trap block.
///
/// A part the student didn't remember can become a card in the box, in the
/// kind its block already makes (see own_card_formats.dart).

enum QuizPart { meaning, formula, trap, highlight }

class QuizItem {
  const QuizItem({required this.id, required this.blockId, required this.part, this.phrase = '', this.index = 0});

  /// `blockId:part` or `blockId:hl:index`.
  final String id;
  final String blockId;
  final QuizPart part;

  /// The highlighted phrase (highlights only).
  final String phrase;

  /// Which highlight in the block's text, from 0.
  final int index;
}

enum QuizMark { hidden, open, remembered, forgot }

/// The ==highlighted== phrases of [text], in order, with their marks.
List<RegExpMatch> quizHighlights(String text) => RegExp(r'==(.+?)==').allMatches(text).toList();

bool _hasHighlight(OwnBlock b) => quizHighlights(b.text).any((m) => m.group(1)!.trim().isNotEmpty);

/// The parts of [blocks] the quiz covers, in reading order.
List<QuizItem> quizItems(List<OwnBlock> blocks) {
  final out = <QuizItem>[];
  for (final b in blocks) {
    if (b.isEmpty) continue;
    switch (b.type) {
      case OwnBlockType.def:
        if (b.term.trim().isNotEmpty && plainText(b.text).isNotEmpty) {
          out.add(QuizItem(id: '${b.id}:meaning', blockId: b.id, part: QuizPart.meaning));
        }
      case OwnBlockType.key:
        if (plainText(b.text).isNotEmpty) out.add(QuizItem(id: '${b.id}:formula', blockId: b.id, part: QuizPart.formula));
      case OwnBlockType.p || OwnBlockType.tip || OwnBlockType.warn:
        if (_hasHighlight(b)) {
          for (final (i, m) in quizHighlights(b.text).indexed) {
            final phrase = m.group(1)!.trim();
            if (phrase.isEmpty) continue;
            out.add(QuizItem(id: '${b.id}:hl:$i', blockId: b.id, part: QuizPart.highlight, phrase: plainText(phrase), index: i));
          }
        } else if (b.type == OwnBlockType.warn && plainText(b.text).isNotEmpty) {
          out.add(QuizItem(id: '${b.id}:trap', blockId: b.id, part: QuizPart.trap));
        }
      default:
        break;
    }
  }
  return out;
}

/// A short name for [item] on the results sheet.
String quizItemTitle(QuizItem item, OwnBlock b, {String heading = ''}) => switch (item.part) {
      QuizPart.meaning => plainText(b.term),
      QuizPart.formula => plainText(b.sub).isNotEmpty ? plainText(b.sub) : (heading.isNotEmpty ? 'فرمول $heading' : 'فرمول'),
      QuizPart.trap => b.label.trim().isNotEmpty ? b.label.trim() : (heading.isNotEmpty ? 'دام تستی $heading' : 'دام تستی'),
      QuizPart.highlight => item.phrase,
    };

/// The kind of card a part makes, as the sheet names it.
String quizItemKind(QuizItem item) => switch (item.part) {
      QuizPart.meaning => 'معنی',
      QuizPart.formula => 'فرمول',
      QuizPart.trap => 'دام تستی',
      QuizPart.highlight => 'جای خالی',
    };

/// Where the [index]th highlight of [b] sits in its plain text, as a pick
/// param (see [pickParam]); null when it's gone.
String? _highlightPick(OwnBlock b, int index) {
  final marks = quizHighlights(b.text);
  if (index >= marks.length) return null;
  final m = marks[index];
  final phrase = plainText(m.group(1)!);
  if (phrase.isEmpty) return null;
  // The plain text before the highlight, to count earlier appearances.
  final before = plainText(b.text.substring(0, m.start));
  final text = pickText(b);
  var nth = 0;
  for (var at = text.indexOf(phrase); at >= 0 && at < before.length; at = text.indexOf(phrase, at + phrase.length)) {
    nth++;
  }
  return pickParam(phrase, nth);
}

/// The cards [item] adds to [b] (ids reused when the block already has the
/// same card, so asking twice doesn't make two).
List<OwnCard> quizCards(QuizItem item, OwnBlock b, {String heading = ''}) {
  switch (item.part) {
    case QuizPart.meaning:
      return makeCards(b, formatByKey(b.type, 'term')!, heading: heading);
    case QuizPart.formula:
      if (plainText(b.sub).isNotEmpty) return makeCards(b, formatByKey(b.type, 'name')!, heading: heading);
      // A formula block has no question format: the card is kept as a
      // «copy», with its own faces.
      final q = '${quizItemTitle(item, b, heading: heading)} رو بنویس.';
      final old = b.cards.where((c) => c.format == 'copy' && c.front == q).firstOrNull;
      return [OwnCard(id: old?.id ?? newOwnId(), format: 'copy', kind: ReviewKind.basic, front: q, back: plainText(b.text))];
    case QuizPart.trap:
      final q = '${quizItemTitle(item, b, heading: heading)} چی بود؟';
      final old = b.cards.where((c) => c.format == 'qa' && c.param == q).firstOrNull;
      return [if (buildCard(b, 'qa', q, old?.id ?? newOwnId()) case final c?) c];
    case QuizPart.highlight:
      final pick = _highlightPick(b, item.index);
      if (pick == null) return const [];
      return makeCards(b, formatByKey(b.type, 'pick')!, picks: [pick]);
  }
}

/// [b]'s cards with [cards] added (one card per id).
List<OwnCard> withQuizCards(OwnBlock b, List<OwnCard> cards) => {for (final c in [...b.cards, ...cards]) c.id: c}.values.toList();

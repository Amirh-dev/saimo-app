import 'package:simo_learn/features/notes/inline_media.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/own_notes.dart';

/// How a block becomes flashcards. Cards are only ever made from blocks: the
/// student picks a format that suits the block, and the cards follow the
/// block when it changes.

/// Text without the inline marks (**bold**, ==highlight==).
String plainText(String s) => withoutInlineMedia(s).replaceAll('**', '').replaceAll('==', '').trim();

enum FormatInput {
  /// Nothing to add; one tap makes the cards.
  none,

  /// The student taps the words to hide.
  pick,

  /// The student writes the question.
  question,

  /// The student draws boxes on the picture.
  boxes,
}

class CardFormat {
  const CardFormat(this.key, this.label, {this.hint = '', this.input = FormatInput.none, this.multi = false});

  final String key;
  final String label;
  final String hint;
  final FormatInput input;

  /// Makes one card per step, row, line or box.
  final bool multi;
}

const _pick = CardFormat('pick', 'جای خالی', hint: 'خودت کلمه‌ها رو انتخاب کن', input: FormatInput.pick);
const _qa = CardFormat('qa', 'سوال و جواب', hint: 'خودت سوال رو بنویس', input: FormatInput.question);

/// On a photo inside the text (offered only when the block has one).
const _boxes = CardFormat('boxes', 'روی عکس بپوشون', hint: 'جاهایی که باید یادت بمونه رو بکش', input: FormatInput.boxes, multi: true);

/// The formats that suit a block type; the first is the default.
List<CardFormat> formatsFor(OwnBlockType type) => switch (type) {
      OwnBlockType.def => const [CardFormat('term', 'واژه ← معنی', hint: 'رایج‌ترین'), CardFormat('meaning', 'معنی ← واژه'), _pick, _boxes],
      OwnBlockType.p || OwnBlockType.tip || OwnBlockType.warn => const [_pick, _qa, _boxes],
      OwnBlockType.key => const [_pick, CardFormat('name', 'اسمش ← فرمولش', hint: 'زیرنویس فرمول سوال میشه'), _boxes],
      OwnBlockType.steps => const [
          CardFormat('next', 'مرحله بعدی چیه؟', multi: true),
          CardFormat('order', 'ترتیب رو بچین'),
          CardFormat('each', 'هر مرحله ← توضیحش', hint: 'مرحله‌هایی که «:» دارن', multi: true),
        ],
      OwnBlockType.ul => const [CardFormat('all', 'همه‌شو بگو'), _pick, _boxes],
      OwnBlockType.summary => const [CardFormat('lines', 'هر خط یه کارت', multi: true), _boxes],
      OwnBlockType.table => const [CardFormat('rows', 'هر سطر ← ستون‌هاش', multi: true), CardFormat('cells', 'هر خونه یه کارت', multi: true)],
      OwnBlockType.compare => const [CardFormat('side', 'این مال کدوم طرفه؟', multi: true), CardFormat('diff', 'فرقشون چیه؟')],
      OwnBlockType.figure => const [
          CardFormat('boxes', 'روی عکس بپوشون', hint: 'جاهایی که باید یادت بمونه رو بکش', input: FormatInput.boxes, multi: true),
          CardFormat('caption', 'عکس ← زیرنویس'),
        ],
      OwnBlockType.voice => const [CardFormat('explain', 'بلند توضیحش بده', hint: 'بعد ویس خودت رو گوش بده')],
      OwnBlockType.test => const [CardFormat('choice', 'همین تست', hint: 'گزینه‌ها جابه‌جا نمی‌شن')],
      OwnBlockType.h2 => const [],
    };

/// The formats that can make a card from [b] as it is now: a kind the block
/// has nothing for (steps without «:», a picture without a caption, …) is
/// left out, so it is never offered.
List<CardFormat> usableFormats(OwnBlock b, {String heading = ''}) => [
      for (final f in formatsFor(b.type))
        if (switch (f.input) {
          FormatInput.pick => wordsOf(pickText(b)).isNotEmpty,
          FormatInput.question => plainText(b.text).isNotEmpty,
          FormatInput.boxes => b.picture.isNotEmpty,
          FormatInput.none => makeCards(b, f, heading: heading).isNotEmpty,
        })
          f,
    ];

CardFormat? formatByKey(OwnBlockType type, String key) {
  for (final f in formatsFor(type)) {
    if (f.key == key) return f;
  }
  return null;
}

/// The heading a block sits under, for questions that need context.
String headingBefore(List<OwnBlock> blocks, OwnBlock block) {
  var heading = '';
  for (final b in blocks) {
    if (identical(b, block) || b.id == block.id) break;
    if (b.type == OwnBlockType.h2 && b.text.trim().isNotEmpty) heading = plainText(b.text);
  }
  return heading;
}

/// The words of a text, with their positions, for picking blanks.
List<({String word, int start, int end})> wordsOf(String text) {
  final out = <({String word, int start, int end})>[];
  // A $…$ formula is one word, however many spaces it has inside.
  for (final m in RegExp(r'\$[^$\n]+?\$\S*|\S+').allMatches(text)) {
    out.add((word: m.group(0)!, start: m.start, end: m.end));
  }
  return out;
}

/// The text a block's blanks are picked from.
String pickText(OwnBlock b) => switch (b.type) {
      OwnBlockType.def => plainText('${b.term} یعنی ${b.text}'),
      OwnBlockType.ul => b.items.map(plainText).where((i) => i.isNotEmpty).join('، '),
      _ => plainText(b.text),
    };

/// Marks that stick to a word but never belong in a blank.
const _punct = '،؛.,:;!?؟«»()[]{}"\'…-–—*=';

/// A picked blank as stored on the card: the hidden [phrase] and which
/// appearance of it in the text it is (0 = the first, kept as the bare phrase
/// so older cards still read).
String pickParam(String phrase, int nth) => nth <= 0 ? phrase : '$phrase#$nth';

({String phrase, int nth}) parsePick(String param) {
  final m = RegExp(r'^(.+)#(\d+)$', dotAll: true).firstMatch(param);
  if (m != null) return (phrase: m.group(1)!, nth: int.parse(m.group(2)!));
  return (phrase: param, nth: 0);
}

/// Where the [nth] appearance of [phrase] starts in [text]; the first one when
/// the text no longer has that many, -1 when it has none.
int nthIndexOf(String text, String phrase, int nth) {
  if (phrase.isEmpty) return -1;
  final first = text.indexOf(phrase);
  var at = first;
  for (var i = 0; i < nth && at >= 0; i++) {
    at = text.indexOf(phrase, at + phrase.length);
  }
  return at >= 0 ? at : first;
}

/// The blanks a set of tapped word positions makes: words next to each other
/// join into one blank, and punctuation at its edges stays visible.
List<String> picksFromWords(String text, Set<int> selected) {
  final words = wordsOf(text);
  final sorted = selected.where((i) => i >= 0 && i < words.length).toList()..sort();
  final out = <String>[];
  var i = 0;
  while (i < sorted.length) {
    var j = i;
    while (j + 1 < sorted.length && sorted[j + 1] == sorted[j] + 1) {
      j++;
    }
    var s = words[sorted[i]].start, e = words[sorted[j]].end;
    while (s < e && _punct.contains(text[s])) {
      s++;
    }
    while (e > s && _punct.contains(text[e - 1])) {
      e--;
    }
    if (e > s) {
      final phrase = text.substring(s, e);
      var nth = 0;
      for (var at = text.indexOf(phrase); at >= 0 && at < s; at = text.indexOf(phrase, at + phrase.length)) {
        nth++;
      }
      out.add(pickParam(phrase, nth));
    }
    i = j + 1;
  }
  return out;
}

/// The word positions the picked [params] cover in [text] (to show them
/// chosen again).
Set<int> wordsFromPicks(String text, Iterable<String> params) {
  final words = wordsOf(text);
  final out = <int>{};
  for (final p in params.expand(splitPicks)) {
    final pick = parsePick(p);
    final at = nthIndexOf(text, pick.phrase, pick.nth);
    if (at < 0) continue;
    final end = at + pick.phrase.length;
    for (var i = 0; i < words.length; i++) {
      if (words[i].start < end && words[i].end > at) out.add(i);
    }
  }
  return out;
}

/// Between the blanks of one card that hides several («همه در یک کارت»).
const pickJoin = '';

/// The single blanks a card's [param] holds (one, or several joined).
List<String> splitPicks(String param) => param.split(pickJoin).where((p) => p.isNotEmpty).toList();

/// A cloze card hiding the blank(s) [param] (see [pickParam], [pickJoin]) of
/// [text].
OwnCard? _cloze(String id, String format, String text, String param) {
  final spans = <(int, int)>[];
  for (final one in splitPicks(param)) {
    final pick = parsePick(one);
    final at = nthIndexOf(text, pick.phrase, pick.nth);
    if (pick.phrase.trim().isEmpty || at < 0) continue;
    final end = at + pick.phrase.length;
    if (spans.any((s) => at < s.$2 && end > s.$1)) continue;
    spans.add((at, end));
  }
  if (spans.isEmpty) return null;
  spans.sort((a, b) => a.$1.compareTo(b.$1));
  final parts = <ReviewClozePart>[];
  var i = 0;
  for (final (a, e) in spans) {
    if (a > i) parts.add(ReviewClozePart(text: text.substring(i, a), blank: false));
    parts.add(ReviewClozePart(text: text.substring(a, e), blank: true));
    i = e;
  }
  if (i < text.length) parts.add(ReviewClozePart(text: text.substring(i), blank: false));
  return OwnCard(id: id, format: format, param: param, kind: ReviewKind.cloze, cloze: parts);
}

OwnCard? _basic(String id, String format, String param, String front, String back, {String image = ''}) {
  if (front.trim().isEmpty || back.trim().isEmpty) return null;
  return OwnCard(id: id, format: format, param: param, kind: ReviewKind.basic, front: front.trim(), back: back.trim(), image: image);
}

/// The params a multi format makes cards for, in order.
List<String> _multiParams(OwnBlock b, String format) {
  switch (format) {
    case 'next':
      final steps = b.items.map(plainText).toList();
      return [
        for (var i = 0; i + 1 < steps.length; i++)
          if (steps[i].isNotEmpty && steps[i + 1].isNotEmpty) '$i'
      ];
    case 'each':
      return [
        for (var i = 0; i < b.items.length; i++)
          if (_split(b.items[i]) != null) '$i'
      ];
    case 'lines':
      return [
        for (var i = 0; i < b.items.length; i++)
          if (plainText(b.items[i]).isNotEmpty) '$i'
      ];
    case 'rows':
      return [
        for (var r = 1; r < b.rows.length; r++)
          if (b.rows[r].isNotEmpty && plainText(b.rows[r][0]).isNotEmpty) '$r'
      ];
    case 'cells':
      return [
        for (var r = 1; r < b.rows.length; r++)
          for (var c = 1; c < b.rows[r].length; c++)
            if (plainText(b.rows[r][c]).isNotEmpty && plainText(b.rows[r][0]).isNotEmpty) '$r:$c',
      ];
    case 'side':
      return [
        for (var i = 0; i < b.cols.length; i++)
          if (plainText(b.cols[i].text).isNotEmpty && plainText(b.cols[i].title).isNotEmpty) '$i'
      ];
    default:
      return const [];
  }
}

(String, String)? _split(String item) {
  final t = plainText(item);
  final i = t.indexOf(':');
  if (i <= 0 || i >= t.length - 1) return null;
  return (t.substring(0, i).trim(), t.substring(i + 1).trim());
}

/// Builds the card of [format] for [param] from block [b]; null when the
/// block no longer has what the card is about.
OwnCard? buildCard(OwnBlock b, String format, String param, String id, {String heading = ''}) {
  final c = _buildCard(b, format, param, id, heading: heading);
  // A question-and-answer card from a block with a voice in its text: the
  // back plays the student's own explanation.
  if (c != null && c.kind == ReviewKind.basic && c.audio.isEmpty && c.image.isEmpty) {
    for (final m in b.inlineMedia) {
      if (m is InlineVoice) return c.copyWith(audio: m.key);
    }
  }
  return c;
}

OwnCard? _buildCard(OwnBlock b, String format, String param, String id, {String heading = ''}) {
  final ctx = heading.isEmpty ? '' : '$heading: ';
  switch (format) {
    case 'term':
      return _basic(id, format, '', '${plainText(b.term)} یعنی چی؟', plainText(b.text));
    case 'meaning':
      return _basic(id, format, '', '«${plainText(b.text)}»\nاسمش چیه؟', plainText(b.term));
    case 'pick':
      return _cloze(id, format, pickText(b), param);
    case 'qa':
      return _basic(id, format, param, param, plainText(b.text));
    case 'name':
      return _basic(id, format, '', '${plainText(b.sub)} چیه؟', plainText(b.text));
    case 'next':
      final i = int.tryParse(param) ?? -1;
      if (i < 0 || i + 1 >= b.items.length) return null;
      return _basic(id, format, param, '$ctxبعد از «${plainText(b.items[i])}» چی میاد؟', plainText(b.items[i + 1]));
    case 'order':
      final steps = b.items.map(plainText).where((s) => s.isNotEmpty).toList();
      if (steps.length < 2) return null;
      // A steady shuffle: the same block always asks in the same order.
      int h(String x) => x.codeUnits.fold(7, (a, u) => (a * 31 + u) % 9973);
      final mixed = [...steps]..sort((a, c) => h(a).compareTo(h(c)));
      if (mixed.join() == steps.join()) mixed.insert(0, mixed.removeLast());
      return _basic(id, format, '', '$ctxاین‌ها رو به ترتیب بگو:\n${mixed.join('، ')}', steps.join(' ← '));
    case 'each':
      final i = int.tryParse(param) ?? -1;
      if (i < 0 || i >= b.items.length) return null;
      final parts = _split(b.items[i]);
      if (parts == null) return null;
      return _basic(id, format, param, '$ctx«${parts.$1}» چیه؟', parts.$2);
    case 'all':
      final items = b.items.map(plainText).where((s) => s.isNotEmpty).toList();
      if (items.isEmpty) return null;
      final topic = b.label.isNotEmpty ? b.label : (heading.isNotEmpty ? heading : 'این فهرست');
      return _basic(id, format, '', '«$topic» ${items.length} تا مورد داره؛ همه‌شو بگو.', items.join('\n'));
    case 'lines':
      final i = int.tryParse(param) ?? -1;
      if (i < 0 || i >= b.items.length) return null;
      final line = b.items[i];
      final bold = RegExp(r'\*\*(.+?)\*\*').firstMatch(line);
      if (bold != null) return _cloze(id, format, plainText(line), bold.group(1)!.trim())?.copyWithParam(param);
      final words = wordsOf(plainText(line));
      if (words.length < 3) return _basic(id, format, param, '$ctxخلاصه، خط ${i + 1}', plainText(line));
      // No bold word: hide the last word or two.
      final hide = plainText(line).substring(words[words.length - (words.length > 6 ? 2 : 1)].start);
      return _cloze(id, format, plainText(line), hide)?.copyWithParam(param);
    case 'rows':
      final r = int.tryParse(param) ?? -1;
      if (r < 1 || r >= b.rows.length || b.rows.isEmpty) return null;
      final head = b.rows[0], row = b.rows[r];
      final back = [
        for (var c = 1; c < row.length; c++)
          if (plainText(row[c]).isNotEmpty) '${c < head.length ? plainText(head[c]) : ''}: ${plainText(row[c])}',
      ].join('\n');
      return _basic(id, format, param, '${plainText(row[0])}؟', back);
    case 'cells':
      final rc = param.split(':');
      final r = int.tryParse(rc.first) ?? -1, c = int.tryParse(rc.last) ?? -1;
      if (r < 1 || r >= b.rows.length || c < 1 || c >= b.rows[r].length) return null;
      final col = c < b.rows[0].length ? plainText(b.rows[0][c]) : '';
      return _basic(id, format, param, '${plainText(b.rows[r][0])}، $col؟', plainText(b.rows[r][c]));
    case 'side':
      final i = int.tryParse(param) ?? -1;
      if (i < 0 || i >= b.cols.length || b.cols.length < 2) return null;
      final names = b.cols.map((c) => plainText(c.title)).join(' یا ');
      return _basic(id, format, param, 'این مال کدومه؟ ($names)\n«${plainText(b.cols[i].text)}»', plainText(b.cols[i].title));
    case 'diff':
      if (b.cols.length < 2) return null;
      return _basic(id, format, '', 'فرق ${b.cols.map((c) => '«${plainText(c.title)}»').join(' و ')} چیه؟',
          b.cols.map((c) => '${plainText(c.title)}: ${plainText(c.text)}').join('\n'));
    case 'explain':
      if (b.audio.isEmpty) return null;
      final topic = plainText(b.label).isNotEmpty ? plainText(b.label) : (heading.isNotEmpty ? heading : 'این قسمت');
      final back = plainText(b.text).isNotEmpty ? plainText(b.text) : 'ویس خودت رو گوش بده و ببین چقدرش رو گفتی.';
      final c = _basic(id, format, '', '«$topic» رو بلند توضیح بده.', back);
      return c == null ? null : OwnCard(id: c.id, format: c.format, param: '', kind: c.kind, front: c.front, back: c.back, audio: b.audio);
    case 'choice':
      final q = b.text.trim();
      final right = b.answer;
      if (q.isEmpty || right == null || right < 0 || right >= b.items.length || b.items[right].trim().isEmpty) return null;
      // Empty options drop out; the right one keeps its place among the rest.
      final options = <String>[];
      var correct = -1;
      for (var i = 0; i < b.items.length; i++) {
        if (b.items[i].trim().isEmpty) continue;
        if (i == right) correct = options.length;
        options.add(b.items[i].trim());
      }
      if (options.length < 2) return null;
      return OwnCard(id: id, format: format, param: '', kind: ReviewKind.choice, front: q, options: options, correct: correct, note: b.sub.trim());
    case 'caption':
      if (b.image.isEmpty) return null;
      return _basic(id, format, '', 'این عکس چیه؟', plainText(b.sub), image: b.image);
    default:
      return null;
  }
}

extension on OwnCard {
  OwnCard copyWithParam(String p) => copyWith(param: p);
}

/// The param of the one card that asks every box on a picture.
const boxesTogether = 'all';

/// Whether [b]'s cards of [format] are one card asking all its blanks or
/// boxes («همه در یک کارت»).
bool cardsTogether(OwnBlock b, CardFormat format) => b.cards.any((c) =>
    c.format == format.key && (format.input == FormatInput.boxes ? c.param == boxesTogether : c.param.contains(pickJoin)));

/// The cards [format] makes from [b] now. [picks] are the hidden words (pick),
/// [question] the student's question (qa), [boxes] the boxes on the picture
/// (in percents). Ids are reused where the block already had the same card.
List<OwnCard> makeCards(
  OwnBlock b,
  CardFormat format, {
  String heading = '',
  List<String> picks = const [],
  String question = '',
  List<ReviewMask> boxes = const [],
  bool together = false,
}) {
  final old = {for (final c in b.cards.where((c) => c.format == format.key)) c.param: c.id};
  String idFor(String param) => old[param] ?? newOwnId();
  switch (format.input) {
    case FormatInput.pick:
      if (together && picks.length > 1) {
        final all = picks.join(pickJoin);
        final c = _cloze(idFor(all), format.key, pickText(b), all);
        return c == null ? const [] : [c];
      }
      return [
        for (final w in picks)
          if (_cloze(idFor(w), format.key, pickText(b), w) case final c?) c,
      ];
    case FormatInput.question:
      final c = buildCard(b, format.key, question.trim(), idFor(question.trim()), heading: heading);
      return c == null ? const [] : [c];
    case FormatInput.boxes:
      final image = b.picture;
      if (image.isEmpty || boxes.isEmpty) return const [];
      if (together && boxes.length > 1) {
        return [
          OwnCard(
            id: idFor(boxesTogether),
            format: format.key,
            param: boxesTogether,
            kind: ReviewKind.occlusion,
            image: image,
            masks: [for (final m in boxes) ReviewMask(x: m.x, y: m.y, w: m.w, h: m.h, label: m.label, target: true)],
          ),
        ];
      }
      return [
        for (var i = 0; i < boxes.length; i++)
          OwnCard(
            id: idFor('$i'),
            format: format.key,
            param: '$i',
            kind: ReviewKind.occlusion,
            image: image,
            masks: [
              for (var j = 0; j < boxes.length; j++)
                ReviewMask(x: boxes[j].x, y: boxes[j].y, w: boxes[j].w, h: boxes[j].h, label: boxes[j].label, target: i == j),
            ],
          ),
      ];
    case FormatInput.none:
      if (format.multi) {
        return [
          for (final p in _multiParams(b, format.key))
            if (buildCard(b, format.key, p, idFor(p), heading: heading) case final c?) c,
        ];
      }
      final c = buildCard(b, format.key, '', idFor(''), heading: heading);
      return c == null ? const [] : [c];
  }
}

/// After the student edits a block, its cards follow: the same formats and
/// picks, rebuilt from the new text. Cards whose source is gone drop out.
List<OwnCard> rebuildCards(OwnBlock b, {String heading = ''}) {
  final asks = {for (final c in b.cards) if (c.ask.isNotEmpty) c.id: c.ask};
  return [for (final c in _rebuild(b, heading)) asks[c.id] == null ? c : c.withAsk(asks[c.id]!)];
}

List<OwnCard> _rebuild(OwnBlock b, String heading) {
  final out = <OwnCard>[];
  final done = <String>{};
  for (final c in b.cards) {
    final f = formatByKey(b.type, c.format);
    if (f == null) {
      // A card that came with a copied block keeps its own faces.
      if (c.format == 'copy') out.add(c);
      continue;
    }
    if (f.input == FormatInput.boxes) {
      // Boxes stay where the student drew them.
      out.add(OwnCard(id: c.id, format: c.format, param: c.param, kind: c.kind, image: b.picture, masks: c.masks));
      continue;
    }
    if (f.multi && f.input == FormatInput.none) {
      if (done.add(f.key)) out.addAll(makeCards(b, f, heading: heading));
      continue;
    }
    final rebuilt = buildCard(b, c.format, c.param, c.id, heading: heading);
    if (rebuilt != null) out.add(rebuilt);
  }
  return out;
}

/// Whether a card's answer really changed, not just a typo fixed: the student
/// is asked once whether to start it over.
bool answerChanged(String before, String after) {
  final a = before.trim(), b = after.trim();
  if (a == b) return false;
  final d = _distance(a, b);
  return d > 2 && d > (a.length * 0.15);
}

int _distance(String a, String b) {
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      cur[j] = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost].reduce((x, y) => x < y ? x : y);
    }
    prev = cur;
  }
  return prev[b.length];
}

/// Splits pasted text into blocks: lines starting with «-» become a list,
/// lines starting with «۱.» or «1.» become steps, other paragraphs text.
List<OwnBlock> blocksFromPaste(String text) {
  final out = <OwnBlock>[];
  final listRe = RegExp(r'^\s*[-•*]\s+');
  final stepRe = RegExp(r'^\s*[0-9۰-۹]+[.)]\s*');
  OwnBlock? current;
  for (final raw in text.split(RegExp(r'\r?\n'))) {
    final line = raw.trimRight();
    if (line.trim().isEmpty) {
      current = null;
      continue;
    }
    final OwnBlockType kind;
    final String content;
    if (listRe.hasMatch(line)) {
      kind = OwnBlockType.ul;
      content = line.replaceFirst(listRe, '');
    } else if (stepRe.hasMatch(line)) {
      kind = OwnBlockType.steps;
      content = line.replaceFirst(stepRe, '');
    } else {
      kind = OwnBlockType.p;
      content = line.trim();
    }
    if (current != null && current.type == kind) {
      if (kind == OwnBlockType.p) {
        current.text = '${current.text} $content';
      } else {
        current.items.add(content);
      }
      continue;
    }
    current = kind == OwnBlockType.p ? OwnBlock(type: kind, text: content) : OwnBlock(type: kind, items: [content]);
    out.add(current);
  }
  return out;
}

/// The word positions of [text] that [selection] (text selected on the
/// screen while reading) covers: the whole piece where it is found as is,
/// else each selected word on its own. Empty when nothing matches.
Set<int> selectedWords(String text, String selection) {
  final sel = selection.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (sel.isEmpty) return {};
  final words = wordsOf(text);
  final flat = text.replaceAll(RegExp(r'\s'), ' ');
  final at = flat.indexOf(sel);
  if (at >= 0) {
    final end = at + sel.length;
    return {
      for (var i = 0; i < words.length; i++)
        if (words[i].start < end && words[i].end > at) i
    };
  }
  String bare(String w) => w.split('').where((c) => !_punct.contains(c)).join();
  final out = <int>{};
  for (final piece in sel.split(' ').map(bare).where((p) => p.isNotEmpty)) {
    for (var i = 0; i < words.length; i++) {
      if (!out.contains(i) && bare(words[i].word) == piece) {
        out.add(i);
        break;
      }
    }
  }
  return out;
}

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:simo_learn/features/notes/binders.dart';
import 'package:simo_learn/features/notes/card_limits.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_auto_cards.dart';
import 'package:simo_learn/features/notes/own_card_formats.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/notes/binder_screen.dart';
import 'package:simo_learn/presentation/screens/notes/card_limit_sheet.dart';
import 'package:simo_learn/presentation/screens/notes/card_sheet_parts.dart';
import 'package:simo_learn/presentation/screens/notes/free_card_sheet.dart' show FreeCardKind, blankGroups;
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/box_draw_screen.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_block_view.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_reorder_screen.dart' show ownTypeSwatch;
import 'package:simo_learn/presentation/widgets/math_text.dart';
import 'package:simo_learn/presentation/widgets/net_image.dart';
import 'package:simo_learn/presentation/screens/premium/index.dart' show openPremium;
import 'package:simo_learn/presentation/widgets/notice_card.dart';
import 'package:simo_learn/presentation/widgets/re_button.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';

Future<T?> _sheet<T>(BuildContext context, Widget Function(BuildContext) builder) => showModalBottomSheet<T>(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom), child: builder(context)),
      ),
    );

class _Grab extends StatelessWidget {
  const _Grab();

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
            width: 40,
            height: 5,
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(9))),
      );
}

/// A block filled with its example, for previews.
OwnBlock sampleBlock(OwnBlockType t) => switch (t) {
      OwnBlockType.h2 => OwnBlock(type: t, text: 'تیتر بخش'),
      OwnBlockType.p => OwnBlock(type: t, text: 'یه پاراگراف معمولی که توش می‌نویسی و ==هایلایت== می‌کنی.'),
      OwnBlockType.def => OwnBlock(type: t, term: 'واژه', text: 'یعنی معنی کوتاهش.'),
      OwnBlockType.key => OwnBlock(type: t, text: 'فرمول یا جمله مهم', sub: 'توضیح کوتاه'),
      OwnBlockType.tip => OwnBlock(type: t, text: 'یه نکته که نباید یادت بره.'),
      OwnBlockType.warn => OwnBlock(type: t, text: 'جایی که تو تست گول می‌خوری.'),
      OwnBlockType.steps => OwnBlock(type: t, items: ['قدم اول', 'قدم دوم']),
      OwnBlockType.ul => OwnBlock(type: t, items: ['مورد اول', 'مورد دوم', 'مورد سوم']),
      OwnBlockType.summary => OwnBlock(type: t, items: ['اولی', 'دومی']),
      OwnBlockType.figure => OwnBlock(type: t, sub: 'زیرنویس عکس'),
      OwnBlockType.table => OwnBlock(type: t, rows: [
          ['این', 'اون'],
          ['۱', '۲'],
        ]),
      OwnBlockType.compare => OwnBlock(type: t, cols: [OwnCol(title: 'هوازی', text: '۳۰ ATP'), OwnCol(title: 'بی‌هوازی', text: '۲ ATP')]),
      OwnBlockType.voice => OwnBlock(type: t, audio: 'sample', secs: 84, wave: const [20, 60, 35, 80, 45, 70, 30, 55, 90, 40, 65, 25], text: 'توضیح خودم'),
      OwnBlockType.test => OwnBlock(type: t, text: 'کدوم درسته؟', items: ['اولی', 'دومی', 'سومی'], answer: 1),
    };

/// A block drawn small, as in the «بلاک تازه» sheet.
class BlockThumb extends StatelessWidget {
  const BlockThumb(this.type, {super.key, this.height = 76});

  final OwnBlockType type;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(13),
      child: SizedBox(
        height: height,
        child: KitPaper(
          child: IgnorePointer(
            child: OverflowBox(
              alignment: AlignmentDirectional.topEnd,
              maxWidth: 230,
              minHeight: 0,
              maxHeight: double.infinity,
              child: Transform.scale(
                scale: 0.46,
                alignment: AlignmentDirectional.topEnd.resolve(TextDirection.rtl),
                child: SizedBox(
                  width: 230,
                  child: Padding(padding: const EdgeInsets.all(12), child: OwnBlockView(block: sampleBlock(type), editing: false)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// «چی اضافه کنم؟»: every block type, drawn small.
Future<OwnBlockType?> showAddBlockSheet(BuildContext context) => _sheet<OwnBlockType>(
      context,
      (context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          const NText('چی اضافه کنم؟', size: 18, weight: 1000),
          const NText('رنگ و شکل خودش درست میشه؛ تو فقط بنویس.', size: 12.5, weight: 600, color: AppColors.gray),
          const SizedBox(height: 14),
          Flexible(
            child: SingleChildScrollView(
              child: LayoutBuilder(builder: (context, c) {
                final w = (c.maxWidth - 18) / 3;
                return Wrap(spacing: 9, runSpacing: 9, children: [
                  for (final t in OwnBlockType.values.where((t) => t.addable))
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(t),
                      child: Container(
                        width: w,
                        padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
                        decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(18)),
                        child: Column(children: [
                          BlockThumb(t),
                          const SizedBox(height: 6),
                          NText(t.label, size: 13, weight: 900, align: TextAlign.center, maxLines: 1),
                        ]),
                      ),
                    ),
                ]);
              }),
            ),
          ),
        ]),
      ),
    );

/// What the student chose in the card sheet.
class CardChoice {
  const CardChoice(this.format, {this.question = '', this.picks = const [], this.boxes = const [], this.together = false});

  final CardFormat format;
  final String question;

  /// «جای خالی»: the words to hide, as the card maker takes them.
  final List<String> picks;

  /// A picture's hidden places (برچسب‌ها).
  final List<ReviewMask> boxes;

  /// «همه در یک کارت»: one card asking every blank or برچسب.
  final bool together;
}

/// «از این … کارت بساز»: every kind of card is made the same way, in this one
/// sheet, which looks and works like «کارت تازه» on the flashcards tab: pick
/// the kind, fill in what it needs (a question, the words to hide, the
/// برچسب‌ها on the picture), flip through the cards, «بذارش تو جعبه».
/// [removed] collects the ids of the block's cards the student took out
/// while the sheet was open (they can bring one back before closing it).
/// [words] opens «جای خالی» with those words already chosen (text selected
/// while reading). [limits] are the free card limits, for the gold hint.
Future<CardChoice?> showCardFormatSheet(BuildContext context, OwnBlock block,
        {String heading = '', Set<String>? removed, Set<int>? words, Map<String, FreeCardLimit> limits = const {}}) =>
    _sheet<CardChoice>(
        context, (context) => _CardFormatSheet(block: block, heading: heading, removed: removed ?? {}, words: words, limits: limits));

class _CardFormatSheet extends StatefulWidget {
  const _CardFormatSheet({required this.block, required this.heading, required this.removed, required this.words, required this.limits});

  final OwnBlock block;
  final String heading;
  final Set<String> removed;
  final Set<int>? words;
  final Map<String, FreeCardLimit> limits;

  @override
  State<_CardFormatSheet> createState() => _CardFormatSheetState();
}

class _CardFormatSheetState extends State<_CardFormatSheet> {
  // Only the kinds this block can make a card of; [showCardFormatSheet] is
  // never opened for a block without any.
  late final List<CardFormat> _formats = usableFormats(widget.block, heading: widget.heading);
  late int _index = widget.words == null ? 0 : math.max(0, _formats.indexWhere((f) => f.input == FormatInput.pick));
  bool _flipped = false;
  int _at = 0;
  late bool _together = cardsTogether(widget.block, _formats[_index]);
  final _question = TextEditingController();

  OwnBlock get _b => widget.block;
  CardFormat get _f => _formats[_index];
  String get _text => pickText(_b);

  /// «جای خالی»: chosen words, by position in [pickText]; starts with the
  /// selected text, else the blanks the block's cards already have.
  late Set<int> _picked = widget.words ??
      wordsFromPicks(_text, _b.cards.where((c) => _formats.any((f) => f.input == FormatInput.pick && f.key == c.format)).map((c) => c.param)).toSet();

  /// The picture's برچسب‌ها, drawn on their own screen; starts with the card's.
  late List<ReviewMask> _boxes =
      _b.cards.where((c) => _formats.any((f) => f.input == FormatInput.boxes && f.key == c.format)).firstOrNull?.masks ?? const [];

  Future<void> _draw() async {
    final url = _b.pictureUrl;
    if (url == null) return;
    final drawn = await Navigator.of(context)
        .push<BoxDrawResult>(MaterialPageRoute(builder: (_) => BoxDrawScreen(imageUrl: url, initial: _boxes, askMode: true, together: _together)));
    if (drawn != null && mounted) {
      setState(() {
        _boxes = drawn.masks;
        _together = drawn.together;
        _at = 0;
        _flipped = false;
      });
    }
  }

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  List<String> get _picks => picksFromWords(_text, _picked);

  /// How many blanks or برچسب‌ها there are (for «همه در یک کارت»).
  int get _parts => switch (_f.input) {
        FormatInput.pick => _picks.length,
        FormatInput.boxes => _boxes.length,
        _ => 0,
      };

  /// The cards «بذارش تو جعبه» would make now.
  List<OwnCard> get _cards => switch (_f.input) {
        FormatInput.pick => makeCards(_b, _f, picks: _picks, together: _together),
        FormatInput.boxes => makeCards(_b, _f, boxes: _boxes, together: _together),
        FormatInput.question => makeCards(_b, _f, question: _question.text),
        FormatInput.none => makeCards(_b, _f, heading: widget.heading),
      };

  /// Which free limit the cards count against.
  FreeCardKind? get _kind => switch (_f.input) {
        FormatInput.pick => FreeCardKind.blank,
        FormatInput.boxes => FreeCardKind.picture,
        FormatInput.question => FreeCardKind.question,
        FormatInput.none => FreeCardKind.values.where((k) => k.serverKind == _cards.firstOrNull?.kind.name).firstOrNull,
      };

  /// What is still missing before cards can be made.
  String? get _missing => switch (_f.input) {
        FormatInput.pick => 'یه کلمه انتخاب کن',
        FormatInput.boxes => 'اول روی عکس برچسب بچسبون',
        FormatInput.question => 'سوالت رو بنویس',
        FormatInput.none => null,
      };

  void _pick(int i) => setState(() {
        _picked = {..._picked};
        if (!_picked.remove(i)) _picked.add(i);
        _at = 0;
        _flipped = false;
      });

  @override
  Widget build(BuildContext context) {
    final cards = _cards;
    final kind = _kind;
    final limit = kind == null ? null : widget.limits[kind.serverKind];
    final cta = cards.length > 1 ? '${faNum(cards.length)} کارت بذار تو جعبه' : 'بذارش تو جعبه';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          Row(children: [
            Expanded(child: NText('از این ${_b.type.label} کارت بساز', size: 18, weight: 1000, maxLines: 1)),
            Semantics(
              button: true,
              label: 'بستن',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(color: AppColors.gray1, shape: BoxShape.circle),
                  child: const Icon(Icons.close_rounded, size: 20, color: AppColors.black1),
                ),
              ),
            ),
          ]),
          if (_b.cards.isNotEmpty) ...[
            const SizedBox(height: 12),
            _MadeCards(
              cards: _b.cards,
              removed: widget.removed,
              onToggle: (c) => setState(() => widget.removed.contains(c.id) ? widget.removed.remove(c.id) : widget.removed.add(c.id)),
            ),
          ],
          const SizedBox(height: 14),
          if (_formats.length > 1)
            CardKindBar(
              items: [
                for (final f in _formats)
                  (
                    icon: switch (f.input) {
                      FormatInput.pick => Icons.space_bar_rounded,
                      FormatInput.question => Icons.help_outline_rounded,
                      FormatInput.boxes => Icons.image_outlined,
                      FormatInput.none => null,
                    },
                    name: f.label.replaceAll('←', 'بعد'),
                    label: (Color c) => FormatName(f.label, size: 12.5, weight: 900, color: c),
                  ),
              ],
              index: _index,
              onChanged: (i) => setState(() {
                _index = i;
                _together = cardsTogether(_b, _formats[i]);
                _at = 0;
                _flipped = false;
              }),
            )
          else
            Center(child: FormatName(_f.label, size: 13.5, weight: 900)),
          if (_f.hint.isNotEmpty) ...[
            const SizedBox(height: 6),
            NText(_f.hint, size: 12, weight: 600, color: AppColors.gray, align: TextAlign.center),
          ],
          if (kind != null && CardsLeftHint.shows(limit)) ...[
            const SizedBox(height: 10),
            CardsLeftHint(kind: kind, limit: limit, onPremium: () => openPremium(context, source: 'cards')),
          ],
          ..._input(),
          const SizedBox(height: 14),
          _preview(cards),
          if (_parts > 1) ...[
            const SizedBox(height: 10),
            TogetherSwitch(
              on: _together,
              count: _parts,
              what: _f.input == FormatInput.pick ? 'جای خالی' : 'برچسب',
              onChanged: (v) => setState(() {
                _together = v;
                _at = 0;
                _flipped = false;
              }),
            ),
          ],
          const SizedBox(height: 16),
          if (cards.isEmpty && _missing != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: NText(_missing!, size: 12, weight: 700, color: AppColors.gray, align: TextAlign.center, maxLines: 1),
            ),
          ReButton(
            text: cta,
            onPressed: cards.isEmpty
                ? null
                : () => Navigator.of(context).pop(CardChoice(
                      _f,
                      question: _question.text.trim(),
                      picks: _f.input == FormatInput.pick ? _picks : const [],
                      boxes: _f.input == FormatInput.boxes ? _boxes : const [],
                      together: _together && _parts > 1,
                    )),
          ),
        ]),
      ),
    );
  }

  List<Widget> _input() {
    switch (_f.input) {
      case FormatInput.question:
        return [
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(18), border: Border.all(color: const ThemeColor(0xFFDADDE3, 0xFF2A3152))),
            child: TextField(
              controller: _question,
              autofocus: true,
              textDirection: TextDirection.rtl,
              style: Kit.style(size: 14.5, weight: 700, height: 1.7),
              decoration: InputDecoration(
                  border: InputBorder.none, hintText: 'سوالت رو بنویس؛ جوابش همین بلاکه', hintStyle: Kit.style(size: 14, color: Kit.ghost, height: 1.7)),
              onChanged: (_) => setState(() {}),
            ),
          ),
        ];
      case FormatInput.pick:
        final words = wordsOf(_text).map((w) => w.word).toList();
        final groups = blankGroups(_picked.where((i) => i < words.length).toSet());
        final groupOf = <int, int>{
          for (final (g, (a, b)) in groups.indexed)
            for (var j = a; j <= b; j++) j: g,
        };
        final numbered = groups.length > 1 && !_together;
        return [
          const Padding(
            padding: EdgeInsets.fromLTRB(6, 14, 6, 8),
            child: NText('روی کلمه‌ای که باید جای خالی بشه بزن', size: 12.5, weight: 800, color: AppColors.gray, maxLines: 1),
          ),
          Wrap(spacing: 6, runSpacing: 10, children: [
            for (var i = 0; i < words.length; i++)
              if (groupOf[i] == null)
                CardWord(text: words[i], picked: false, onTap: () => _pick(i))
              else if (groups[groupOf[i]!].$1 == i)
                CardWordGroup(
                  words: [for (var j = i; j <= groups[groupOf[i]!].$2; j++) words[j]],
                  number: numbered ? groupOf[i]! + 1 : null,
                  onTap: (k) => _pick(i + k),
                ),
          ]),
          if (groups.length == 1)
            SheetHint(
              groups.single.$1 == groups.single.$2 ? 'از دو جای خالی به بعد: یک کارت یا چند کارت' : 'کلمه‌های کنار هم با هم یه جای خالی می‌شن',
              icon: groups.single.$1 == groups.single.$2 ? Icons.info_outline_rounded : Icons.link_rounded,
            ),
        ];
      case FormatInput.boxes:
        final url = _b.pictureUrl;
        final n = _boxes.length;
        return [
          const SizedBox(height: 12),
          Semantics(
            button: true,
            label: n == 0 ? 'برچسب بچسبون' : 'برچسب‌ها رو عوض کن',
            child: GestureDetector(
              onTap: _draw,
              child: Container(
                height: 170,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(18)),
                child: url == null ? const Icon(Icons.image_outlined, color: AppColors.gray) : MaskedPicture(url: url, masks: _boxes, open: false, numbered: true),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: NText(n == 0 ? 'روی جاهایی که باید یادت بمونه برچسب بچسبون' : '${faNum(n)} برچسب چسبوندی',
                  size: 13, weight: 800, color: n == 0 ? AppColors.gray : AppColors.black1, maxLines: 1),
            ),
            GestureDetector(
              onTap: _draw,
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: n == 0 ? AppColors.inverse : AppColors.gray1, borderRadius: BorderRadius.circular(100)),
                child: NText(n == 0 ? 'برچسب بچسبون' : 'برچسب‌ها رو عوض کن', size: 12.5, weight: 900, color: n == 0 ? Colors.white : AppColors.black1, maxLines: 1),
              ),
            ),
          ]),
        ];
      case FormatInput.none:
        return const [];
    }
  }

  /// The cards as they show in review: a stack with «کارت ۱ از ۳» when
  /// there are several; a tap flips the one on top.
  Widget _preview(List<OwnCard> cards) {
    final at = cards.isEmpty ? 0 : _at.clamp(0, cards.length - 1);
    final many = cards.length > 1;
    final card = cards.isEmpty ? null : cards[at];
    final picture = _f.input == FormatInput.boxes && _b.pictureUrl != null;
    final height = picture ? 210.0 : 150.0;
    final Widget face;
    if (card == null) {
      face = switch (_f.input) {
        FormatInput.pick => NText(plainText(_text), size: 15, weight: 800, align: TextAlign.center, maxLines: 4, color: AppColors.gray),
        FormatInput.question => const NText('سوالی که خودت می‌نویسی', size: 16, weight: 800, align: TextAlign.center, color: AppColors.gray),
        FormatInput.boxes when picture => MaskedPicture(url: _b.pictureUrl!, masks: const [], open: true),
        _ => const NText('جاهایی که پوشیده می‌شن', size: 15, weight: 800, align: TextAlign.center, color: AppColors.gray),
      };
    } else {
      face = OwnCardFace(card: card, flipped: _flipped, pictureUrl: _b.pictureUrl, number: many ? at + 1 : null);
    }
    final label = many ? 'کارت ${faNum(at + 1)} از ${faNum(cards.length)}' : (_flipped ? 'پشت' : 'رو');
    void go(int d) => setState(() {
          _at = (at + d).clamp(0, cards.length - 1);
          _flipped = false;
        });
    return Semantics(
      button: true,
      label: 'برگردوندن کارت',
      child: GestureDetector(
        onTap: card == null ? null : () => setState(() => _flipped = !_flipped),
        child: Opacity(
          opacity: card == null ? 0.55 : 1,
          child: CardStack(
            behind: many ? math.min(cards.length - 1, 2) : 0,
            height: height,
            child: Container(
              height: height,
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
              decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(22), border: Border.all(color: Kit.blue, width: 4)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Container(width: 22, height: 5, decoration: BoxDecoration(color: Kit.blueInk, borderRadius: BorderRadius.circular(9))),
                  const Spacer(),
                  if (many) CardPageArrow(icon: Icons.chevron_left_rounded, label: 'کارت قبلی', onTap: at > 0 ? () => go(-1) : null),
                  NText(label, size: many ? 12 : 11, weight: many ? 900 : 800, color: many ? AppColors.black1 : AppColors.gray, maxLines: 1),
                  if (many) CardPageArrow(icon: Icons.chevron_right_rounded, label: 'کارت بعدی', onTap: at < cards.length - 1 ? () => go(1) : null),
                  const SizedBox(width: 4),
                  const Icon(Icons.flip_rounded, size: 15, color: AppColors.gray),
                ]),
                const SizedBox(height: 6),
                Expanded(child: Center(child: face)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// One side of a note card, as review shows it: a sentence with its blanks,
/// a picture with its برچسب‌ها, or a question; [flipped] shows the answer.
/// [number] marks the blank when several cards come from one sentence.
class OwnCardFace extends StatelessWidget {
  const OwnCardFace({super.key, required this.card, required this.flipped, this.pictureUrl, this.number, this.maxLines = 5});

  final OwnCard card;
  final bool flipped;
  final String? pictureUrl;
  final int? number;
  final int maxLines;

  static TextStyle get _clozeStyle => Kit.style(size: 16, weight: 800, height: 1.8);

  @override
  Widget build(BuildContext context) {
    if (card.kind == ReviewKind.cloze) {
      return Text.rich(
        TextSpan(children: [
          for (final p in card.cloze)
            p.blank
                ? TextSpan(
                    // Right-to-left marks keep the numbered blank in its place beside Latin words.
                    text: flipped ? ' ${p.text} ' : (number != null ? ' $rlm……${faNum(number!)}$rlm ' : ' …… '),
                    style: TextStyle(backgroundColor: flipped ? kRightSoft : const ThemeColor(0xFFFFE9DF, 0xFF3B2E39), color: flipped ? kRightInk : AppColors.primary),
                  )
                : TextSpan(children: mathSpans(p.text, _clozeStyle)),
        ]),
        textAlign: TextAlign.center,
        textDirection: TextDirection.rtl,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: _clozeStyle,
      );
    }
    if (card.kind == ReviewKind.occlusion && pictureUrl != null) {
      return OcclusionPicture(picture: NetImage(pictureUrl!, fit: BoxFit.contain), masks: card.masks, open: flipped, radius: 12);
    }
    final text = flipped ? card.answer : card.question;
    final color = flipped ? kRightInk : AppColors.black1;
    return MathText.hasMath(text)
        ? MathText(text, style: Kit.style(size: 16, weight: 900, color: color, height: 1.7), textAlign: TextAlign.center)
        : NText(text, size: 16, weight: 900, align: TextAlign.center, maxLines: maxLines, height: 1.7, color: color);
  }
}

/// The cards a block already has, each with a way to take it out of the box
/// (and bring it back while the sheet is open).
class _MadeCards extends StatelessWidget {
  const _MadeCards({required this.cards, required this.removed, required this.onToggle});

  final List<OwnCard> cards;
  final Set<String> removed;
  final ValueChanged<OwnCard> onToggle;

  @override
  Widget build(BuildContext context) {
    final left = cards.where((c) => !removed.contains(c.id)).length;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 6, 6),
      decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        NText(left > 0 ? 'تو جعبه: ${faNum(left)} کارت' : 'کارتی ازش تو جعبه نمی‌مونه', size: 12, weight: 800, color: AppColors.gray),
        for (final c in cards)
          Row(children: [
            Expanded(
              child: Text(
                c.question.replaceAll('\n', ' '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.rtl,
                style: Kit.style(size: 13.5, weight: 700, height: 1.6).copyWith(
                  color: removed.contains(c.id) ? AppColors.gray : null,
                  decoration: removed.contains(c.id) ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
            Semantics(
              button: true,
              label: removed.contains(c.id) ? 'برگردون' : 'از جعبه درش بیار',
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onToggle(c),
                child: SizedBox(
                  height: 44,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Center(
                      widthFactor: 1,
                      child: removed.contains(c.id)
                          ? const NText('برگردون', size: 12, weight: 900, maxLines: 1)
                          : const Icon(Icons.close_rounded, size: 18, color: ThemeColor(0xFF9A9AA3, 0xFF7F87A8)),
                    ),
                  ),
                ),
              ),
            ),
          ]),
      ]),
    );
  }
}

/// Where a picture comes from.
Future<ImageSource?> showImageSourceSheet(BuildContext context) => _sheet<ImageSource>(
      context,
      (context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          const NText('عکس از کجا بیاد؟', size: 18, weight: 1000),
          const SizedBox(height: 14),
          Row(children: [
            for (final (source, icon, label) in [
              (ImageSource.camera, Icons.photo_camera_outlined, 'دوربین'),
              (ImageSource.gallery, Icons.photo_library_outlined, 'گالری'),
            ]) ...[
              if (source == ImageSource.gallery) const SizedBox(width: 10),
              Expanded(
                child: Semantics(
                  button: true,
                  label: label,
                  excludeSemantics: true,
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).pop(source),
                    child: Container(
                      height: 96,
                      decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(20)),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(icon, size: 28, color: AppColors.black1),
                        const SizedBox(height: 8),
                        NText(label, size: 14, weight: 900, maxLines: 1),
                      ]),
                    ),
                  ),
                ),
              ),
            ],
          ]),
        ]),
      ),
    );

/// «سوالش رو خودم بنویسم»: the card's question in the student's words.
/// Returns the new question ('' = back to the made-up one), or null.
Future<String?> showRewordSheet(BuildContext context, OwnCard card) => _sheet<String>(context, (context) => _RewordSheet(card: card));

class _RewordSheet extends StatefulWidget {
  const _RewordSheet({required this.card});

  final OwnCard card;

  @override
  State<_RewordSheet> createState() => _RewordSheetState();
}

class _RewordSheetState extends State<_RewordSheet> {
  late final _text = TextEditingController(text: widget.card.front);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const _Grab(),
        const NText('سوال کارت', size: 18, weight: 1000),
        const NText('هر جور خودت راحتی بپرس؛ جواب و سابقه مرورش همونه.', size: 12.5, weight: 600, color: AppColors.gray),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(18)),
          child: TextField(
            controller: _text,
            autofocus: true,
            maxLines: null,
            maxLength: 300,
            textDirection: TextDirection.rtl,
            style: Kit.style(size: 14.5, weight: 700, height: 1.7),
            decoration:
                InputDecoration(border: InputBorder.none, counterText: '', hintText: 'سوال', hintStyle: Kit.style(size: 14, color: Kit.ghost, height: 1.7)),
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(height: 8),
        NText('جواب: ${widget.card.answer.replaceAll('\n', '، ')}', size: 12.5, weight: 700, color: kRightInk, maxLines: 3),
        const SizedBox(height: 14),
        ReButton(text: 'ذخیره', onPressed: _text.text.trim().isEmpty ? null : () => Navigator.of(context).pop(_text.text.trim())),
        if (widget.card.ask.isNotEmpty)
          TextButton(
            onPressed: () => Navigator.of(context).pop(''),
            child: const NText('برگرده به سوال خودکار', size: 12.5, weight: 800, color: AppColors.gray),
          ),
      ]),
    );
  }
}

/// A row with a check box, for sheets where several things are chosen.
class _PickRow extends StatelessWidget {
  const _PickRow({super.key, required this.on, required this.title, required this.sub, required this.onTap, this.end});

  final bool on;
  final String title;
  final String sub;
  final VoidCallback onTap;
  final Widget? end;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      checked: on,
      label: '$title، $sub',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            Icon(on ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, size: 24, color: on ? AppColors.black1 : AppColors.gray),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                NText(title, size: 13.5, weight: 800, maxLines: 2, height: 1.6),
                NText(sub, size: 11.5, weight: 600, color: AppColors.gray, maxLines: 1),
              ]),
            ),
            if (end != null) ...[const SizedBox(width: 8), end!],
          ]),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, {required this.color, this.ink = AppColors.black1});

  final String text;
  final Color color, ink;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(100)),
        child: NText(text, size: 11, weight: 900, color: ink, maxLines: 1),
      );
}

/// After «تمام»: [cards] (already up the box) answer differently now. Returns
/// the ids to review from the start; null when it's closed.
Future<Set<String>?> showStartOverSheet(BuildContext context, List<({String id, String title, int level})> cards) {
  final picked = {for (final c in cards) c.id};
  return _sheet<Set<String>>(
    context,
    (context) => StatefulBuilder(
      builder: (context, setState) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          NText(cards.length == 1 ? 'جواب یک کارت تغییر کرده است' : 'جواب ${faNum(cards.length)} کارت تغییر کرده است', size: 18, weight: 1000, maxLines: 2),
          NText(cards.length == 1 ? 'اگر می‌خواهید از اول مرور شود، علامتش را نگه دارید.' : 'کدام‌ها را از اول مرور می‌کنید؟',
              size: 12.5, weight: 600, color: AppColors.gray, height: 1.8),
          const SizedBox(height: 6),
          Flexible(
            child: SingleChildScrollView(
              child: Column(children: [
                for (final (i, c) in cards.indexed) ...[
                  if (i > 0) const Divider(color: AppColors.gray2, height: 1),
                  _PickRow(
                    on: picked.contains(c.id),
                    title: c.title,
                    sub: c.level >= 5 ? 'در «یاد گرفتم» است' : 'در خانهٔ ${faNum(c.level)} جعبه است',
                    onTap: () => setState(() => picked.remove(c.id) || picked.add(c.id)),
                  ),
                ],
              ]),
            ),
          ),
          const SizedBox(height: 10),
          ReButton(text: 'تمام', onPressed: () => Navigator.of(context).pop(picked)),
        ]),
      ),
    ),
  );
}

/// «کدام بخش‌ها کارت شوند؟»: blocks without a card, several at once.
/// Returns the ids of the chosen blocks.
Future<Set<String>?> showBlockPickSheet(BuildContext context, List<AutoCards> options) {
  final picked = <String>{};
  return _sheet<Set<String>>(
    context,
    (context) => StatefulBuilder(builder: (context, setState) {
      final all = picked.length == options.length;
      final cards = options.where((o) => picked.contains(o.block.id)).fold(0, (n, o) => n + o.cards.length);
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          Row(children: [
            const Expanded(child: NText('کدام بخش‌ها کارت شوند؟', size: 18, weight: 1000, maxLines: 1)),
            TextButton(
              onPressed: () => setState(() => all ? picked.clear() : picked.addAll(options.map((o) => o.block.id))),
              child: NText(all ? 'هیچ‌کدام' : 'انتخاب همه', size: 13, weight: 900, color: AppColors.primary, maxLines: 1),
            ),
          ]),
          Flexible(
            child: SingleChildScrollView(
              child: Column(children: [
                for (final (i, o) in options.indexed) ...[
                  if (i > 0) const Divider(color: AppColors.gray2, height: 1),
                  _PickRow(
                    key: ValueKey('pick-${o.block.id}'),
                    on: picked.contains(o.block.id),
                    title: o.title,
                    sub: '${faNum(o.cards.length)} کارت، ${o.kind}',
                    end: _Tag(o.block.type.label, color: ownTypeSwatch(o.block.type)),
                    onTap: () => setState(() => picked.remove(o.block.id) || picked.add(o.block.id)),
                  ),
                ],
              ]),
            ),
          ),
          const SizedBox(height: 6),
          const NText('برای متن ساده، هنگام خواندن آن را به چپ بکشید و کلمه‌ها را خودتان انتخاب کنید.', size: 11.5, weight: 600, color: AppColors.gray, height: 1.8),
          const SizedBox(height: 10),
          ReButton(text: cards == 0 ? 'بخش‌ها را انتخاب کنید' : 'ساخت ${faNum(cards)} کارت', onPressed: cards == 0 ? null : () => Navigator.of(context).pop(picked)),
        ]),
      );
    }),
  );
}

/// A section of the note: a heading and the blocks under it.
class OwnSection {
  OwnSection(this.title, this.start, this.end, this.cards);

  final String title;
  final int start;
  final int end; // exclusive
  final int cards;
}

List<OwnSection> sectionsOf(List<OwnBlock> blocks) {
  final out = <OwnSection>[];
  var start = 0;
  var title = 'مقدمه';
  for (var i = 0; i <= blocks.length; i++) {
    final atHeading = i < blocks.length && blocks[i].type == OwnBlockType.h2;
    if (i == blocks.length || (atHeading && i > start)) {
      final cards = blocks.sublist(start, i).fold<int>(0, (n, b) => n + b.cards.length);
      if (i > start) out.add(OwnSection(title, start, i, cards));
      start = i;
    }
    if (atHeading) title = blocks[i].text.trim().isEmpty ? 'تیتر بی‌نام' : plainText(blocks[i].text);
  }
  return out;
}

/// «بخش‌های جزوه»: jump to a section, or drag it with all its blocks.
/// [current] is the section being worked in; [onAdd] starts a new one.
Future<void> showSectionsSheet(BuildContext context,
    {required List<OwnBlock> blocks,
    required void Function(int blockIndex) onJump,
    required void Function(int from, int to) onMove,
    int? current,
    VoidCallback? onAdd}) {
  return _sheet<void>(context, (context) {
    var here = current;
    return StatefulBuilder(builder: (context, setState) {
      final sections = sectionsOf(blocks);
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          const NText('بخش‌های جزوه', size: 19, weight: 1000),
          const NText('بزن تا بری اون‌جا؛ بکش تا جاش عوض شه.', size: 12.5, weight: 600, color: AppColors.gray),
          const SizedBox(height: 12),
          Flexible(
            child: ReorderableListView(
              shrinkWrap: true,
              buildDefaultDragHandles: false,
              // [to] is the section's place once it has been taken out.
              onReorderItem: (from, to) {
                onMove(from, to);
                setState(() => here = null);
              },
              children: [
                for (var i = 0; i < sections.length; i++)
                  Padding(
                    key: ValueKey('s$i${sections[i].title}'),
                    padding: const EdgeInsets.only(bottom: 4),
                    child: ReorderableDelayedDragStartListener(
                      index: i,
                      child: Semantics(
                        button: true,
                        container: true,
                        child: GestureDetector(
                          onTap: () {
                            Navigator.of(context).pop();
                            onJump(sections[i].start);
                          },
                          child: Container(
                            height: 56,
                            padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 14, 0),
                            decoration: BoxDecoration(color: here == i ? AppColors.gray1 : Colors.transparent, borderRadius: BorderRadius.circular(18)),
                            child: Row(children: [
                              ReorderableDragStartListener(
                                  index: i,
                                  child: Semantics(
                                    label: 'بکش تا جاش عوض شه',
                                    child: const SizedBox(width: 40, height: 48, child: Icon(Icons.drag_indicator_rounded, color: ThemeColor(0xFFB5B5BD, 0xFF5B6384))),
                                  )),
                              const SizedBox(width: 4),
                              Expanded(child: NText(sections[i].title, size: 15, weight: here == i ? 1000 : 800, maxLines: 1)),
                              if (sections[i].cards > 0) NText('${faNum(sections[i].cards)} کارت', size: 12.5, weight: 900, color: kRightInk, maxLines: 1),
                            ]),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (onAdd != null) ...[
            const SizedBox(height: 10),
            Semantics(
              button: true,
              container: true,
              child: GestureDetector(
                onTap: () {
                  Navigator.of(context).pop();
                  onAdd();
                },
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: const ThemeColor(0xFFDDDDE6, 0xFF2A3152), width: 1.5)),
                  child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.add_rounded, size: 20, color: AppColors.gray),
                    SizedBox(width: 6),
                    NText('بخش تازه', size: 14, weight: 800, color: AppColors.gray, maxLines: 1),
                  ]),
                ),
              ),
            ),
          ],
        ]),
      );
    });
  });
}

/// What the block handle's menu can do.
enum BlockAction { addAfter, duplicate, up, down, copy, delete, cards, sections, reorder }

/// The block handle's menu: everything about one block, in one place, so
/// nothing has to be found by long-pressing its text.
Future<BlockAction?> showBlockMenuSheet(BuildContext context, OwnBlock block, {required bool canUp, required bool canDown}) =>
    _sheet<BlockAction>(context, (context) {
      void pick(BlockAction a) => Navigator.of(context).pop(a);
      Widget move(IconData icon, String label, BlockAction a, bool on) => Expanded(
            child: Semantics(
              button: true,
              enabled: on,
              label: label,
              excludeSemantics: true,
              child: GestureDetector(
                onTap: on ? () => pick(a) : null,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(100)),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(icon, size: 19, color: on ? AppColors.black1 : AppColors.gray2),
                    const SizedBox(width: 6),
                    NText(label, size: 13.5, weight: 800, color: on ? AppColors.black1 : AppColors.gray2, maxLines: 1),
                  ]),
                ),
              ),
            ),
          );
      final cards = block.cards.length;
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          NText('بلاک «${block.type.label}»', size: 16, weight: 900, maxLines: 1),
          const SizedBox(height: 2),
          NText(cards > 0 ? '${faNum(cards)} کارت تو جعبه داره. برای جابه‌جایی، دکمهٔ سه‌نقطهٔ کنارش رو نگه دار و بکش.' : 'برای جابه‌جایی، دکمهٔ سه‌نقطهٔ کنارش رو نگه دار و بکش.',
              size: 12, weight: 600, color: AppColors.gray, maxLines: 2),
          const SizedBox(height: 12),
          Row(children: [
            move(Icons.arrow_upward_rounded, 'ببر بالا', BlockAction.up, canUp),
            const SizedBox(width: 8),
            move(Icons.arrow_downward_rounded, 'ببر پایین', BlockAction.down, canDown),
          ]),
          const SizedBox(height: 6),
          _ActionRow(icon: Icons.add_rounded, label: 'بلاک تازه بعدش', onTap: () => pick(BlockAction.addAfter)),
          _ActionRow(icon: Icons.library_add_outlined, label: 'یکی مثل این', onTap: () => pick(BlockAction.duplicate)),
          if (!block.isEmpty) _ActionRow(icon: Icons.copy_rounded, label: 'کپی متن', onTap: () => pick(BlockAction.copy)),
          if (cards > 0) _ActionRow(icon: Icons.style_outlined, label: 'کارت‌هاش', onTap: () => pick(BlockAction.cards)),
          // The whole note (the editor's bar has no menu of its own).
          _ActionRow(icon: Icons.format_list_bulleted_rounded, label: 'بخش‌های جزوه', onTap: () => pick(BlockAction.sections)),
          _ActionRow(icon: Icons.swap_vert_rounded, label: 'مرتب کردن بلاک‌ها', onTap: () => pick(BlockAction.reorder)),
          _ActionRow(
            icon: Icons.delete_outline_rounded,
            label: cards > 0 ? 'پاکش کن، با ${faNum(cards)} کارتش' : 'پاکش کن',
            color: AppColors.errorColor,
            onTap: () => pick(BlockAction.delete),
          ),
        ]),
      );
    });

/// A card's «⋯» in the flashcards tab: 0 go to its block, 1 write its
/// question, 2 take it out of the box.
Future<int?> showCardMenuSheet(BuildContext context, {required bool canReword}) => _sheet<int>(
      context,
      (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          _ActionRow(icon: Icons.description_outlined, label: 'برو سر بلاکش', onTap: () => Navigator.of(context).pop(0)),
          if (canReword) _ActionRow(icon: Icons.edit_outlined, label: 'سوالش رو خودم بنویسم', onTap: () => Navigator.of(context).pop(1)),
          _ActionRow(icon: Icons.close_rounded, label: 'از جعبه درش بیار', color: AppColors.errorColor, onTap: () => Navigator.of(context).pop(2)),
        ]),
      ),
    );

/// The chips under «درس» and «فصل»: the shelf builds them from the student's
/// notes (see binders.dart); without it, the default subjects.
class PlaceSuggestions {
  const PlaceSuggestions({this.subjects = const [], this.chaptersOf});

  /// Empty: the default subjects.
  final List<PlaceChip> subjects;

  /// The chapters to offer for a subject as typed.
  final List<PlaceChip> Function(String subject)? chaptersOf;

  List<PlaceChip> get subjectChips => subjects.isNotEmpty ? subjects : [for (final s in kSubjectSuggestions) (name: s, extra: false)];
  List<PlaceChip> chapters(String subject) => chaptersOf?.call(subject) ?? const [];
}

/// «درس و فصل»: puts an own note in another binder or chapter. True when
/// it changed.
Future<bool?> showPlaceSheet(BuildContext context, OwnNote note, {PlaceSuggestions suggest = const PlaceSuggestions()}) =>
    _sheet<bool>(context, (context) => _PlaceSheet(note: note, suggest: suggest));

class _PlaceSheet extends StatefulWidget {
  const _PlaceSheet({required this.note, required this.suggest});

  final OwnNote note;
  final PlaceSuggestions suggest;

  @override
  State<_PlaceSheet> createState() => _PlaceSheetState();
}

class _PlaceSheetState extends State<_PlaceSheet> {
  late final _subject = TextEditingController(text: widget.note.subject);
  late final _chapter = TextEditingController(text: widget.note.chapter);
  bool _busy = false;

  @override
  void dispose() {
    _subject.dispose();
    _chapter.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final repo = NotesStore.instance.own;
    if (repo == null) return;
    setState(() => _busy = true);
    try {
      await repo.setPlace(widget.note.id, subject: _subject.text.trim(), chapter: _chapter.text.trim());
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showReToast(context, e is OwnNoteException ? 'برای این کار اپ رو به‌روز کن.' : 'ذخیره ناموفق بود. دوباره امتحان کن.', ReToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          const NText('درس و فصل', size: 20, weight: 1000, align: TextAlign.center),
          NText(widget.note.title, size: 13, weight: 600, color: AppColors.gray, align: TextAlign.center, maxLines: 1),
          const SizedBox(height: 18),
          _PlaceFields(subject: _subject, chapter: _chapter, suggest: widget.suggest, onChanged: () => setState(() {})),
          const SizedBox(height: 20),
          ReButton(text: 'ذخیره', onPressed: _busy ? null : _save),
        ]),
      ),
    );
  }
}

/// «درس» and «فصل» with their chips; changing the subject offers its chapters.
class _PlaceFields extends StatelessWidget {
  const _PlaceFields({required this.subject, required this.chapter, required this.suggest, required this.onChanged});

  final TextEditingController subject;
  final TextEditingController chapter;
  final PlaceSuggestions suggest;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SuggestField(label: 'درس', controller: subject, hint: 'مثلا فیزیک', suggestions: suggest.subjectChips, onChanged: onChanged),
      const SizedBox(height: 14),
      SuggestField(
        label: 'فصل',
        optional: true,
        controller: chapter,
        hint: 'مثلا فصل ۱، حرکت',
        suggestions: suggest.chapters(subject.text),
        onChanged: onChanged,
        maxLength: 60,
      ),
    ]);
  }
}

/// «تغییر اسم»: a note's name. Returns the note as saved.
Future<OwnNote?> showEditOwnNoteSheet(BuildContext context, OwnNote note) => _sheet<OwnNote>(context, (context) => _NewNoteSheet(editing: note));

class _NewNoteSheet extends StatefulWidget {
  const _NewNoteSheet({required this.editing});

  final OwnNote editing;

  @override
  State<_NewNoteSheet> createState() => _NewNoteSheetState();
}

class _NewNoteSheetState extends State<_NewNoteSheet> {
  late final _name = TextEditingController(text: widget.editing.title);
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final repo = NotesStore.instance.own;
    final name = _name.text.trim();
    if (repo == null || name.isEmpty) return;
    setState(() => _busy = true);
    try {
      // Saving sends the whole note, so take its blocks fresh from the server.
      final note = await repo.open(widget.editing.id);
      note.title = name;
      await repo.save(note);
      if (mounted) Navigator.of(context).pop(note);
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        showReToast(context, 'ذخیره ناموفق بود. دوباره امتحان کن.', ReToastType.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          const NText('تغییر اسم', size: 20, weight: 1000, align: TextAlign.center),
          const SizedBox(height: 16),
          SuggestField(label: 'اسمش', controller: _name, hint: 'مثلا تنفس یاخته‌ای', suggestions: const [], onChanged: () => setState(() {}), maxLength: 80),
          const SizedBox(height: 20),
          ReButton(text: 'ذخیره', onPressed: _busy || _name.text.trim().isEmpty ? null : _save),
        ]),
      ),
    );
  }
}

/// What a long press on a binder on the shelf can do.
enum BinderAction { rename, delete }

/// A binder's long press: rename it (all its own notes move along) or
/// delete the notes the student wrote in it. Bought notes stay; [own] and
/// [bought] are how many of each it holds.
Future<BinderAction?> showBinderActionsSheet(BuildContext context, {required String label, required int own, required int bought}) => _sheet<BinderAction>(
      context,
      (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          NText('دفتر $label', size: 18, weight: 1000, maxLines: 1),
          NText(
            bought > 0 ? '${faNum(own)} جزوه خودت، ${faNum(bought)} جزوه آماده' : '${faNum(own)} جزوه',
            size: 12.5,
            weight: 600,
            color: AppColors.gray,
            maxLines: 1,
          ),
          const SizedBox(height: 12),
          if (own > 0) ...[
            _ActionRow(icon: Icons.edit_outlined, label: 'تغییر اسم دفتر', onTap: () => Navigator.of(context).pop(BinderAction.rename)),
            _ActionRow(
              icon: Icons.delete_outline_rounded,
              label: bought > 0 ? 'پاک کردن جزوه‌های خودم' : 'پاک کردن دفتر',
              color: AppColors.errorColor,
              onTap: () => Navigator.of(context).pop(BinderAction.delete),
            ),
          ] else
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: NText('جزوه‌های آماده جاشون ثابته؛ اسم و جای اونا عوض نمی‌شه.', size: 13, weight: 600, color: AppColors.gray, height: 1.8),
            ),
        ]),
      ),
    );

/// What a long press on a card deck can do.
enum DeckAction { cards, rename, delete }

/// A deck's long press in «فلش‌کارت‌ها». Decks of the student's own cards
/// ([free]) can be renamed and deleted; a note's deck goes by the note's
/// name and only leaves the box (the note stays).
Future<DeckAction?> showDeckActionsSheet(BuildContext context, {required String title, required int total, required bool free}) =>
    _sheet<DeckAction>(
      context,
      (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          NText(title, size: 18, weight: 1000, maxLines: 2, height: 1.5),
          NText('${faNum(total)} کارت', size: 12.5, weight: 600, color: AppColors.gray, maxLines: 1),
          const SizedBox(height: 12),
          _ActionRow(
            key: const ValueKey('deck-cards'),
            icon: Icons.style_outlined,
            label: 'دیدن کارت‌هاش',
            onTap: () => Navigator.of(context).pop(DeckAction.cards),
          ),
          if (free)
            _ActionRow(
              key: const ValueKey('deck-rename'),
              icon: Icons.drive_file_rename_outline,
              label: 'تغییر اسم دسته',
              onTap: () => Navigator.of(context).pop(DeckAction.rename),
            ),
          _ActionRow(
            key: const ValueKey('deck-delete'),
            icon: Icons.delete_outline_rounded,
            label: free ? 'پاک کردن دسته، با ${faNum(total)} کارتش' : 'برداشتن از جعبه',
            color: AppColors.errorColor,
            onTap: () => Navigator.of(context).pop(DeckAction.delete),
          ),
          if (!free)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: NText('اسم این دسته اسم جزوه‌شه. جزوه سر جاش می‌مونه و هر وقت خواستی کارت‌هاش رو دوباره می‌ذاری تو جعبه.',
                  size: 12.5, weight: 600, color: AppColors.gray, height: 1.8),
            ),
        ]),
      ),
    );

/// «تغییر اسم دسته»: the new name, or null when cancelled. Typing the name
/// of another deck in [others] says the two will become one.
Future<String?> showRenameDeckSheet(BuildContext context, {required String name, required List<String> others}) =>
    _sheet<String>(context, (context) => _RenameChapterSheet(name: name, others: others, deck: true));

/// «تغییر اسم دفتر»: the new subject name; null when cancelled.
Future<String?> showRenameBinderSheet(BuildContext context, {required String label, PlaceSuggestions suggest = const PlaceSuggestions()}) =>
    _sheet<String>(context, (context) => _RenameBinderSheet(label: label, suggest: suggest));

class _RenameBinderSheet extends StatefulWidget {
  const _RenameBinderSheet({required this.label, required this.suggest});

  final String label;
  final PlaceSuggestions suggest;

  @override
  State<_RenameBinderSheet> createState() => _RenameBinderSheetState();
}

class _RenameBinderSheetState extends State<_RenameBinderSheet> {
  late final _name = TextEditingController(text: widget.label);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = _name.text.trim();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          const NText('تغییر اسم دفتر', size: 20, weight: 1000, align: TextAlign.center),
          const SizedBox(height: 18),
          SuggestField(
            label: 'اسم درس',
            controller: _name,
            hint: 'مثلا فیزیک ۳',
            suggestions: [
              for (final c in widget.suggest.subjectChips)
                if (placeKey(c.name) != placeKey(widget.label)) c
            ],
            onChanged: () => setState(() {}),
          ),
          const SizedBox(height: 20),
          ReButton(text: 'ذخیره', onPressed: name.isEmpty || name == widget.label.trim() ? null : () => Navigator.of(context).pop(name)),
        ]),
      ),
    );
  }
}

/// What a chapter's «⋯» on the binder page can do.
enum ChapterAction { rename, addTopics, up, down, delete }

/// A chapter's «⋯»: everything about it in one place. [topics] are its
/// notes, [written] those with something written, [cards] their cards.
Future<ChapterAction?> showChapterActionsSheet(
  BuildContext context, {
  required String name,
  required int topics,
  required int written,
  required int cards,
  required bool canUp,
  required bool canDown,
}) =>
    _sheet<ChapterAction>(context, (context) {
      void pick(ChapterAction a) => Navigator.of(context).pop(a);
      Widget move(IconData icon, String label, ChapterAction a, bool on) => Expanded(
            child: Semantics(
              button: true,
              enabled: on,
              label: label,
              excludeSemantics: true,
              child: GestureDetector(
                key: ValueKey('chapter-${a.name}'),
                onTap: on ? () => pick(a) : null,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(100)),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(icon, size: 19, color: on ? AppColors.black1 : AppColors.gray2),
                    const SizedBox(width: 6),
                    NText(label, size: 13.5, weight: 800, color: on ? AppColors.black1 : AppColors.gray2, maxLines: 1),
                  ]),
                ),
              ),
            ),
          );
      final parts = [
        '${faNum(topics)} موضوع',
        if (written != topics) '${faNum(written)} نوشته شده',
        if (cards > 0) '${faNum(cards)} کارت',
      ];
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          NText(name, size: 18, weight: 1000, maxLines: 2, height: 1.5),
          NText(parts.join('، '), size: 12.5, weight: 600, color: AppColors.gray, maxLines: 1),
          const SizedBox(height: 12),
          if (canUp || canDown) ...[
            Row(children: [
              move(Icons.arrow_upward_rounded, 'ببر بالا', ChapterAction.up, canUp),
              const SizedBox(width: 8),
              move(Icons.arrow_downward_rounded, 'ببر پایین', ChapterAction.down, canDown),
            ]),
            const SizedBox(height: 6),
          ],
          _ActionRow(icon: Icons.drive_file_rename_outline, label: 'تغییر اسم فصل', onTap: () => pick(ChapterAction.rename)),
          _ActionRow(icon: Icons.add_rounded, label: 'موضوع تازه به این فصل', onTap: () => pick(ChapterAction.addTopics)),
          _ActionRow(
            icon: Icons.delete_outline_rounded,
            label: cards > 0 ? 'پاک کردن فصل، با ${faNum(cards)} کارتش' : 'پاک کردن فصل',
            color: AppColors.errorColor,
            onTap: () => pick(ChapterAction.delete),
          ),
        ]),
      );
    });

/// «تغییر اسم فصل»: the new name, or null when cancelled. Typing the name of
/// another chapter in [others] says the two will become one.
Future<String?> showRenameChapterSheet(BuildContext context, {required String name, required List<String> others}) =>
    _sheet<String>(context, (context) => _RenameChapterSheet(name: name, others: others));

class _RenameChapterSheet extends StatefulWidget {
  const _RenameChapterSheet({required this.name, required this.others, this.deck = false});

  final String name;
  final List<String> others;

  /// A card deck's name, not a chapter's.
  final bool deck;

  @override
  State<_RenameChapterSheet> createState() => _RenameChapterSheetState();
}

class _RenameChapterSheetState extends State<_RenameChapterSheet> {
  late final _name = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = _name.text.trim();
    String? same;
    for (final o in widget.others) {
      if (placeKey(o) == placeKey(name)) same = o;
    }
    final unchanged = name.isEmpty || placeKey(name) == placeKey(widget.name) && name == widget.name.trim();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          NText(widget.deck ? 'تغییر اسم دسته' : 'تغییر اسم فصل', size: 20, weight: 1000, align: TextAlign.center),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 1),
            decoration: BoxDecoration(
              color: AppColors.gray1,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.primary, width: 1.5),
            ),
            child: TextField(
              key: const ValueKey('chapter-name'),
              controller: _name,
              autofocus: true,
              maxLength: widget.deck ? 40 : 60,
              textDirection: TextDirection.rtl,
              style: Kit.style(size: 15, weight: 800, height: 1.6),
              decoration: InputDecoration(border: InputBorder.none, counterText: '', hintText: widget.deck ? 'مثلا فیزیک ۳' : 'مثلا فصل ۱، حرکت', hintStyle: Kit.style(size: 14, color: Kit.ghost, height: 1.6)),
              onChanged: (_) => setState(() {}),
            ),
          ),
          if (same != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              decoration: BoxDecoration(color: const ThemeColor(0xFFFFF6DC, 0xFF483B36), borderRadius: BorderRadius.circular(14)),
              child: NText(
                  widget.deck
                      ? 'دسته‌ای با همین اسم داری. اگه ذخیره کنی، کارت‌های این دسته می‌رن تو «$same» و دو دسته یکی می‌شن.'
                      : 'تو این دفتر فصلی با همین اسم هست. اگه ذخیره کنی، موضوع‌های این فصل می‌رن تو «$same» و دو فصل یکی می‌شن.',
                  size: 12.5, weight: 700, color: const ThemeColor(0xFF7A5300, 0xFFF4CD7B), height: 1.8),
            ),
          ],
          const SizedBox(height: 18),
          Row(children: [
            Expanded(
              child: ReButton(
                text: same != null ? 'یکی‌شون کن' : 'ذخیره',
                onPressed: unchanged ? null : () => Navigator.of(context).pop(same ?? name),
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(100)),
                child: const NText('انصراف', size: 14, weight: 900, maxLines: 1),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// What a long press on an own note on the shelf can do.
enum OwnNoteAction { edit, details, move, delete }

Future<OwnNoteAction?> showOwnNoteActionsSheet(BuildContext context, OwnNote note) => _sheet<OwnNoteAction>(
      context,
      (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          Row(children: [
            const NoteIcon(Icons.description_outlined, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                NText(note.title, size: 16, weight: 900, maxLines: 2, height: 1.5),
                NText(note.cardCount > 0 ? 'نوشته خودت، ${faNum(note.cardCount)} کارت' : 'نوشته خودت',
                    size: 12, weight: 600, color: AppColors.gray, maxLines: 1),
              ]),
            ),
          ]),
          const SizedBox(height: 14),
          _ActionRow(icon: Icons.edit_outlined, label: 'ویرایش جزوه', onTap: () => Navigator.of(context).pop(OwnNoteAction.edit)),
          _ActionRow(icon: Icons.drive_file_rename_outline, label: 'تغییر اسم', onTap: () => Navigator.of(context).pop(OwnNoteAction.details)),
          _ActionRow(icon: Icons.drive_file_move_outline, label: 'درس و فصل', onTap: () => Navigator.of(context).pop(OwnNoteAction.move)),
          _ActionRow(
              icon: Icons.delete_outline_rounded, label: 'پاک کردن', color: AppColors.errorColor, onTap: () => Navigator.of(context).pop(OwnNoteAction.delete)),
        ]),
      ),
    );

class _ActionRow extends StatelessWidget {
  const _ActionRow({super.key, required this.icon, required this.label, required this.onTap, this.color = AppColors.black1});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.08), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            NText(label, size: 15, weight: 800, color: color),
          ]),
        ),
      ),
    );
  }
}

/// The undo card at the bottom, instead of «مطمئنی؟».
/// [onClosed] runs once it goes away without the action pressed.
void showUndoBar(
  BuildContext context, {
  required String title,
  String? sub,
  Widget? leading,
  required String action,
  required VoidCallback onAction,
  VoidCallback? onClosed,
  double bottom = 24,
}) =>
    showNoticeBar(
      context,
      title: title,
      sub: sub,
      leading: leading,
      action: action,
      actionIcon: Icons.undo_rounded,
      onAction: onAction,
      onClosed: onClosed,
      bottom: bottom,
      titleLines: 2,
    );

/// «بذار تو جزوه خودم»: pick one of your notes (or a new one); the block goes
/// to its end, with its card if you want, keeping its review history.
Future<OwnNote?> showCopyToOwnSheet(BuildContext context, {required String noteId, required String cardKey}) =>
    _sheet<OwnNote>(context, (context) => _CopySheet(noteId: noteId, cardKey: cardKey));

class _CopySheet extends StatefulWidget {
  const _CopySheet({required this.noteId, required this.cardKey});

  final String noteId;
  final String cardKey;

  @override
  State<_CopySheet> createState() => _CopySheetState();
}

class _CopySheetState extends State<_CopySheet> {
  List<OwnNote>? _notes;
  String? _into; // null: a new note
  bool _withCard = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final repo = NotesStore.instance.own;
    if (repo == null) {
      _notes = const [];
      return;
    }
    repo.list().then((n) {
      if (mounted) {
        setState(() {
          _notes = n;
          _into = n.isEmpty ? null : n.first.id;
        });
      }
    }).catchError((Object _) {
      if (mounted) setState(() => _notes = const []);
    });
  }

  Future<void> _copy() async {
    final repo = NotesStore.instance.own;
    if (repo == null) return;
    setState(() => _busy = true);
    try {
      final note = await repo.copyFrom(noteId: widget.noteId, cardKey: widget.cardKey, into: _into, withCard: _withCard);
      NotesStore.instance.changed();
      if (mounted) Navigator.of(context).pop(note);
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        showReToast(context, 'کپی ناموفق بود. دوباره امتحان کن.', ReToastType.error);
      }
    }
  }

  Widget _row({required Widget cover, required String title, String? sub, required bool on, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.whiteSec,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: on ? AppColors.black1 : AppColors.gray2, width: on ? 2 : 1.5),
        ),
        child: Row(children: [
          cover,
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              NText(title, size: 14, weight: 900, maxLines: 1),
              if (sub != null) NText(sub, size: 11.5, weight: 700, color: AppColors.gray, maxLines: 1),
            ]),
          ),
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: on ? AppColors.black1 : AppColors.gray2, width: on ? 7 : 2)),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final notes = _notes;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const _Grab(),
        const NText('بذار تو جزوه خودم', size: 18, weight: 1000),
        const NText('همین بلاک، با همین شکل، میره ته جزوه‌ای که انتخاب کنی.', size: 12.5, weight: 600, color: AppColors.gray),
        const SizedBox(height: 12),
        if (notes == null)
          const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(color: AppColors.black1, strokeWidth: 2)))
        else
          Flexible(
            child: SingleChildScrollView(
              child: Column(children: [
                for (final n in notes.take(20))
                  _row(
                    cover: const NoteIcon(Icons.description_outlined, size: 36),
                    title: n.title,
                    sub: '${faNum(n.blockCount)} بلاک، جزوه خودم',
                    on: _into == n.id,
                    onTap: () => setState(() => _into = n.id),
                  ),
                _row(
                  cover: const NoteIcon(Icons.add_rounded, size: 36, outlined: true),
                  title: 'جزوه جدید',
                  on: _into == null,
                  onTap: () => setState(() => _into = null),
                ),
              ]),
            ),
          ),
        const SizedBox(height: 4),
        Row(children: [
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              NText('کارتش رو هم بیار', size: 13.5, weight: 800),
              NText('سابقه مرورش همون می‌مونه', size: 11.5, weight: 600, color: AppColors.gray),
            ]),
          ),
          Switch(value: _withCard, activeTrackColor: AppColors.primary, onChanged: (v) => setState(() => _withCard = v)),
        ]),
        const SizedBox(height: 12),
        ReButton(text: 'بذار', onPressed: _busy || notes == null ? null : _copy),
      ]),
    );
  }
}

/// A card format's name («واژه ← معنی»). The app font has no arrow, so the
/// «←» is drawn as an icon (pointing left: from the first part to the next,
/// the way Persian reads).
class FormatName extends StatelessWidget {
  const FormatName(this.label, {super.key, this.size = 12, this.weight = 800, this.color = AppColors.black1, this.center = false});

  final String label;
  final double size;
  final Object weight;
  final Color color;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final parts = label.split('←').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    if (parts.length < 2) {
      return NText(label, size: size, weight: weight, color: color, align: center ? TextAlign.center : TextAlign.right, maxLines: 2, height: 1.4);
    }
    return Semantics(
      label: parts.join(' بعد '),
      excludeSemantics: true,
      child: Wrap(
        alignment: center ? WrapAlignment.center : WrapAlignment.start,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        children: [
          for (var i = 0; i < parts.length; i++) ...[
            if (i > 0)
              Directionality(
                textDirection: TextDirection.ltr,
                child: Icon(Icons.arrow_back_rounded, size: size + 1, color: color.withValues(alpha: 0.6)),
              ),
            NText(parts[i], size: size, weight: weight, color: color, maxLines: 1),
          ],
        ],
      ),
    );
  }
}

/// «خودت رو بسنج» is over: how it went, and the parts the student didn't
/// remember, ticked, to make into cards. Returns the ids to make cards for
/// (empty when there's nothing to do), null when closed.
Future<List<String>?> showQuizResultSheet(
  BuildContext context, {
  required int remembered,
  required int answered,
  required List<({String id, String title, ForgotPlace place})> forgot,
}) =>
    _sheet<List<String>>(context, (context) => _QuizResult(remembered: remembered, answered: answered, forgot: forgot));

/// Whether a part not remembered has a card, and when it's asked.
enum ForgotPlace { none, later, today }

class _QuizResult extends StatefulWidget {
  const _QuizResult({required this.remembered, required this.answered, required this.forgot});

  final int remembered;
  final int answered;
  final List<({String id, String title, ForgotPlace place})> forgot;

  @override
  State<_QuizResult> createState() => _QuizResultState();
}

class _QuizResultState extends State<_QuizResult> {
  late final Set<String> _picked = {for (final f in widget.forgot) f.id};

  @override
  Widget build(BuildContext context) {
    final none = widget.forgot.isEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const _Grab(),
        NText('${faNum(widget.remembered)} از ${faNum(widget.answered)} یادتان بود', size: 22, weight: 1000, maxLines: 1),
        const SizedBox(height: 2),
        NText(
            none
                ? 'همه را به یاد داشتید. آفرین!'
                : widget.forgot.length == 1
                    ? 'این مورد را دوباره از شما می‌پرسیم.'
                    : 'این ${faNum(widget.forgot.length)} مورد را دوباره از شما می‌پرسیم.',
            size: 12.5,
            weight: 600,
            color: AppColors.gray,
            height: 1.8,
            maxLines: 3),
        const SizedBox(height: 14),
        if (!none)
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.4),
            child: SingleChildScrollView(
              child: Column(children: [
                for (final f in widget.forgot)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(color: const ThemeColor(0xFFF3F3F7, 0xFF141930), borderRadius: BorderRadius.circular(16)),
                    child: _PickRow(
                      on: _picked.contains(f.id),
                      title: f.title,
                      sub: switch (f.place) {
                        ForgotPlace.none => 'هنوز کارت ندارد',
                        ForgotPlace.later => 'کارتش نوبت امروز نیست',
                        ForgotPlace.today => 'کارتش در مرور امروز است',
                      },
                      end: f.place == ForgotPlace.none
                          ? const _Tag('کارت تازه', color: Kit.blue)
                          : _Tag('مرور از امروز', color: AppColors.primary.withValues(alpha: 0.12), ink: AppColors.primary),
                      onTap: () => setState(() => _picked.remove(f.id) || _picked.add(f.id)),
                    ),
                  ),
              ]),
            ),
          ),
        const SizedBox(height: 8),
        if (none)
          ReButton(text: 'بستن', onPressed: () => Navigator.of(context).pop(const <String>[]))
        else ...[
          ReButton(
            text: _picked.isEmpty ? 'یک مورد را انتخاب کنید' : 'افزودن ${faNum(_picked.length)} کارت به مرور امروز',
            onPressed: _picked.isEmpty
                ? null
                : () => Navigator.of(context).pop([
                      for (final f in widget.forgot)
                        if (_picked.contains(f.id)) f.id
                    ]),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => Navigator.of(context).pop(const <String>[]),
            child: const NText('فعلاً نه', size: 14, weight: 800, color: AppColors.gray, maxLines: 1),
          ),
        ],
      ]),
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:simo_learn/features/notes/binders.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_card_formats.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/notes/binder_screen.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/box_draw_screen.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_block_view.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/presentation/screens/notes/pastel_cover.dart';
import 'package:simo_learn/presentation/widgets/math_text.dart';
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
                  for (final t in OwnBlockType.values)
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
  const CardChoice(this.format, {this.question = '', this.picks = const [], this.boxes = const []});

  final CardFormat format;
  final String question;

  /// «جای خالی»: the words to hide, as the card maker takes them.
  final List<String> picks;

  /// A picture's hidden places.
  final List<ReviewMask> boxes;
}

/// «از این … چه کارتی بسازم؟»: every kind of card is made the same way, in
/// this one sheet: pick the kind, fill in what it needs (a question, the words
/// to hide, the places on the picture), watch the card, «بساز». Tapping the
/// drawn card flips it, like in review.
/// [removed] collects the ids of the block's cards the student took out
/// while the sheet was open (they can bring one back before closing it).
Future<CardChoice?> showCardFormatSheet(BuildContext context, OwnBlock block, {String heading = '', Set<String>? removed}) =>
    _sheet<CardChoice>(context, (context) => _CardFormatSheet(block: block, heading: heading, removed: removed ?? {}));

class _CardFormatSheet extends StatefulWidget {
  const _CardFormatSheet({required this.block, required this.heading, required this.removed});

  final OwnBlock block;
  final String heading;
  final Set<String> removed;

  @override
  State<_CardFormatSheet> createState() => _CardFormatSheetState();
}

class _CardFormatSheetState extends State<_CardFormatSheet> {
  late final List<CardFormat> _formats = formatsFor(widget.block.type);
  int _index = 0;
  bool _flipped = false;
  final _question = TextEditingController();

  /// «جای خالی»: chosen words, by position in [pickText]; starts with the
  /// blanks the block's card already has.
  late final Set<int> _picked = wordsFromPicks(
    pickText(widget.block),
    widget.block.cards.where((c) => _formats.any((f) => f.input == FormatInput.pick && f.key == c.format)).map((c) => c.param),
  ).toSet();

  /// A picture's places, drawn on its own screen; starts with the card's.
  late List<ReviewMask> _boxes =
      widget.block.cards.where((c) => _formats.any((f) => f.input == FormatInput.boxes && f.key == c.format)).firstOrNull?.masks ?? const [];

  Future<void> _draw() async {
    final url = widget.block.imageUrl;
    if (url == null) return;
    final drawn = await Navigator.of(context).push<BoxDrawResult>(MaterialPageRoute(builder: (_) => BoxDrawScreen(imageUrl: url, initial: _boxes)));
    if (drawn != null && mounted) setState(() => _boxes = drawn.masks);
  }

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  /// A preview card for [f]: the real card when the block has what it needs,
  /// else an example.
  OwnCard? _preview(CardFormat f) {
    final b = widget.block;
    switch (f.input) {
      case FormatInput.pick:
        final text = pickText(b);
        final made = _picked.isEmpty ? null : makeCards(b, f, picks: picksFromWords(text, _picked)).firstOrNull;
        // Nothing chosen yet: the sentence itself, pale, as a hint.
        return made ?? OwnCard(id: 'p', format: f.key, kind: ReviewKind.basic, front: plainText(text), back: '');
      case FormatInput.question:
        return OwnCard(
            id: 'p',
            format: f.key,
            kind: ReviewKind.basic,
            front: _question.text.trim().isEmpty ? 'سوالی که خودت می‌نویسی' : _question.text.trim(),
            back: plainText(b.text));
      case FormatInput.boxes:
        return OwnCard(
            id: 'p',
            format: f.key,
            kind: ReviewKind.basic,
            front: _boxes.isEmpty ? 'جاهایی از عکس که پوشیده میشن' : '${faNum(_boxes.length)} جای عکس پوشیده‌ست',
            back: 'همون چیزی که زیرش بود');
      case FormatInput.none:
        return makeCards(b, f, heading: widget.heading).firstOrNull;
    }
  }

  int _count(CardFormat f) => switch (f.input) {
        FormatInput.pick => picksFromWords(pickText(widget.block), _picked).length,
        FormatInput.boxes => _boxes.isEmpty ? 0 : 1,
        FormatInput.question => 1,
        FormatInput.none => makeCards(widget.block, f, heading: widget.heading).length,
      };

  /// Whether the preview is only a stand-in until something is filled in.
  bool _hint(CardFormat f) => switch (f.input) {
        FormatInput.question => _question.text.trim().isEmpty,
        FormatInput.pick => _picked.isEmpty,
        FormatInput.boxes => _boxes.isEmpty,
        FormatInput.none => false,
      };

  @override
  Widget build(BuildContext context) {
    final f = _formats[_index];
    final card = _preview(f);
    final count = _count(f);
    final canMake = switch (f.input) {
      FormatInput.question => _question.text.trim().isNotEmpty,
      _ => count > 0,
    };
    final cta = count > 1 ? '${faNum(count)} کارت بساز' : 'بساز';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          NText('از این ${widget.block.type.label} چه کارتی بسازم؟', size: 18, weight: 1000),
          const NText('کارت رو بزن تا مثل مرور برگرده.', size: 12.5, weight: 600, color: AppColors.gray),
          if (widget.block.cards.isNotEmpty) ...[
            const SizedBox(height: 14),
            _MadeCards(
              cards: widget.block.cards,
              removed: widget.removed,
              onToggle: (c) => setState(() => widget.removed.contains(c.id) ? widget.removed.remove(c.id) : widget.removed.add(c.id)),
            ),
          ],
          const SizedBox(height: 14),
          Row(children: [
            for (var i = 0; i < _formats.length; i++) ...[
              if (i > 0) const SizedBox(width: 7),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() {
                    _index = i;
                    _flipped = false;
                  }),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 48,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: i == _index ? AppColors.black1 : AppColors.gray2, width: i == _index ? 2 : 1.5),
                    ),
                    child: FormatName(_formats[i].label, center: true),
                  ),
                ),
              ),
            ],
          ]),
          if (f.hint.isNotEmpty) ...[
            const SizedBox(height: 8),
            NText(f.hint, size: 12, weight: 600, color: AppColors.gray, align: TextAlign.center),
          ],
          if (f.input == FormatInput.question) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(18)),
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
          ],
          if (f.input == FormatInput.pick) ...[
            const SizedBox(height: 12),
            _WordPicker(
              text: pickText(widget.block),
              picked: _picked,
              onTap: (i) => setState(() {
                _picked.contains(i) ? _picked.remove(i) : _picked.add(i);
                _flipped = false;
              }),
            ),
          ],
          if (f.input == FormatInput.boxes) ...[
            const SizedBox(height: 12),
            Semantics(
              button: true,
              container: true,
              child: GestureDetector(
                onTap: _draw,
                child: Container(
                  height: 56,
                  decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(18)),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.crop_free_rounded, size: 20, color: AppColors.black1),
                    const SizedBox(width: 8),
                    NText(_boxes.isEmpty ? 'جاهایی که پوشیده بشن رو روی عکس بکش' : '${faNum(_boxes.length)} جا کشیدی؛ بزن تا عوضش کنی',
                        size: 13.5, weight: 800, maxLines: 1),
                  ]),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (card != null)
            // A preview, not something to fill in: the card sits on its own
            // gray stage with a heading.
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
              decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(26)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(4, 0, 4, 10),
                  child: Row(children: [
                    Icon(Icons.visibility_outlined, size: 17, color: Color(0xFF4A4A52)),
                    SizedBox(width: 6),
                    NText('پیش‌نمایش کارت', size: 13, weight: 900, color: Color(0xFF4A4A52), maxLines: 1),
                    Spacer(),
                    NText('تو مرور این‌جوری می‌بینیش', size: 11.5, weight: 700, color: AppColors.gray, maxLines: 1),
                  ]),
                ),
                GestureDetector(
                  onTap: () => setState(() => _flipped = !_flipped),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 320),
                    transitionBuilder: (child, a) => AnimatedBuilder(
                      animation: a,
                      child: child,
                      builder: (context, child) => Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.rotationY((1 - a.value) * math.pi / 2),
                        child: child,
                      ),
                    ),
                    child: _FlipFace(
                        key: ValueKey('${f.key}$_flipped'),
                        card: card,
                        back: _flipped,
                        // Nothing filled in yet: the card is only a hint.
                        hint: _hint(f)),
                  ),
                ),
              ]),
            ),
          const SizedBox(height: 14),
          ReButton(
            text: cta,
            onPressed: canMake
                ? () => Navigator.of(context).pop(CardChoice(
                      f,
                      question: _question.text.trim(),
                      picks: f.input == FormatInput.pick ? picksFromWords(pickText(widget.block), _picked) : const [],
                      boxes: f.input == FormatInput.boxes ? _boxes : const [],
                    ))
                : null,
          ),
          const SizedBox(height: 6),
          const NText('خودکار میره تو جعبه لایتنر', size: 11.5, weight: 700, color: AppColors.gray, align: TextAlign.center),
        ]),
      ),
    );
  }
}

/// «جای خالی»: the block's words as chips; the chosen ones get hidden.
/// Words side by side make one blank.
class _WordPicker extends StatelessWidget {
  const _WordPicker({required this.text, required this.picked, required this.onTap});

  final String text;
  final Set<int> picked;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final words = wordsOf(text);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const NText('روی کلمه‌هایی که باید پوشیده شن بزن', size: 12, weight: 800, color: AppColors.gray),
        const SizedBox(height: 8),
        Wrap(spacing: 5, runSpacing: 6, textDirection: TextDirection.rtl, children: [
          for (var i = 0; i < words.length; i++)
            Semantics(
              button: true,
              selected: picked.contains(i),
              container: true,
              child: GestureDetector(
                onTap: () => onTap(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: picked.contains(i) ? Kit.peach : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: picked.contains(i) ? AppColors.primary : const Color(0xFFE4E4EC), width: picked.contains(i) ? 2 : 1),
                  ),
                  child: MathText.hasMath(words[i].word)
                      ? MathText(words[i].word, style: Kit.style(size: 14.5, weight: 700, height: 1.7), textAlign: TextAlign.center)
                      : Text(words[i].word, textDirection: TextDirection.rtl, style: Kit.style(size: 14.5, weight: 700, height: 1.7)),
                ),
              ),
            ),
        ]),
      ]),
    );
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
                          : const Icon(Icons.close_rounded, size: 18, color: Color(0xFF9A9AA3)),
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

class _FlipFace extends StatelessWidget {
  const _FlipFace({super.key, required this.card, required this.back, this.hint = false});

  /// The front is a stand-in until the student writes the question.
  final bool hint;

  final OwnCard card;
  final bool back;

  @override
  Widget build(BuildContext context) {
    final front = card.kind == ReviewKind.cloze
        ? Text.rich(
            TextSpan(children: [
              for (final p in card.cloze)
                if (p.blank)
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Container(
                      width: 54,
                      height: 22,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: const BoxDecoration(color: Kit.lilac, border: Border(bottom: BorderSide(color: Kit.lilacInk, width: 2))),
                    ),
                  )
                else
                  ...mathSpans(p.text, Kit.style(size: 16, weight: 800, height: 1.9)),
            ]),
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: Kit.style(size: 16, weight: 800, height: 1.9),
          )
        : NText(card.front, size: 16, weight: hint ? 600 : 800, color: hint ? Kit.ghost : AppColors.black1, align: TextAlign.center, height: 1.8);
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 130),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: back ? const Color(0xFFFDFDFE) : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFEEEFF3)),
        boxShadow: const [BoxShadow(color: Color(0x2223232B), blurRadius: 26, offset: Offset(0, 14), spreadRadius: -10)],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        NText(back ? 'پشت کارت' : 'روی کارت', size: 11, weight: 800, color: AppColors.gray, align: TextAlign.center),
        const SizedBox(height: 6),
        if (back) NText(card.answer, size: 16, weight: 900, align: TextAlign.center, height: 1.8, color: kRightInk) else front,
        const SizedBox(height: 10),
        Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(100)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.flip_rounded, size: 15, color: Color(0xFF4A4A52)),
            const SizedBox(width: 5),
            NText(back ? 'برگرد به سوال' : 'بزن تا برگرده', size: 11.5, weight: 800, color: const Color(0xFF4A4A52), maxLines: 1),
          ]),
        ),
      ]),
    );
  }
}

/// «جواب کارتش عوض شد»: asked once, only when the answer really changed.
Future<bool> askStartOver(BuildContext context, {required String before, required String after}) async {
  final r = await _sheet<bool>(
    context,
    (context) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const _Grab(),
        Center(
          child: Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(18)),
            child: const BoxIcon(size: 30),
          ),
        ),
        const SizedBox(height: 10),
        const NText('جواب کارتش عوض شد', size: 18, weight: 1000, align: TextAlign.center),
        const NText('غلط تایپی رو خودم می‌فهمم و چیزی نمی‌پرسم؛ این بار خود جواب فرق کرده.',
            size: 12.5, weight: 600, color: AppColors.gray, align: TextAlign.center, height: 1.8),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _DiffBox(label: 'الان', text: after, now: true)),
          const SizedBox(width: 8),
          Expanded(child: _DiffBox(label: 'قبلاً', text: before, now: false)),
        ]),
        const SizedBox(height: 14),
        ReButton(text: 'از اول ازم بپرس', onPressed: () => Navigator.of(context).pop(true)),
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const NText('نه، همون جای قبلیش بمونه', size: 14, weight: 900, align: TextAlign.center),
        ),
      ]),
    ),
  );
  return r ?? false;
}

class _DiffBox extends StatelessWidget {
  const _DiffBox({required this.label, required this.text, required this.now});

  final String label;
  final String text;
  final bool now;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: now ? kRightSoft : AppColors.gray1, borderRadius: BorderRadius.circular(14)),
      child: Column(children: [
        NText(label, size: 10.5, weight: 700, color: AppColors.gray, align: TextAlign.center),
        Text(text,
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: Kit.style(size: 13, weight: 800, height: 1.6, color: now ? kRightInk : AppColors.gray)
                .copyWith(decoration: now ? null : TextDecoration.lineThrough)),
      ]),
    );
  }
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
  var title = 'اول جزوه';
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
                                    child: const SizedBox(width: 40, height: 48, child: Icon(Icons.drag_indicator_rounded, color: Color(0xFFB5B5BD))),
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
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFDDDDE6), width: 1.5)),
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

/// The editor's «⋯»: 0 the note's sections, 1 copy the whole note.
Future<int?> showMoreSheet(BuildContext context) => _sheet<int>(
      context,
      (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          _ActionRow(icon: Icons.format_list_bulleted_rounded, label: 'بخش‌های جزوه', onTap: () => Navigator.of(context).pop(0)),
          _ActionRow(icon: Icons.copy_rounded, label: 'کپی کل جزوه', onTap: () => Navigator.of(context).pop(1)),
        ]),
      ),
    );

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

const kOwnSubjects = ['زیست', 'شیمی', 'فیزیک', 'ریاضی', 'ادبیات', 'عربی', 'دینی', 'زبان'];

/// «جزوه جدید»: a name, a subject and a cover; the note opens ready to write.
/// With the curriculum tree ([index]) the subject is a place instead:
/// subject, chapter and topic, starting at node [startAt]; the topic names
/// the note. [filled] nodes already have a note and get a tick.
Future<OwnNote?> showNewOwnNoteSheet(
  BuildContext context, {
  required List<OwnBlock> Function() starter,
  CurriculumIndex? index,
  Set<String> filled = const {},
  String? startAt,
  String? title,
}) =>
    _sheet<OwnNote>(context,
        (context) => _NewNoteSheet(starter: starter, index: index == null || index.isEmpty ? null : index, filled: filled, startAt: startAt, title: title));

/// «بذارش تو دفتر»: files an own note under a subject, chapter or topic.
/// True when it moved.
Future<bool?> showMoveToBinderSheet(BuildContext context, OwnNote note, {required CurriculumIndex index, Set<String> filled = const {}}) =>
    _sheet<bool>(context, (context) => _MoveSheet(note: note, index: index, filled: filled));

class _MoveSheet extends StatefulWidget {
  const _MoveSheet({required this.note, required this.index, required this.filled});

  final OwnNote note;
  final CurriculumIndex index;
  final Set<String> filled;

  @override
  State<_MoveSheet> createState() => _MoveSheetState();
}

class _MoveSheetState extends State<_MoveSheet> {
  late TreePlace? _place = widget.index.place(widget.note.nodeId);
  bool _busy = false;

  Future<void> _save() async {
    final repo = NotesStore.instance.own;
    if (repo == null) return;
    setState(() => _busy = true);
    final p = _place;
    try {
      await repo.setNode(widget.note.id, p == null ? null : CurriculumIndex.nodeOf(p.subject, p.chapter, p.topic), subject: p?.subject.title);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showReToast(context, e is OwnNoteException ? 'برای این کار اپ رو به‌روز کن.' : 'جابه‌جا کردن ناموفق بود. دوباره امتحان کن.', ReToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          const NText('بذارش تو دفتر', size: 20, weight: 1000, align: TextAlign.center),
          NText(widget.note.title, size: 13, weight: 600, color: AppColors.gray, align: TextAlign.center, maxLines: 1),
          const SizedBox(height: 18),
          PlacePicker(index: widget.index, place: _place, filled: widget.filled, onChanged: (p) => setState(() => _place = p)),
          const SizedBox(height: 20),
          ReButton(text: _place == null ? 'بیرون از دفترها' : 'بذارش اینجا', onPressed: _busy ? null : _save),
        ]),
      ),
    );
  }
}

/// The same sheet, filled in, to change a note's name, subject and cover.
/// Returns the note as saved.
Future<OwnNote?> showEditOwnNoteSheet(BuildContext context, OwnNote note) =>
    _sheet<OwnNote>(context, (context) => _NewNoteSheet(starter: () => const [], editing: note));

class _NewNoteSheet extends StatefulWidget {
  const _NewNoteSheet({required this.starter, this.editing, this.index, this.filled = const {}, this.startAt, this.title});

  final List<OwnBlock> Function() starter;
  final OwnNote? editing;

  /// The tree, for a new note's place; null without one (or when editing).
  final CurriculumIndex? index;
  final Set<String> filled;
  final String? startAt;
  final String? title;

  @override
  State<_NewNoteSheet> createState() => _NewNoteSheetState();
}

class _NewNoteSheetState extends State<_NewNoteSheet> {
  late final _name = TextEditingController(text: widget.editing?.title ?? widget.title ?? '');

  /// Where the new note goes; null: not filed.
  late TreePlace? _place = widget.editing == null ? widget.index?.place(widget.startAt) : null;

  /// The name the sheet wrote from the topic; a name the student typed stays.
  late String? _autoName = widget.title;

  CurriculumIndex? get _index => widget.editing == null ? widget.index : null;

  void _setPlace(TreePlace? p) {
    setState(() {
      _place = p;
      final typed = _name.text.trim();
      if (typed.isEmpty || typed == _autoName) {
        final topic = p?.topic?.title ?? '';
        _name.text = topic;
        _autoName = topic;
      }
    });
  }

  late String _subject = (widget.editing?.subject ?? '').isNotEmpty ? widget.editing!.subject : kOwnSubjects.first;
  late String _cover = (widget.editing?.cover ?? '').isNotEmpty ? widget.editing!.cover : PastelDesign.stars.preset;
  late String? _coverUrl = widget.editing?.coverUrl;
  bool _busy = false;
  final _selectedCover = GlobalKey();

  /// The subjects to offer; a note's own odd subject stays choosable.
  late final List<String> _subjects = [
    ...kOwnSubjects,
    if (widget.editing != null && widget.editing!.subject.isNotEmpty && !kOwnSubjects.contains(widget.editing!.subject)) widget.editing!.subject,
  ];

  @override
  void initState() {
    super.initState();
    // The chosen cover starts in view, not cut off at the end of the row.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _selectedCover.currentContext;
      if (c != null) Scrollable.ensureVisible(c, alignment: 0.5, duration: Duration.zero);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _upload() async {
    final repo = NotesStore.instance.own;
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
    if (file == null || repo == null) return;
    setState(() => _busy = true);
    try {
      final r = await repo.uploadImage(await file.readAsBytes());
      if (mounted) {
        setState(() {
          _cover = r.key;
          _coverUrl = r.url;
        });
      }
    } catch (e) {
      if (mounted) showReToast(context, '$e', ReToastType.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() async {
    final repo = NotesStore.instance.own;
    final name = _name.text.trim();
    if (repo == null || name.isEmpty) return;
    setState(() => _busy = true);
    final editing = widget.editing;
    if (editing != null) {
      try {
        // Saving sends the whole note, so take its blocks fresh from the server.
        final note = await repo.open(editing.id);
        note
          ..title = name
          ..subject = _subject
          ..cover = _cover
          ..coverUrl = _coverUrl;
        await repo.save(note);
        if (mounted) Navigator.of(context).pop(note);
      } catch (_) {
        if (mounted) {
          setState(() => _busy = false);
          showReToast(context, 'ذخیره ناموفق بود. دوباره امتحان کن.', ReToastType.error);
        }
      }
      return;
    }
    try {
      final p = _place;
      final note = await repo.create(
        title: name,
        subject: _index == null ? _subject : (p?.subject.title ?? ''),
        cover: _cover,
        blocks: widget.starter(),
        nodeId: p == null ? null : CurriculumIndex.nodeOf(p.subject, p.chapter, p.topic),
      );
      if (mounted) Navigator.of(context).pop(note);
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        showReToast(context, 'ساختن جزوه ناموفق بود. دوباره امتحان کن.', ReToastType.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _name.text.trim().isEmpty ? 'اسم جزوه‌ت' : _name.text.trim();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          NText(widget.editing == null ? 'جزوه جدید' : 'اسم و جلد', size: 20, weight: 1000, align: TextAlign.center),
          if (_index != null) ...[
            const SizedBox(height: 16),
            PlacePicker(index: _index!, place: _place, filled: widget.filled, onChanged: _setPlace),
            const SizedBox(height: 16),
          ] else ...[
            const SizedBox(height: 12),
            Center(child: BookCover(cover: _coverUrl ?? _cover, title: title, subject: _subject, width: 110)),
            const SizedBox(height: 16),
          ],
          const NText('اسمش', size: 14, weight: 900),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
            decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(20)),
            child: TextField(
              controller: _name,
              autofocus: widget.editing == null,
              maxLength: 80,
              textDirection: TextDirection.rtl,
              style: Kit.style(size: 16, weight: 800, height: 1.6),
              decoration: InputDecoration(
                  border: InputBorder.none, counterText: '', hintText: 'مثلا تنفس یاخته‌ای', hintStyle: Kit.style(size: 15, color: Kit.ghost, height: 1.6)),
              onChanged: (_) => setState(() {}),
            ),
          ),
          if (_index == null) ...[
            const SizedBox(height: 14),
            const NText('درس', size: 14, weight: 900),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final s in _subjects)
                GestureDetector(
                  onTap: () => setState(() => _subject = s),
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(color: _subject == s ? AppColors.black1 : AppColors.gray1, borderRadius: BorderRadius.circular(100)),
                    child:
                        Center(widthFactor: 1, child: NText(s, size: 13.5, weight: 800, color: _subject == s ? Colors.white : AppColors.black1, maxLines: 1)),
                  ),
                ),
            ]),
          ],
          const SizedBox(height: 14),
          Row(children: [
            const Expanded(child: NText('جلد', size: 14, weight: 900)),
            GestureDetector(
              onTap: _busy ? null : _upload,
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.add_photo_alternate_outlined, size: 17, color: AppColors.gray),
                SizedBox(width: 4),
                NText('یا عکس خودت رو بذار', size: 12.5, weight: 700, color: AppColors.gray),
              ]),
            ),
          ]),
          const SizedBox(height: 8),
          SizedBox(
            height: 92,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final (i, d) in PastelDesign.values.indexed)
                Semantics(
                  key: _cover == d.preset ? _selectedCover : null,
                  button: true,
                  selected: _cover == d.preset,
                  label: 'جلد ${faNum(i + 1)}',
                  child: GestureDetector(
                    onTap: () => setState(() {
                      _cover = d.preset;
                      _coverUrl = null;
                    }),
                    child: Container(
                      margin: const EdgeInsetsDirectional.only(end: 10),
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _cover == d.preset ? AppColors.black1 : Colors.transparent, width: 2),
                      ),
                      child: BookCover(cover: d.preset, title: '', width: 60, showLabel: false),
                    ),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 16),
          ReButton(text: widget.editing == null ? 'بسازش' : 'ذخیره', onPressed: _busy || _name.text.trim().isEmpty ? null : _create),
        ]),
      ),
    );
  }
}

/// What a long press on an own note on the shelf can do.
enum OwnNoteAction { edit, details, move, delete }

/// [canMove]: the tree is there, so «بذارش تو دفتر» shows.
Future<OwnNoteAction?> showOwnNoteActionsSheet(BuildContext context, OwnNote note, {bool canMove = false}) => _sheet<OwnNoteAction>(
      context,
      (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          Row(children: [
            BookCover(cover: note.coverForView, title: note.title, subject: note.subject, width: 44, showLabel: false),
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
          _ActionRow(icon: Icons.palette_outlined, label: 'اسم و جلد', onTap: () => Navigator.of(context).pop(OwnNoteAction.details)),
          if (canMove) _ActionRow(icon: Icons.drive_file_move_outline, label: 'بذارش تو دفتر', onTap: () => Navigator.of(context).pop(OwnNoteAction.move)),
          _ActionRow(
              icon: Icons.delete_outline_rounded, label: 'پاک کردن', color: AppColors.errorColor, onTap: () => Navigator.of(context).pop(OwnNoteAction.delete)),
        ]),
      ),
    );

class _ActionRow extends StatelessWidget {
  const _ActionRow({required this.icon, required this.label, required this.onTap, this.color = AppColors.black1});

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
          color: Colors.white,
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
                    cover: BookCover(cover: n.coverForView, title: n.title, width: 34, showLabel: false),
                    title: n.title,
                    sub: '${faNum(n.blockCount)} بلاک، جزوه خودم',
                    on: _into == n.id,
                    onTap: () => setState(() => _into = n.id),
                  ),
                _row(
                  cover: Container(
                    width: 34,
                    height: 45,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(8)),
                    child: const Icon(Icons.add_rounded, size: 18, color: AppColors.gray),
                  ),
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
  required List<({String id, String title, String kind})> forgot,
}) =>
    _sheet<List<String>>(context, (context) => _QuizResult(remembered: remembered, answered: answered, forgot: forgot));

class _QuizResult extends StatefulWidget {
  const _QuizResult({required this.remembered, required this.answered, required this.forgot});

  final int remembered;
  final int answered;
  final List<({String id, String title, String kind})> forgot;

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
        NText('${faNum(widget.remembered)} از ${faNum(widget.answered)} یادت بود', size: 22, weight: 1000, maxLines: 1),
        const SizedBox(height: 2),
        NText(
            none
                ? 'همه‌ش یادت بود. آفرین!'
                : widget.forgot.length == 1
                    ? 'این یکی یادت نبود. بفرستش تو جعبه تا سر وقتش دوباره ازت بپرسه.'
                    : 'این‌ها یادت نبود. بفرستشون تو جعبه تا سر وقتش دوباره ازت بپرسه.',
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
                  Semantics(
                    checked: _picked.contains(f.id),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _picked.contains(f.id) ? _picked.remove(f.id) : _picked.add(f.id)),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                        decoration: BoxDecoration(color: const Color(0xFFF3F3F7), borderRadius: BorderRadius.circular(14)),
                        child: Row(children: [
                          Icon(_picked.contains(f.id) ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                              size: 22, color: _picked.contains(f.id) ? AppColors.black1 : AppColors.gray),
                          const SizedBox(width: 8),
                          Expanded(child: NText(f.title, size: 13.5, weight: 800, maxLines: 2)),
                          const SizedBox(width: 8),
                          NText(f.kind, size: 11.5, weight: 800, color: AppColors.gray, maxLines: 1),
                        ]),
                      ),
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
            text: _picked.isEmpty ? 'یکی رو انتخاب کن' : '${faNum(_picked.length)} کارت بساز و بفرست تو جعبه',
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

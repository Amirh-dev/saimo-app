import 'package:simo_learn/presentation/widgets/net_image.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_card_formats.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_block_view.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/presentation/screens/notes/pastel_cover.dart';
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
  const CardChoice(this.format, {this.question = ''});

  final CardFormat format;
  final String question;
}

/// «از این … چه کارتی بسازم؟»: the formats that suit the block, each with
/// its card drawn; tapping the drawn card flips it, like in review.
Future<CardChoice?> showCardFormatSheet(BuildContext context, OwnBlock block, {String heading = ''}) =>
    _sheet<CardChoice>(context, (context) => _CardFormatSheet(block: block, heading: heading));

class _CardFormatSheet extends StatefulWidget {
  const _CardFormatSheet({required this.block, required this.heading});

  final OwnBlock block;
  final String heading;

  @override
  State<_CardFormatSheet> createState() => _CardFormatSheetState();
}

class _CardFormatSheetState extends State<_CardFormatSheet> {
  late final List<CardFormat> _formats = formatsFor(widget.block.type);
  int _index = 0;
  bool _flipped = false;
  final _question = TextEditingController();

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
        final words = wordsOf(pickText(b));
        if (words.length < 3) return null;
        final w = words.reduce((a, c) => c.word.length > a.word.length ? c : a).word;
        return makeCards(b, f, picks: [w]).firstOrNull;
      case FormatInput.question:
        return OwnCard(
            id: 'p',
            format: f.key,
            kind: ReviewKind.basic,
            front: _question.text.trim().isEmpty ? 'سوالی که خودت می‌نویسی' : _question.text.trim(),
            back: plainText(b.text));
      case FormatInput.boxes:
        return OwnCard(id: 'p', format: f.key, kind: ReviewKind.basic, front: 'یه جای عکس پوشیده‌ست', back: 'همون چیزی که زیرش بود');
      case FormatInput.none:
        return makeCards(b, f, heading: widget.heading).firstOrNull;
    }
  }

  int _count(CardFormat f) {
    if (f.input != FormatInput.none) return 1;
    return makeCards(widget.block, f, heading: widget.heading).length;
  }

  @override
  Widget build(BuildContext context) {
    final f = _formats[_index];
    final card = _preview(f);
    final count = _count(f);
    final canMake = switch (f.input) {
      FormatInput.question => _question.text.trim().isNotEmpty,
      FormatInput.none => count > 0,
      _ => true,
    };
    final cta = switch (f.input) {
      FormatInput.pick => 'کلمه‌ها رو انتخاب کن',
      FormatInput.boxes => 'روی عکس بکش',
      _ => count > 1 ? '${faNum(count)} کارت بساز' : 'بساز',
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          NText('از این ${widget.block.type.label} چه کارتی بسازم؟', size: 18, weight: 1000),
          const NText('کارت رو بزن تا مثل مرور برگرده.', size: 12.5, weight: 600, color: AppColors.gray),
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
          const SizedBox(height: 12),
          if (card != null)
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
                child: _FlipFace(key: ValueKey('${f.key}$_flipped'), card: card, back: _flipped),
              ),
            ),
          const SizedBox(height: 14),
          ReButton(text: cta, onPressed: canMake ? () => Navigator.of(context).pop(CardChoice(f, question: _question.text.trim())) : null),
          const SizedBox(height: 6),
          const NText('خودکار میره تو جعبه لایتنر', size: 11.5, weight: 700, color: AppColors.gray, align: TextAlign.center),
        ]),
      ),
    );
  }
}

class _FlipFace extends StatelessWidget {
  const _FlipFace({super.key, required this.card, required this.back});

  final OwnCard card;
  final bool back;

  @override
  Widget build(BuildContext context) {
    final front = card.kind == ReviewKind.cloze
        ? Text.rich(
            TextSpan(children: [
              for (final p in card.cloze)
                p.blank
                    ? WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Container(
                          width: 54,
                          height: 22,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: const BoxDecoration(color: Kit.lilac, border: Border(bottom: BorderSide(color: Kit.lilacInk, width: 2))),
                        ),
                      )
                    : TextSpan(text: p.text),
            ]),
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: Kit.style(size: 16, weight: 800, height: 1.9),
          )
        : NText(card.front, size: 16, weight: 800, align: TextAlign.center, height: 1.8);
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
Future<void> showSectionsSheet(BuildContext context,
    {required List<OwnBlock> blocks, required void Function(int blockIndex) onJump, required void Function(int from, int to) onMove}) {
  return _sheet<void>(context, (context) {
    return StatefulBuilder(builder: (context, setState) {
      final sections = sectionsOf(blocks);
      const dots = [Kit.pink, Kit.blue, Kit.yellow, Kit.mint, Kit.lilac];
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          const NText('بخش‌های جزوه', size: 18, weight: 1000),
          const NText('بزنی میری همون‌جا؛ بکشی کل بخش با همه بلاک‌هاش جابه‌جا میشه.', size: 12.5, weight: 600, color: AppColors.gray),
          const SizedBox(height: 12),
          Flexible(
            child: ReorderableListView(
              shrinkWrap: true,
              buildDefaultDragHandles: false,
              // [to] is the section's place once it has been taken out.
              onReorderItem: (from, to) {
                onMove(from, to);
                setState(() {});
              },
              children: [
                for (var i = 0; i < sections.length; i++)
                  Padding(
                    key: ValueKey('s$i${sections[i].title}'),
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ReorderableDelayedDragStartListener(
                      index: i,
                      child: GestureDetector(
                        onTap: () {
                          Navigator.of(context).pop();
                          onJump(sections[i].start);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(18)),
                          child: Row(children: [
                            Container(width: 12, height: 12, decoration: BoxDecoration(color: dots[i % 5], borderRadius: BorderRadius.circular(4))),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                NText(sections[i].title, size: 14, weight: 900, maxLines: 1),
                                NText('${faNum(sections[i].end - sections[i].start)} بلاک، ${faNum(sections[i].cards)} کارت',
                                    size: 11.5, weight: 700, color: AppColors.gray, maxLines: 1),
                              ]),
                            ),
                            ReorderableDragStartListener(
                                index: i,
                                child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.drag_indicator_rounded, color: Color(0xFFB5B5BD)))),
                          ]),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ]),
      );
    });
  });
}

const kOwnSubjects = ['زیست', 'شیمی', 'فیزیک', 'ریاضی', 'ادبیات', 'عربی', 'دینی', 'زبان'];

/// «جزوه جدید»: a name, a subject and a cover; the note opens ready to write.
Future<OwnNote?> showNewOwnNoteSheet(BuildContext context, {required List<OwnBlock> Function() starter}) =>
    _sheet<OwnNote>(context, (context) => _NewNoteSheet(starter: starter));

/// The same sheet, filled in, to change a note's name, subject and cover.
/// Returns the note as saved.
Future<OwnNote?> showEditOwnNoteSheet(BuildContext context, OwnNote note) =>
    _sheet<OwnNote>(context, (context) => _NewNoteSheet(starter: () => const [], editing: note));

class _NewNoteSheet extends StatefulWidget {
  const _NewNoteSheet({required this.starter, this.editing});

  final List<OwnBlock> Function() starter;
  final OwnNote? editing;

  @override
  State<_NewNoteSheet> createState() => _NewNoteSheetState();
}

class _NewNoteSheetState extends State<_NewNoteSheet> {
  late final _name = TextEditingController(text: widget.editing?.title ?? '');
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
      final note = await repo.create(title: name, subject: _subject, cover: _cover, blocks: widget.starter());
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
          const SizedBox(height: 12),
          Center(child: BookCover(cover: _coverUrl ?? _cover, title: title, subject: _subject, width: 110)),
          const SizedBox(height: 16),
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
                  child: Center(widthFactor: 1, child: NText(s, size: 13.5, weight: 800, color: _subject == s ? Colors.white : AppColors.black1, maxLines: 1)),
                ),
              ),
          ]),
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
enum OwnNoteAction { edit, details, delete }

Future<OwnNoteAction?> showOwnNoteActionsSheet(BuildContext context, OwnNote note) => _sheet<OwnNoteAction>(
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

/// Drawing boxes on a picture: each box becomes a card that hides it.
class BoxDrawScreen extends StatefulWidget {
  const BoxDrawScreen({super.key, required this.imageUrl, this.initial = const []});

  final String imageUrl;
  final List<ReviewMask> initial;

  @override
  State<BoxDrawScreen> createState() => _BoxDrawScreenState();
}

class _BoxDrawScreenState extends State<BoxDrawScreen> {
  late final List<ReviewMask> _boxes = [...widget.initial];
  Offset? _start;
  Rect? _drawing;

  @override
  Widget build(BuildContext context) {
    return NotesPage(
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
        child: ReButton(
          text: _boxes.isEmpty ? 'یه جا رو بکش' : '${faNum(_boxes.length)} کارت بساز',
          onPressed: _boxes.isEmpty ? null : () => Navigator.of(context).pop(_boxes),
        ),
      ),
      child: Column(children: [
        const NotesTopBar(title: 'روی عکس بپوشون', subtitle: 'هر جا که باید یادت بمونه رو بکش', close: true),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: Stack(children: [
                NetImage(widget.imageUrl, fit: BoxFit.contain),
                Positioned.fill(
                  child: LayoutBuilder(builder: (context, c) {
                    Rect pct(Rect r) =>
                        Rect.fromLTWH(r.left / c.maxWidth * 100, r.top / c.maxHeight * 100, r.width / c.maxWidth * 100, r.height / c.maxHeight * 100);
                    return GestureDetector(
                      onPanStart: (d) => setState(() => _start = d.localPosition),
                      onPanUpdate: (d) => setState(() => _drawing = Rect.fromPoints(_start!, d.localPosition)),
                      onPanEnd: (_) => setState(() {
                        final r = _drawing;
                        if (r != null && r.width > 12 && r.height > 8) {
                          final p = pct(r);
                          _boxes.add(ReviewMask(x: p.left, y: p.top, w: p.width, h: p.height, target: false));
                        }
                        _drawing = null;
                      }),
                      child: Stack(children: [
                        const Positioned.fill(child: ColoredBox(color: Colors.transparent)),
                        for (var i = 0; i < _boxes.length; i++)
                          Positioned(
                            left: _boxes[i].x / 100 * c.maxWidth,
                            top: _boxes[i].y / 100 * c.maxHeight,
                            width: _boxes[i].w / 100 * c.maxWidth,
                            height: _boxes[i].h / 100 * c.maxHeight,
                            child: GestureDetector(
                              onTap: () => setState(() => _boxes.removeAt(i)),
                              child: Container(
                                alignment: Alignment.center,
                                decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(8)),
                                child: NText(faNum(i + 1), size: 13, weight: 900, color: Colors.white, maxLines: 1),
                              ),
                            ),
                          ),
                        if (_drawing != null)
                          Positioned.fromRect(
                            rect: _drawing!,
                            child: Container(
                                decoration: BoxDecoration(
                                    color: AppColors.primary.withValues(alpha: 0.35),
                                    border: Border.all(color: AppColors.primary, width: 2),
                                    borderRadius: BorderRadius.circular(8))),
                          ),
                      ]),
                    );
                  }),
                ),
              ]),
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.only(bottom: 4),
          child: NText('روی هر جعبه بزنی پاک میشه.', size: 12, weight: 600, color: AppColors.gray, align: TextAlign.center),
        ),
      ]),
    );
  }
}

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

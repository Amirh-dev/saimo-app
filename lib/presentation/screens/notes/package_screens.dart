import 'package:flutter/material.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/presentation/screens/notes/pastel_cover.dart';
import 'package:simo_learn/presentation/screens/notes/sample_screens.dart';
import 'package:simo_learn/presentation/screens/notes/start_cards_screen.dart';
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:solar_icons/solar_icons.dart';

// Packages in the app: the parts list on a package's page, the "which cards go
// into your box" pick right after buying, and the gallery to flip through them.

/// The pastel pairs sections are coloured with, in turn.
const packagePalette = [
  (Kit.blue, Kit.blueInk),
  (Kit.mint, Kit.mintInk),
  (Kit.lilac, Kit.lilacInk),
  (Kit.pink, Kit.pinkInk),
  (Kit.yellow, Kit.yellowInk),
];

/// A real cover is worth seeing; a pastel one only marks the page.
double _heroCover(StoreNote n) => n.coverUrl != null && !n.coverUrl!.startsWith('preset:') ? 116 : 80;

String _toman(int v) => '${faNum(v)} تومان';

/// The chips under a package's title: what it holds.
List<String> packageChips(PackageTotals t) => [
      if (t.notes > 0) t.sections > 0 ? '${faNum(t.notes)} جزوه، ${faNum(t.sections)} بخش' : '${faNum(t.notes)} جزوه',
      if (t.exams > 0) '${faNum(t.exams)} آزمون',
      if (t.questions > 0) '${faNum(t.questions)} سؤال',
      if (t.cards > 0) '${faNum(t.cards)} فلش‌کارت',
    ];

Widget _chip(String t, {Color fill = AppColors.whiteSec, Color ink = AppColors.black1}) => Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(100)),
      child: Center(widthFactor: 1, child: NText(t, size: 12, weight: 900, color: ink, maxLines: 1)),
    );

Widget _icon(Color fill, Color ink, IconData icon, {double size = 48}) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(size * 0.3)),
      child: Icon(icon, size: size * 0.5, color: ink),
    );

/// The round box switch: white = not in the box, green = in it.
class BoxToggle extends StatelessWidget {
  const BoxToggle({super.key, required this.on, this.size = 30});
  final bool on;
  final double size;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: on ? kRightFill : AppColors.whiteSec,
          shape: BoxShape.circle,
          border: Border.all(color: on ? kRightFill : const ThemeColor(0xFFCFD3DC, 0xFF273C73), width: 1.6),
          boxShadow: on ? null : notesSoftShadow,
        ),
        child: Center(child: on ? Icon(Icons.check_rounded, size: size * 0.6, color: Colors.white) : BoxIcon(size: size * 0.55, color: AppColors.gray)),
      );
}

// ------------------------------------------------------------ the package's page

/// A package of card decks only, usually one deck a chapter.
bool isCardPackage(StoreNote n) {
  final t = n.package;
  return n.isPackage && t != null && t.decks > 0 && t.notes == 0 && t.exams == 0;
}

/// The decks of one package: their short names, and «فصل» or «دسته».
class DeckNames {
  DeckNames(List<StoreNote> decks) : parts = [for (final n in distinctNames([for (final d in decks) d.title])) chapterOf(n)];

  /// Each deck's chapter number, if it has one, and its own name.
  final List<(String?, String)> parts;

  /// Every deck is a chapter of the book.
  bool get book => parts.isNotEmpty && parts.every((p) => p.$1 != null);
  String get unit => book ? 'فصل' : 'دسته';
}

/// A chapter's number (or a card mark) on its colour.
class ChapterBadge extends StatelessWidget {
  const ChapterBadge({super.key, required this.index, required this.number, this.size = 40});
  final int index;
  final String? number;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (fill, ink) = packagePalette[index % packagePalette.length];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(size * 0.32)),
      child: number == null
          ? Icon(Icons.style_rounded, size: size * 0.5, color: ink)
          : NText(toPersianNumber(number!), size: size * 0.42, weight: 1000, color: ink, align: TextAlign.center, maxLines: 1),
    );
  }
}

Widget _heading(String t) => Padding(padding: const EdgeInsets.fromLTRB(4, 22, 4, 10), child: NText(t, size: 18, weight: 1000, maxLines: 1));

/// «چطور کمک می‌کند؟»: how bought cards are used, in three steps.
class CardSteps extends StatelessWidget {
  const CardSteps({super.key, this.unit});

  /// What a package is picked by («فصل» or «دسته»); null for a single deck.
  final String? unit;

  @override
  Widget build(BuildContext context) {
    final steps = [
      switch (unit) {
        null => ('کارت‌ها را به جعبهٔ لایتنر ببرید', 'شما می‌گویید هر روز چند کارت تازه بیاید'),
        'فصل' => ('فصلی را که می‌خوانید انتخاب کنید', 'کارت‌هایش به جعبهٔ لایتنر شما می‌رود'),
        _ => ('یک دسته را انتخاب کنید', 'کارت‌هایش به جعبهٔ لایتنر شما می‌رود'),
      },
      ('هر روز چند دقیقه مرور کنید', 'سؤال را ببینید، جواب بدهید و کارت را برگردانید'),
      ('سخت‌ها زودتر برمی‌گردند', 'هر کارت پیش از فراموش شدن دوباره می‌آید'),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _heading('چطور کمک می‌کند؟'),
      NCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Column(children: [
          for (final (i, (title, sub)) in steps.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: packagePalette[i].$1, shape: BoxShape.circle),
                  child: NText(faNum(i + 1), size: 14, weight: 1000, color: packagePalette[i].$2, maxLines: 1),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    NText(title, size: 14, weight: 900, maxLines: 1),
                    NText(sub, size: 12, weight: 600, color: AppColors.gray, maxLines: 2),
                  ]),
                ),
              ]),
            ),
        ]),
      ),
    ]);
  }
}

/// The hero and the parts of a package, for [NoteDetailScreen].
class PackageBody extends StatelessWidget {
  const PackageBody({super.key, required this.detail, required this.onOpen, required this.onSample, this.onCards});

  final NoteDetail detail;

  /// Opens a free section of one of the notes.
  final void Function(NoteSample) onSample;
  final void Function(StoreNote) onOpen;

  /// Once owned: which cards go into the box, and how many a day.
  final VoidCallback? onCards;

  @override
  Widget build(BuildContext context) {
    final note = detail.note;
    final totals = note.package ?? const PackageTotals();
    final notes = detail.items.where((n) => !n.isExam && !n.isDeck).toList();
    final exams = detail.items.where((n) => n.isExam).toList();
    final decks = detail.items.where((n) => n.isDeck).toList();
    final names = DeckNames(decks);
    final cardsOnly = decks.isNotEmpty && notes.isEmpty && exams.isEmpty;
    final withCards = detail.items.where((n) => !n.isExam && n.cardCount > 0);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
        decoration: BoxDecoration(color: Kit.blue, borderRadius: BorderRadius.circular(28)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                NText(note.title, size: 21, weight: 1000, maxLines: 3, height: 1.5),
                if (note.subtitle != null) NText(note.subtitle!, size: 13, weight: 600, color: Kit.muted, maxLines: 2, height: 1.8),
                if (note.author != null) NText('از ${note.author!.displayName}', size: 12, weight: 600, color: Kit.muted, maxLines: 1),
              ]),
            ),
            const SizedBox(width: 8),
            BookCover(title: note.title, subject: note.subject, cover: note.coverUrl, width: _heroCover(note)),
          ]),
          const SizedBox(height: 14),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final c in cardsOnly ? ['${faNum(decks.length)} ${names.unit}', '${faNum(totals.cards)} کارت'] : packageChips(totals)) _chip(c, ink: Kit.blueInk),
          ]),
        ]),
      ),
      if (note.owned && onCards != null && withCards.isNotEmpty) ...[
        const SizedBox(height: 12),
        NCard(
          onTap: onCards,
          child: Row(children: [
            const BoxIcon(size: 22, color: AppColors.black1),
            const SizedBox(width: 10),
            Expanded(
              child: NText(withCards.any((n) => n.cardsLeft > 0) ? 'اضافه کردن کارت‌ها به جعبه' : 'تعداد کارت تازه در روز', size: 14, weight: 800, maxLines: 1),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.gray),
          ]),
        ),
      ],
      if (detail.description != null) ...[
        const SizedBox(height: 14),
        NText(detail.description!, size: 13.5, weight: 500, height: 1.9),
      ],
      if (!note.owned && cardsOnly) CardSteps(unit: names.unit),
      if (!note.owned)
        if (cardsOnly && detail.cardSamples.isNotEmpty)
          SampleCardPair(samples: detail.cardSamples, unit: names.unit)
        else
          SamplesBlock(samples: detail.samples, cardSamples: detail.cardSamples, onSection: onSample),
      _heading(cardsOnly ? '${names.unit}‌های این بسته' : 'در این بسته'),
      if (cardsOnly)
        NCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(children: [
            for (final (i, n) in decks.indexed)
              Semantics(
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onOpen(n),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(children: [
                      ChapterBadge(index: i, number: names.parts[i].$1, size: 28),
                      const SizedBox(width: 10),
                      Expanded(child: NText(names.parts[i].$2, size: 13.5, weight: 800, maxLines: 2, height: 1.5)),
                      const SizedBox(width: 8),
                      NText(
                        [
                          '${faNum(n.cardCount)} کارت',
                          if (note.owned && (n.progress?.cardsInBox ?? 0) > 0) 'در جعبه' else if (!note.owned && n.owned) 'دارید',
                        ].join('، '),
                        size: 12,
                        weight: 600,
                        color: AppColors.gray,
                        maxLines: 1,
                      ),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      for (final n in notes)
        _Part(
          art: BookCover(title: n.title, subject: n.subject, cover: n.coverUrl, width: 46, showLabel: false),
          title: n.title,
          sub: n.sectionCount > 0 ? '${faNum(n.sectionCount)} بخش${n.cardCount > 0 ? '، ${faNum(n.cardCount)} فلش‌کارت' : ''}' : 'جزوه',
          price: _alone(n),
          onTap: () => onOpen(n),
        ),
      if (exams.isNotEmpty)
        _Part(
          art: _icon(Kit.mint, Kit.mintInk, SolarIconsBold.clipboardCheck),
          title: '${faNum(exams.length)} آزمون',
          sub: '${faNum(exams.fold<int>(0, (a, e) => a + e.questionCount))} سؤال',
          extra: _ExamList(exams: exams, onOpen: onOpen),
        ),
      if (!cardsOnly)
        for (final (i, n) in decks.indexed)
          _Part(
            art: n.coverUrl == null
                ? _icon(Kit.yellow, Kit.yellowInk, Icons.style_rounded)
                : BookCover(title: n.title, subject: n.subject, cover: n.coverUrl, width: 46, showLabel: false),
            title: names.parts[i].$1 == null ? names.parts[i].$2 : 'فصل ${toPersianNumber(names.parts[i].$1!)}، ${names.parts[i].$2}',
            sub: 'دستهٔ فلش‌کارت، ${faNum(n.cardCount)} کارت',
            price: _alone(n),
            onTap: () => onOpen(n),
          ),
      if (!cardsOnly)
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
          child: NText('${note.owned ? '' : 'پس از خرید، '}هر کدام را در بخش خودش در کوله‌پشتی می‌بینید.', size: 12.5, weight: 600, color: AppColors.gray, height: 1.8),
        ),
    ]);
  }

  static String? _alone(StoreNote n) {
    if (n.owned) return 'دارید';
    if (n.comesWithNote) return 'فقط در بسته';
    if (n.isFree) return 'رایگان';
    return 'جدا ${faNum(n.priceToman)}';
  }
}

class _Part extends StatelessWidget {
  const _Part({required this.art, required this.title, required this.sub, this.price, this.extra, this.onTap});
  final Widget art;
  final String title;
  final String sub;
  final String? price;
  final Widget? extra;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(22), boxShadow: notesSoftShadow),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              SizedBox(width: 50, height: 62, child: Center(child: art)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  NText(title, size: 14.5, weight: 900, maxLines: 2, height: 1.5),
                  NText(sub, size: 12, weight: 600, color: AppColors.gray, maxLines: 1),
                ]),
              ),
              if (price != null) NText(price!, size: 12, weight: 800, color: AppColors.gray, maxLines: 1),
            ]),
            if (extra != null) ...[const SizedBox(height: 10), extra!],
          ]),
        ),
      );
}

/// The package's exam sets: three, then the rest behind a tap.
class _ExamList extends StatefulWidget {
  const _ExamList({required this.exams, required this.onOpen});
  final List<StoreNote> exams;
  final void Function(StoreNote) onOpen;

  @override
  State<_ExamList> createState() => _ExamListState();
}

class _ExamListState extends State<_ExamList> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final shown = _all ? widget.exams : widget.exams.take(3).toList();
    final rest = widget.exams.length - shown.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(16)),
      child: Column(children: [
        for (final e in shown)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => widget.onOpen(e),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                Container(width: 6, height: 6, decoration: const BoxDecoration(color: Kit.mintInk, shape: BoxShape.circle)),
                const SizedBox(width: 10),
                Expanded(child: NText(e.title, size: 13, weight: 800, maxLines: 1)),
                if (e.isFree && !e.comesWithNote) ...[_chip('رایگان', fill: kRightSoft, ink: kRightInk), const SizedBox(width: 8)],
                NText('${faNum(e.questionCount)} سؤال', size: 11.5, weight: 600, color: AppColors.gray, maxLines: 1),
              ]),
            ),
          ),
        if (rest > 0)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _all = true),
            child: Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 6),
              child: Row(children: [
                NText('${faNum(rest)} آزمون دیگر را ببینید', size: 12.5, weight: 900, maxLines: 1),
                const Icon(Icons.expand_more_rounded, size: 20, color: AppColors.gray),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// The package's price and buy button.
class PackageBuyBar extends StatelessWidget {
  const PackageBuyBar({super.key, required this.note, required this.buying, required this.onBuy, this.confirming = false, this.label = 'خرید بسته'});
  final StoreNote note;
  final String label;
  final bool buying;

  /// Paid, waiting for the bank: no second purchase meanwhile.
  final bool confirming;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final separate = note.package?.separateToman ?? 0;
    return Row(children: [
      Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        NText(note.isFree ? 'رایگان' : _toman(note.priceToman), size: 17, weight: 1000, maxLines: 1),
        if (note.listPriceToman > note.priceToman && !note.isFree) DiscountLine(note: note)
        else if (separate > note.priceToman) NText('جدا جدا ${faNum(separate)}', size: 12, weight: 600, color: AppColors.gray, maxLines: 1)
        else if (!note.isFree) const NText('یک بار، برای همیشه', size: 11.5, weight: 600, color: AppColors.gray, maxLines: 1),
      ]),
      const SizedBox(width: 14),
      Expanded(
        child: confirming ? const ConfirmingPayment() : GestureDetector(
          onTap: buying ? null : onBuy,
          child: Container(
            height: 54,
            decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(100)),
            child: Center(
              child: buying
                  ? const ReDotsLoader(color: Colors.white)
                  : NText(note.isFree ? 'برداشتن رایگان' : label, size: 15.5, weight: 900, color: Colors.white, maxLines: 1),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// In place of the buy button while the bank confirms a payment.
class ConfirmingPayment extends StatelessWidget {
  const ConfirmingPayment({super.key});

  @override
  Widget build(BuildContext context) => Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(100)),
        child: const NText('پرداخت در حال تأیید است', size: 14, weight: 800, maxLines: 1),
      );
}

/// A row on a note's or exam's page: it also comes in this package.
class InPackageRow extends StatelessWidget {
  const InPackageRow({super.key, required this.package, required this.onTap});
  final StoreNote package;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => NCard(
        onTap: onTap,
        color: Kit.blue,
        child: Row(children: [
          _icon(AppColors.whiteSec, Kit.blueInk, SolarIconsBold.boxMinimalistic, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              NText('در «${package.title}» هم هست', size: 13.5, weight: 900, maxLines: 2, height: 1.5),
              if (package.package != null) NText(packageChips(package.package!).join('، '), size: 11.5, weight: 600, color: Kit.muted, maxLines: 1),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: Kit.blueInk),
        ]),
      );
}

// ------------------------------------------------------------ a card deck's page

/// The hero, a few sample cards and the packages of a card deck, for
/// [NoteDetailScreen]. Before buying only the fronts are shown.
class DeckBody extends StatelessWidget {
  const DeckBody({super.key, required this.detail, required this.onOpen, required this.onPick, required this.onReview, this.onDaily});

  final NoteDetail detail;
  final void Function(StoreNote) onOpen;
  final VoidCallback onPick;
  final VoidCallback onReview;

  /// Changes how many new cards come a day.
  final VoidCallback? onDaily;

  @override
  Widget build(BuildContext context) {
    final note = detail.note;
    final topics = <String>{for (final c in detail.cardPreview) if (c.sectionTitle.isNotEmpty) c.sectionTitle};
    final inBox = note.progress?.cardsInBox ?? 0;
    final due = note.progress?.boxCount ?? 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
        decoration: BoxDecoration(color: Kit.yellow, borderRadius: BorderRadius.circular(28)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                NText(note.title, size: 21, weight: 1000, maxLines: 3, height: 1.5),
                if (note.subtitle != null) NText(note.subtitle!, size: 13, weight: 600, color: Kit.muted, maxLines: 2, height: 1.8),
                if (note.author != null) NText('از ${note.author!.displayName}', size: 12, weight: 600, color: Kit.muted, maxLines: 1),
              ]),
            ),
            const SizedBox(width: 8),
            BookCover(title: note.title, subject: note.subject, cover: note.coverUrl, width: _heroCover(note)),
          ]),
          const SizedBox(height: 14),
          Wrap(spacing: 6, runSpacing: 6, children: [
            _chip('${faNum(note.cardCount)} فلش‌کارت', ink: Kit.yellowInk),
            if (note.subject.isNotEmpty) _chip([note.subject, gradeLabel(note.grade)].where((s) => s.isNotEmpty).join('، '), ink: Kit.yellowInk),
            if (note.owned) _chip('${faNum(inBox)} تا در جعبه', fill: kRightSoft, ink: kRightInk),
          ]),
        ]),
      ),
      if (detail.description != null) ...[
        const SizedBox(height: 14),
        NText(detail.description!, size: 13.5, weight: 500, height: 1.9),
      ],
      if (note.owned) ...[
        const SizedBox(height: 14),
        if (note.cardsLeft > 0) CardsLeftRow(left: note.cardsLeft, onTap: onPick, what: 'این دسته'),
        if (note.cardsLeft == 0)
          NCard(
            onTap: onPick,
            child: const Row(children: [
              Icon(Icons.style_rounded, size: 22, color: Kit.yellowInk),
              SizedBox(width: 10),
              Expanded(child: NText('کارت‌های این دسته', size: 14, weight: 800, maxLines: 1)),
              Icon(Icons.chevron_right_rounded, color: AppColors.gray),
            ]),
          ),
        if (inBox > 0 && onDaily != null) ...[
          const SizedBox(height: 10),
          NCard(
            onTap: onDaily,
            child: const Row(children: [
              Icon(Icons.today_rounded, size: 22, color: AppColors.black1),
              SizedBox(width: 10),
              Expanded(child: NText('تعداد کارت تازه در روز', size: 14, weight: 800, maxLines: 1)),
              Icon(Icons.chevron_right_rounded, color: AppColors.gray),
            ]),
          ),
        ],
        if (due > 0) ...[
          const SizedBox(height: 10),
          NCard(
            onTap: onReview,
            child: Row(children: [
              const BoxIcon(size: 22, color: AppColors.black1),
              const SizedBox(width: 10),
              Expanded(child: NText('مرور امروز (${faNum(due)} کارت)', size: 14, weight: 800, maxLines: 1)),
              const Icon(Icons.chevron_right_rounded, color: AppColors.gray),
            ]),
          ),
        ],
      ],
      if (!note.owned) const CardSteps(),
      if (!note.owned && detail.cardSamples.isNotEmpty) ...[
        const Padding(padding: EdgeInsets.fromLTRB(4, 22, 4, 2), child: NText('پیش از خرید امتحان کنید', size: 18, weight: 1000, maxLines: 1)),
        CardSamples(samples: detail.cardSamples),
      ] else if (detail.cardPreview.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 22, 4, 2),
          child: NText(note.owned ? 'چند کارت اول' : 'نمونهٔ کارت‌ها', size: 18, weight: 1000, maxLines: 1),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
          child: NText(
            note.owned
                ? 'برای دیدن همه و انتخاب کارت‌ها، روی «${note.cardsLeft > 0 ? 'ببینید' : 'کارت‌های این دسته'}» بزنید.'
                : '${faNum(detail.cardPreview.length)} کارت از ${faNum(note.cardCount)} تا${topics.isEmpty ? '' : '، از ${topics.join('، ')}'}. جواب آن‌ها پس از خرید باز می‌شود.',
            size: 12.5,
            weight: 600,
            color: AppColors.gray,
            maxLines: 3,
            height: 1.8,
          ),
        ),
        LayoutBuilder(builder: (context, box) {
          const gap = 12.0;
          final w = (box.maxWidth - gap * 2) / 3;
          return Wrap(spacing: gap, runSpacing: gap, children: [
            for (var i = 0; i < detail.cardPreview.length; i++)
              CardThumb(
                card: PickedCard(note.id, detail.cardPreview[i], packagePalette[4].$1, packagePalette[4].$2),
                width: w,
                height: w * 1.2,
                toggle: false,
              ),
          ]);
        }),
      ],
      if (!note.owned) ...[
        for (final p in detail.packages) ...[
          const SizedBox(height: 12),
          InPackageRow(package: p, onTap: () => onOpen(p)),
        ],
      ],
    ]);
  }
}

// ------------------------------------------------------------ right after buying: which cards go into the box

/// Picking cards by hand: the cards of [parts], one button for all of them,
/// and a tap on any card opens the gallery. Pops true when «همه» was tapped on
/// more than [kAllAtOnceLimit] cards: the caller asks how many a day.
class CardPickScreen extends StatefulWidget {
  const CardPickScreen({super.key, required this.parts, this.justBought = false, this.title});

  /// The package's parts; notes with cards are picked from.
  final List<StoreNote> parts;
  final bool justBought;
  final String? title;

  @override
  State<CardPickScreen> createState() => _CardPickScreenState();
}

class PickedCard {
  PickedCard(this.noteId, this.card, this.fill, this.ink);
  final String noteId;
  NoteCardPick card;
  final Color fill;
  final Color ink;
}

class _CardPickScreenState extends State<CardPickScreen> {
  List<PickedCard>? _cards;
  bool _failed = false;
  bool _adding = false;

  List<StoreNote> get _notes => widget.parts.where((n) => !n.isExam && n.cardCount > 0).toList();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = NotesStore.instance.repository;
    if (repo == null) return;
    setState(() => _failed = false);
    try {
      final out = <PickedCard>[];
      var colour = 0;
      for (final n in _notes) {
        final cards = await repo.noteCards(n.id);
        final sectionColour = <String, int>{};
        for (final c in cards) {
          final i = sectionColour.putIfAbsent(c.sectionKey, () => colour++);
          final (fill, ink) = packagePalette[i % packagePalette.length];
          out.add(PickedCard(n.id, c, fill, ink));
        }
      }
      if (mounted) setState(() => _cards = out);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  int get _inBox => _cards?.where((c) => c.card.inBox).length ?? 0;

  Future<void> _addAll() async {
    final repo = NotesStore.instance.repository;
    final cards = _cards;
    if (repo == null || cards == null || _adding) return;
    if (cards.length - _inBox > kAllAtOnceLimit) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() => _adding = true);
    try {
      for (final id in {for (final c in cards) c.noteId}) {
        await repo.setCardsInBox(id, all: true);
      }
      for (final c in cards) {
        c.card = c.card.withInBox(true);
      }
      NotesStore.instance.changed();
      if (!mounted) return;
      showReToast(context, 'همهٔ کارت‌ها به جعبه رفت.', ReToastType.success);
      Navigator.of(context).pop();
    } catch (error) {
      if (mounted) showReToast(context, errorText(error, 'کارت‌ها اضافه نشد. دوباره امتحان کنید.'), ReToastType.error);
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  final _busy = <PickedCard>{};

  /// The box switch on a card: straight into the box or out of it.
  Future<void> _toggle(PickedCard c) async {
    final repo = NotesStore.instance.repository;
    if (repo == null || _adding || !_busy.add(c)) return;
    final on = !c.card.inBox;
    setState(() => c.card = c.card.withInBox(on));
    try {
      await repo.setInBox(c.noteId, ReviewSource.card, c.card.key, on);
      NotesStore.instance.changed();
    } catch (error) {
      c.card = c.card.withInBox(!on);
      if (mounted) showReToast(context, errorText(error, 'این کار انجام نشد. دوباره امتحان کنیدید.'), ReToastType.error);
    } finally {
      _busy.remove(c);
      if (mounted) setState(() {});
    }
  }

  Future<void> _openGallery(int index) async {
    final cards = _cards;
    if (cards == null) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CardGalleryScreen(cards: cards, start: index)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cards = _cards;
    final left = (cards?.length ?? 0) - _inBox;
    return NotesPage(
      bottom: cards == null || cards.isEmpty
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (left > 0)
                  GestureDetector(
                    onTap: _addAll,
                    child: Container(
                      height: 54,
                      decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(100)),
                      child: _adding
                          ? const Center(child: ReDotsLoader(color: Colors.white))
                          : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                              const Icon(Icons.done_all_rounded, size: 22, color: Colors.white),
                              const SizedBox(width: 8),
                              NText(_inBox == 0 ? 'همهٔ ${faNum(cards.length)} تا را به جعبه ببرید' : '${faNum(left)} کارت باقی‌مانده را هم ببرید',
                                  size: 15.5, weight: 900, color: Colors.white, maxLines: 1),
                            ]),
                    ),
                  ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: NText(left == 0 ? 'تمام' : 'بعداً انتخاب می‌کنم', size: 13.5, weight: 800, color: AppColors.gray, maxLines: 1),
                ),
              ]),
            ),
      child: ListView(padding: EdgeInsets.zero, children: [
        NotesTopBar(title: widget.title ?? (widget.justBought ? 'بسته مال شما شد' : 'کارت‌های بسته'), close: true),
        if (widget.justBought && !(widget.parts.length == 1 && widget.parts.first.isDeck))
          Container(
            margin: const EdgeInsets.fromLTRB(18, 4, 18, 0),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(22), boxShadow: notesSoftShadow),
            child: Column(children: [
              for (final n in widget.parts.where((n) => !n.isExam)) _done(n.title, n.isDeck ? 'در فلش‌کارت‌ها' : 'در جزوه‌ها'),
              if (widget.parts.any((n) => n.isExam)) _done('${faNum(widget.parts.where((n) => n.isExam).length)} آزمون', 'در آزمون‌ها'),
            ]),
          ),
        if (_failed)
          NMessage(title: 'کارت‌ها باز نشد', body: 'اینترنت خود را بررسی کنید.', action: 'دوباره امتحان کنید', onAction: _load)
        else if (cards == null)
          const Padding(padding: EdgeInsets.all(40), child: Center(child: ReDotsLoader(color: AppColors.black1)))
        else if (cards.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 4),
            child: Row(children: [
              const Expanded(child: NText('کدام کارت‌ها به جعبه بروند؟', size: 18, weight: 1000, maxLines: 1)),
              _chip('${faNum(_inBox)} از ${faNum(cards.length)}', fill: kRightSoft, ink: kRightInk),
            ]),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(22, 0, 22, 16),
            child: NText('دکمهٔ گوشهٔ هر کارت آن را به جعبه می‌برد. برای بزرگ دیدن، روی خود کارت بزنید.', size: 12.5, weight: 600, color: AppColors.gray, maxLines: 2),
          ),
          ..._groups(cards),
          const SizedBox(height: 20),
        ],
      ]),
    );
  }

  Widget _done(String t, String where) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          const Icon(Icons.check_circle_rounded, size: 20, color: kRightInk),
          const SizedBox(width: 8),
          Expanded(child: NText(t, size: 13.5, weight: 800, maxLines: 1)),
          NText(where, size: 12, weight: 700, color: AppColors.gray, maxLines: 1),
        ]),
      );

  List<Widget> _groups(List<PickedCard> cards) {
    final out = <Widget>[];
    var i = 0;
    while (i < cards.length) {
      final start = i;
      final c = cards[i];
      while (i < cards.length && cards[i].noteId == c.noteId && cards[i].card.sectionKey == c.card.sectionKey) {
        i++;
      }
      final end = i;
      out.add(Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
            child: Row(children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: c.ink, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Flexible(child: NText(c.card.sectionTitle.isEmpty ? 'کارت‌ها' : c.card.sectionTitle, size: 14, weight: 900, maxLines: 1)),
              const SizedBox(width: 6),
              NText('${faNum(end - start)} کارت', size: 12, weight: 600, color: AppColors.gray, maxLines: 1),
            ]),
          ),
          LayoutBuilder(builder: (context, box) {
            const gap = 12.0;
            final w = (box.maxWidth - gap * 2) / 3;
            return Wrap(spacing: gap, runSpacing: gap + 4, children: [
              for (var k = start; k < end; k++)
                GestureDetector(
                  onTap: () => _openGallery(k),
                  child: CardThumb(card: cards[k], width: w, height: w * 1.2, onToggle: () => _toggle(cards[k])),
                ),
            ]);
          }),
        ]),
      ));
    }
    return out;
  }
}

/// A small card: a note-coloured frame with its front, and the box switch.
class CardThumb extends StatelessWidget {
  const CardThumb({super.key, required this.card, this.width = 106, this.height = 128, this.toggle = true, this.onToggle});
  final PickedCard card;

  /// A tap on the box switch itself.
  final VoidCallback? onToggle;
  final double width;
  final double height;
  final bool toggle;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: height,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: Container(
              padding: const EdgeInsets.fromLTRB(9, 12, 9, 9),
              decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(16), border: Border.all(color: card.fill, width: 3)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(width: 18, height: 4, decoration: BoxDecoration(color: card.ink, borderRadius: BorderRadius.circular(9))),
                const SizedBox(height: 7),
                if (card.card.isPicture)
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: OverflowBox(
                        minHeight: 0,
                        maxHeight: double.infinity,
                        child: PickPicture(card: card.card),
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: Text(card.card.front,
                        style: Kit.style(size: 11, weight: 800, color: Kit.ink, height: 1.65), maxLines: height < 110 ? 3 : 4, overflow: TextOverflow.ellipsis),
                  ),
              ]),
            ),
          ),
          if (toggle) PositionedDirectional(top: -7, end: -7, child: BoxToggle(on: card.card.inBox, size: 28)),
          // Taps outside the card don't reach it, so the switch is tapped
          // through its corner of the card.
          if (toggle && onToggle != null)
            PositionedDirectional(
              top: 0,
              end: 0,
              width: 44,
              height: 44,
              child: Semantics(
                button: true,
                toggled: card.card.inBox,
                label: card.card.inBox ? 'برداشتن از جعبه' : 'گذاشتن در جعبه',
                child: GestureDetector(key: ValueKey('box-${card.card.key}'), behavior: HitTestBehavior.opaque, onTap: onToggle),
              ),
            ),
        ]),
      );
}

/// A picture card's picture, with its hidden places covered or [open].
class PickPicture extends StatelessWidget {
  const PickPicture({super.key, required this.card, this.open = false});
  final NoteCardPick card;
  final bool open;

  @override
  Widget build(BuildContext context) => NoteImage(
        card.frontImageUrl!,
        fitWidth: true,
        overlay: LayoutBuilder(builder: (context, c) {
          final size = c.biggest;
          return Stack(children: [
            for (final m in card.masks)
              Positioned(
                left: size.width * m.x / 100,
                top: size.height * m.y / 100,
                width: size.width * m.w / 100,
                height: size.height * m.h / 100,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: open ? null : AppColors.primary,
                    border: open ? Border.all(color: kRightInk, width: 1.5) : null,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
          ]);
        }),
      );
}

// ------------------------------------------------------------ the gallery

/// Cards one at a time, like a photo gallery: swipe or use the arrows, tap to
/// flip, and the middle button puts the card into the box or takes it out.
/// Before buying ([sample]) there is no box yet: the middle button flips.
class CardGalleryScreen extends StatefulWidget {
  const CardGalleryScreen({super.key, required this.cards, this.start = 0, this.sample = false});
  final bool sample;
  final List<PickedCard> cards;
  final int start;

  @override
  State<CardGalleryScreen> createState() => _CardGalleryScreenState();
}

class _CardGalleryScreenState extends State<CardGalleryScreen> {
  /// A dark stage in both themes; deeper in the dark one, where the cards are
  /// navy themselves.
  static const _dark = ThemeColor(0xFF1C1C22, 0xFF080B18);
  late final PageController _pages = PageController(initialPage: widget.start, viewportFraction: 0.74);
  late int _index = widget.start;
  final _flipped = <int>{};
  final _busy = <int>{};

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  int get _inBox => widget.cards.where((c) => c.card.inBox).length;

  void _go(int delta) {
    final to = (_index + delta).clamp(0, widget.cards.length - 1);
    _pages.animateToPage(to, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
  }

  Future<void> _toggle() async {
    final repo = NotesStore.instance.repository;
    final i = _index;
    final c = widget.cards[i];
    if (repo == null || _busy.contains(i)) return;
    final on = !c.card.inBox;
    setState(() {
      _busy.add(i);
      c.card = c.card.withInBox(on);
    });
    try {
      await repo.setInBox(c.noteId, ReviewSource.card, c.card.key, on);
      NotesStore.instance.changed();
    } catch (error) {
      if (!mounted) return;
      setState(() => c.card = c.card.withInBox(!on));
      showReToast(context, errorText(error, 'کار ناموفق بود. دوباره امتحان کنید.'), ReToastType.error);
    } finally {
      if (mounted) setState(() => _busy.remove(i));
    }
  }

  void _flip(int i) => setState(() => _flipped.contains(i) ? _flipped.remove(i) : _flipped.add(i));

  /// One side of a card: its picture, if it has one, and its text.
  Widget _face(NoteCardPick card, bool back) {
    final picture = card.isPicture;
    final image = back ? card.backImageUrl : card.frontImageUrl;
    final text = back
        ? card.back
        : picture
            ? 'نام جاهای پوشیده چیست؟'
            : card.front;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (picture)
        ClipRRect(borderRadius: BorderRadius.circular(12), child: PickPicture(card: card, open: back))
      else if (image != null)
        ClipRRect(borderRadius: BorderRadius.circular(12), child: NoteImage(image, fitWidth: true)),
      if ((picture || image != null) && text.isNotEmpty) const SizedBox(height: 12),
      if (text.isNotEmpty || (!picture && image == null))
        Text(
          text.isEmpty ? 'این کارت متنی ندارد.' : text,
          style: Kit.style(size: picture ? 15 : 20, weight: 900, color: Kit.ink, height: 1.8),
          textAlign: TextAlign.center,
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final cards = widget.cards;
    final current = cards[_index];
    Widget round(IconData icon, VoidCallback? onTap, String label) => Semantics(
          button: true,
          label: label,
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: onTap == null ? 0.05 : 0.12), shape: BoxShape.circle),
              child: Icon(icon, size: 28, color: Colors.white.withValues(alpha: onTap == null ? 0.3 : 1)),
            ),
          ),
        );
    return Scaffold(
      backgroundColor: _dark,
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
              child: Row(children: [
                round(Icons.close_rounded, () => Navigator.of(context).pop(), 'بستن'),
                const Spacer(),
                NText('${faNum(_index + 1)} از ${faNum(cards.length)}', size: 15, weight: 900, color: Colors.white, maxLines: 1),
                const Spacer(),
                widget.sample ? _chip('نمونه', fill: AppColors.primary, ink: Colors.white) : _chip('${faNum(_inBox)} تا در جعبه', fill: kRightFill, ink: Colors.white),
              ]),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: PageView.builder(
                controller: _pages,
                itemCount: cards.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, i) {
                  final c = cards[i];
                  final back = _flipped.contains(i);
                  return AnimatedScale(
                    scale: i == _index ? 1 : 0.88,
                    duration: const Duration(milliseconds: 200),
                    child: AnimatedOpacity(
                      opacity: i == _index ? 1 : 0.45,
                      duration: const Duration(milliseconds: 200),
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: 0.76,
                          child: GestureDetector(
                            onTap: () => _flip(i),
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                              padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
                              decoration: BoxDecoration(
                                color: back ? c.fill : AppColors.whiteSec,
                                borderRadius: BorderRadius.circular(28),
                                border: Border.all(color: c.fill, width: 6),
                              ),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: _chip(c.card.sectionTitle.isEmpty ? 'کارت' : c.card.sectionTitle, fill: back ? AppColors.whiteSec : c.fill, ink: c.ink),
                                ),
                                Expanded(
                                  child: Center(
                                    child: SingleChildScrollView(
                                      padding: const EdgeInsets.symmetric(vertical: 10),
                                      child: _face(c.card, back),
                                    ),
                                  ),
                                ),
                                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                  const Icon(Icons.touch_app_rounded, size: 17, color: Kit.muted),
                                  const SizedBox(width: 4),
                                  NText(back ? 'بزنید تا سؤال را ببینید' : 'بزنید تا جوابش را ببینید', size: 12, weight: 700, color: Kit.muted, maxLines: 1),
                                ]),
                              ]),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Row(children: [
                // RTL: the previous card is on the right. The chevrons mirror
                // themselves, so "left" here points right.
                round(Icons.chevron_left_rounded, _index > 0 ? () => _go(-1) : null, 'کارت قبلی'),
                const Spacer(),
                GestureDetector(
                  onTap: widget.sample ? () => _flip(_index) : _toggle,
                  child: Column(children: [
                    if (widget.sample)
                      Container(
                        width: 76,
                        height: 76,
                        decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                        child: const Icon(Icons.flip_rounded, size: 34, color: Colors.white),
                      )
                    else AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(color: current.card.inBox ? kRightFill : AppColors.whiteSec, shape: BoxShape.circle),
                      child: Center(
                        child: current.card.inBox
                            ? const Icon(Icons.check_rounded, size: 36, color: Colors.white)
                            : const BoxIcon(size: 34, color: AppColors.black1),
                      ),
                    ),
                    const SizedBox(height: 8),
                    NText(widget.sample ? (_flipped.contains(_index) ? 'دیدن سؤال' : 'دیدن جواب') : current.card.inBox ? 'در جعبه است؛ برای برداشتن بزنید' : 'به جعبه ببرید', size: 13.5, weight: 900, color: Colors.white, maxLines: 1),
                  ]),
                ),
                const Spacer(),
                round(Icons.chevron_right_rounded, _index < cards.length - 1 ? () => _go(1) : null, 'کارت بعدی'),
              ]),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 64,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                itemCount: cards.length,
                itemBuilder: (context, i) => GestureDetector(
                  onTap: () => _pages.jumpToPage(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Stack(clipBehavior: Clip.none, children: [
                      Container(
                        width: 42,
                        height: 54,
                        decoration: BoxDecoration(
                          color: AppColors.whiteSec,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: i == _index ? AppColors.primary : cards[i].fill, width: 3),
                        ),
                      ),
                      if (cards[i].card.inBox)
                        Positioned(
                          bottom: -4,
                          left: 14,
                          child: Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(color: kRightFill, shape: BoxShape.circle, border: Border.all(color: _dark, width: 2)),
                          ),
                        ),
                    ]),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ]),
        ),
      ),
    );
  }
}

/// A row on the package page or in the backpack: some of its cards aren't in
/// the box yet; it opens the pick.
class CardsLeftRow extends StatelessWidget {
  const CardsLeftRow({super.key, required this.left, required this.onTap, this.what = 'این بسته'});
  final int left;
  final String what;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => NCard(
        onTap: onTap,
        color: kAmberSoft,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          const Icon(Icons.style_rounded, size: 22, color: Kit.yellowInk),
          const SizedBox(width: 10),
          Expanded(child: NText('${faNum(left)} کارت $what هنوز در جعبه نیست', size: 13, weight: 800, maxLines: 1)),
          const NText('ببینید', size: 13, weight: 900, maxLines: 1),
          const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.gray),
        ]),
      );
}

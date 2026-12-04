import 'package:flutter/material.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/free_card_sheet.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/presentation/screens/notes/package_screens.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:solar_icons/solar_icons.dart';

// The backpack's three tabs: notes (the shelf, in notes_tab.dart), exams
// grouped by chapter, and flashcards (the Leitner box and its decks).

enum BackpackTab { notes, exams, cards }

/// The pill switch at the top of the backpack.
class BackpackTabBar extends StatelessWidget {
  const BackpackTabBar({super.key, required this.tab, required this.onChanged, this.due = 0});

  final BackpackTab tab;
  final ValueChanged<BackpackTab> onChanged;

  /// Cards due today, as a badge on «فلش‌کارت‌ها».
  final int due;

  @override
  Widget build(BuildContext context) {
    Widget item(BackpackTab t, String label, {int badge = 0}) {
      final on = tab == t;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          label: label,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(t),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 44,
              decoration: BoxDecoration(color: on ? AppColors.black1 : Colors.transparent, borderRadius: BorderRadius.circular(100)),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Flexible(child: NText(label, size: 13.5, weight: 900, color: on ? Colors.white : AppColors.gray, maxLines: 1)),
                if (badge > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    constraints: const BoxConstraints(minWidth: 20),
                    height: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(100)),
                    child: Center(widthFactor: 1, child: NText(faNum(badge > 99 ? 99 : badge), size: 10.5, weight: 900, color: Colors.white, maxLines: 1)),
                  ),
                ],
              ]),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(100), boxShadow: notesSoftShadow),
      child: Row(children: [
        item(BackpackTab.notes, 'جزوه‌ها'),
        item(BackpackTab.exams, 'آزمون‌ها'),
        item(BackpackTab.cards, 'فلش‌کارت‌ها', badge: due),
      ]),
    );
  }
}

Widget _icon(Color fill, Color ink, IconData icon, {double size = 40}) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(size * 0.3)),
      child: Icon(icon, size: size * 0.5, color: ink),
    );

Widget _chip(String t, {Color fill = Colors.white, Color ink = AppColors.black1}) => Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(100)),
      child: Center(widthFactor: 1, child: NText(t, size: 11.5, weight: 900, color: ink, maxLines: 1)),
    );

// ------------------------------------------------------------ exams

/// One chapter's exam sets.
class ExamGroup {
  ExamGroup(this.title, this.place, this.exams);
  final String title;

  /// Where the chapter sits, e.g. «فیزیک ۱۲»; empty when unknown.
  final String place;
  final List<StoreNote> exams;
}

/// Groups exam sets by their tree node (a chapter), in the order of the
/// tree; exam sets without one go together by subject, last.
List<ExamGroup> groupExams(List<StoreNote> exams, List<CurriculumNode> tree) {
  final byId = {for (final n in tree) n.id: n};
  final order = {for (var i = 0; i < tree.length; i++) tree[i].id: i};
  final groups = <String, ExamGroup>{};
  for (final e in exams) {
    final node = e.nodeId == null ? null : byId[e.nodeId];
    if (node != null) {
      final path = <String>[];
      var parent = node.parentId == null ? null : byId[node.parentId];
      while (parent != null && path.length < 2) {
        path.insert(0, parent.title);
        parent = parent.parentId == null ? null : byId[parent.parentId];
      }
      groups.putIfAbsent(node.id, () => ExamGroup(node.title, path.join('، '), [])).exams.add(e);
    } else {
      final key = 'subject:${e.subject}';
      groups.putIfAbsent(key, () => ExamGroup(e.subject.isEmpty ? 'آزمون‌های دیگه' : e.subject, e.grade > 0 ? gradeLabel(e.grade) : '', [])).exams.add(e);
    }
  }
  final keys = groups.keys.toList()
    ..sort((a, b) {
      final ia = order[a] ?? 1 << 20, ib = order[b] ?? 1 << 20;
      return ia != ib ? ia.compareTo(ib) : a.compareTo(b);
    });
  return [for (final k in keys) groups[k]!];
}

/// «آزمون‌ها»: the student's exam sets, one card per chapter.
class ExamsTab extends StatelessWidget {
  const ExamsTab({super.key, required this.exams, required this.tree, required this.onOpen, required this.onStore, this.help});

  /// The «؟» beside the heading.
  final Widget? help;

  final List<StoreNote> exams;
  final List<CurriculumNode> tree;
  final ValueChanged<StoreNote> onOpen;
  final VoidCallback onStore;

  @override
  Widget build(BuildContext context) {
    final groups = groupExams(exams, tree);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
        child: Row(children: [
          const NText('آزمون‌های من', size: 18, weight: 1000, maxLines: 1),
          if (help != null) ...[const SizedBox(width: 4), help!],
          const Spacer(),
          GestureDetector(
            onTap: onStore,
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(100), boxShadow: notesSoftShadow),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(SolarIconsBold.bag3, size: 17, color: AppColors.black1),
                SizedBox(width: 6),
                NText('آزمون‌های آماده', size: 13, weight: 900, maxLines: 1),
              ]),
            ),
          ),
        ]),
      ),
      if (exams.isEmpty)
        const NMessage(
          title: 'هنوز آزمونی نداری',
          body: 'آزمون‌ها رو از «آزمون‌های آماده» بردار، یا با یه بسته بگیر.',
          icon: SolarIconsOutline.clipboardCheck,
        )
      else
        for (var i = 0; i < groups.length; i++) _ExamGroupCard(group: groups[i], colour: packagePalette[i % packagePalette.length], onOpen: onOpen),
    ]);
  }
}

class _ExamGroupCard extends StatefulWidget {
  const _ExamGroupCard({required this.group, required this.colour, required this.onOpen});
  final ExamGroup group;
  final (Color, Color) colour;
  final ValueChanged<StoreNote> onOpen;

  @override
  State<_ExamGroupCard> createState() => _ExamGroupCardState();
}

class _ExamGroupCardState extends State<_ExamGroupCard> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final g = widget.group;
    final (fill, ink) = widget.colour;
    final done = g.exams.where((e) => e.progress?.bestExamPercent != null).length;
    // Not taken yet first is less useful than the tree's order; keep it.
    final shown = _all ? g.exams : g.exams.take(3).toList();
    final rest = g.exams.length - shown.length;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), boxShadow: notesSoftShadow),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          if (g.place.isNotEmpty) ...[_chip(g.place, fill: fill, ink: ink), const SizedBox(width: 8)],
          Expanded(child: NText(g.title, size: 15.5, weight: 1000, maxLines: 1)),
          NText('${faNum(done)} از ${faNum(g.exams.length)}', size: 12, weight: 700, color: AppColors.gray, maxLines: 1),
        ]),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(100),
          child: LinearProgressIndicator(value: g.exams.isEmpty ? 0 : done / g.exams.length, minHeight: 5, backgroundColor: AppColors.gray1, color: kRightInk),
        ),
        const SizedBox(height: 6),
        for (final e in shown)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => widget.onOpen(e),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(children: [
                _icon(Kit.mint, Kit.mintInk, SolarIconsBold.clipboardCheck),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    NText(e.title, size: 14, weight: 900, maxLines: 1),
                    NText('${faNum(e.questionCount)} سوال', size: 11.5, weight: 600, color: AppColors.gray, maxLines: 1),
                  ]),
                ),
                if (e.progress?.bestExamPercent != null)
                  NText('${faNum(e.progress!.bestExamPercent!)}٪', size: 16, weight: 1000, maxLines: 1)
                else
                  _chip('تازه', fill: const Color(0xFFFFE6DE), ink: AppColors.primary),
              ]),
            ),
          ),
        if (rest > 0)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _all = true),
            child: Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 6),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                NText('${faNum(rest)} آزمون دیگه', size: 12.5, weight: 900, maxLines: 1),
                const Icon(Icons.expand_more_rounded, size: 20, color: AppColors.gray),
              ]),
            ),
          ),
      ]),
    );
  }
}

// ------------------------------------------------------------ flashcards

/// «فلش‌کارت‌ها»: today's review on top (the box card), then every deck with
/// its cards, today's count and, for a bought note, the cards not yet picked.
class CardsTab extends StatelessWidget {
  const CardsTab(
      {super.key, required this.boxCard, required this.notes, required this.onReview, required this.onPick, required this.onBox, this.help, this.onStore, this.onNewCard});

  /// «+ کارت»: a card of the student's own, without a note.
  final VoidCallback? onNewCard;

  /// Opens the store's card decks.
  final VoidCallback? onStore;

  /// The «؟» beside the heading.
  final Widget? help;

  /// The Leitner box card (start today's review).
  final Widget boxCard;

  /// The student's bought notes and card decks, for cards still to pick.
  final List<StoreNote> notes;
  final void Function(ReviewBoxNote deck) onReview;
  final ValueChanged<StoreNote> onPick;
  final VoidCallback onBox;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NotesStore.instance,
      builder: (context, _) {
        final box = NotesStore.instance.box;
        final decks = [...box.notes]..sort((a, b) => (a.free ? 1 : 0).compareTo(b.free ? 1 : 0));
        final byId = {for (final n in notes) n.id: n};
        // Bought notes with cards not yet in the box and no deck yet.
        final waiting = notes.where((n) => n.cardsLeft > 0 && !decks.any((d) => d.noteId == n.id)).toList();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          boxCard,
          if (decks.isNotEmpty || waiting.isNotEmpty || onNewCard != null) ...[
            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Row(children: [
                const NText('دسته‌ها', size: 18, weight: 1000, maxLines: 1),
                if (help != null) ...[const SizedBox(width: 4), help!],
                const Spacer(),
                if (onNewCard != null) NewCardButton(onTap: onNewCard!),
                if (box.total > 0)
                  GestureDetector(
                    onTap: onBox,
                    child: const Padding(
                      padding: EdgeInsets.all(6),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        NText('همهٔ جعبه', size: 12.5, weight: 800, color: AppColors.gray, maxLines: 1),
                        Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.gray),
                      ]),
                    ),
                  ),
              ]),
            ),
          ],
          for (var i = 0; i < decks.length; i++)
            _Deck(
              title: decks[i].displayTitle,
              subject: decks[i].free ? (decks[i].subject.isEmpty ? 'آزاد' : decks[i].subject) : decks[i].subject,
              colour: decks[i].free ? (AppColors.gray1, Kit.ink) : packagePalette[i % packagePalette.length],
              total: decks[i].total,
              learned: decks[i].learnedShare,
              today: decks[i].due,
              left: byId[decks[i].noteId]?.cardsLeft ?? 0,
              deck: byId[decks[i].noteId]?.isDeck ?? false,
              onReview: () => onReview(decks[i]),
              onPick: byId[decks[i].noteId] == null ? null : () => onPick(byId[decks[i].noteId]!),
            ),
          for (var i = 0; i < waiting.length; i++)
            _Deck(
              title: waiting[i].title,
              subject: waiting[i].subject,
              colour: packagePalette[(decks.length + i) % packagePalette.length],
              total: 0,
              learned: 0,
              today: 0,
              left: waiting[i].cardsLeft,
              deck: waiting[i].isDeck,
              onPick: () => onPick(waiting[i]),
            ),
          if (onStore != null) ...[
            const SizedBox(height: 6),
            NCard(
              onTap: onStore,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: const Row(children: [
                Icon(SolarIconsBold.bag3, size: 20, color: AppColors.black1),
                SizedBox(width: 10),
                Expanded(child: NText('فلش‌کارت‌های آماده', size: 13.5, weight: 900, maxLines: 1)),
                NText('فروشگاه', size: 12.5, weight: 700, color: AppColors.gray, maxLines: 1),
                Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.gray),
              ]),
            ),
          ],
        ]);
      },
    );
  }
}

class _Deck extends StatelessWidget {
  const _Deck({
    required this.title,
    required this.subject,
    required this.colour,
    required this.total,
    required this.learned,
    required this.today,
    required this.left,
    this.onReview,
    this.onPick,
    this.deck = false,
  });

  final String title;
  final String subject;
  final (Color, Color) colour;
  final int total;
  final double learned;
  final int today;
  final int left;

  /// A bought card deck, not a note.
  final bool deck;
  final VoidCallback? onReview;
  final VoidCallback? onPick;

  @override
  Widget build(BuildContext context) {
    final (fill, ink) = colour;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: notesSoftShadow),
      child: Column(children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: total > 0 ? onReview : onPick,
          child: Row(children: [
            MiniFan(fill: fill, ink: ink, label: subject),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                NText(title, size: 14.5, weight: 900, maxLines: 1),
                const SizedBox(height: 2),
                Row(children: [
                  NText(total > 0 ? '${faNum(total)} کارت' : 'هنوز تو جعبه نیست', size: 12, weight: 600, color: AppColors.gray, maxLines: 1),
                  if (total > 0) ...[
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 54,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(100),
                        child: LinearProgressIndicator(value: learned, minHeight: 5, backgroundColor: AppColors.gray1, color: kRightInk),
                      ),
                    ),
                  ],
                ]),
              ]),
            ),
            if (today > 0)
              Semantics(
                button: true,
                label: 'مرور ${faNum(today)} کارت',
                excludeSemantics: true,
                child: Container(
                  height: 40,
                  padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 8, 0),
                  decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(100)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    NText(faNum(today), size: 13, weight: 900, maxLines: 1),
                    const SizedBox(width: 4),
                    Container(
                      width: 26,
                      height: 26,
                      decoration: const BoxDecoration(color: AppColors.black1, shape: BoxShape.circle),
                      // RTL: the play triangle points left, the way reading goes.
                      child: Transform.flip(flipX: true, child: const Icon(Icons.play_arrow_rounded, size: 17, color: Colors.white)),
                    ),
                  ]),
                ),
              )
            else
              const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.gray),
          ]),
        ),
        if (left > 0 && onPick != null) ...[
          const SizedBox(height: 10),
          GestureDetector(
            onTap: onPick,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
              decoration: BoxDecoration(color: Kit.yellow.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                SizedBox(
                  width: 58,
                  height: 34,
                  child: Stack(children: [
                    for (var i = 0; i < 3; i++)
                      PositionedDirectional(
                        start: i * 12.0,
                        child: Container(
                          width: 26,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: packagePalette[i].$2, width: 2.5),
                          ),
                        ),
                      ),
                  ]),
                ),
                const SizedBox(width: 8),
                Expanded(child: NText('${faNum(left)} کارت این ${deck ? 'دسته' : 'جزوه'} هنوز تو جعبه نیست', size: 12.5, weight: 800, maxLines: 1)),
                const NText('ببین', size: 12.5, weight: 900, maxLines: 1),
                const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.gray),
              ]),
            ),
          ),
        ],
      ]),
    );
  }
}

/// A tiny pile of cards in a deck's colour, its subject on top.
class MiniFan extends StatelessWidget {
  const MiniFan({super.key, required this.fill, required this.ink, required this.label});
  final Color fill;
  final Color ink;
  final String label;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 50,
        height: 48,
        child: Stack(alignment: Alignment.center, children: [
          for (final (a, dx, c) in [(-0.22, -4.0, fill), (0.14, 4.0, fill), (0.0, 0.0, Colors.white)])
            Transform.translate(
              offset: Offset(dx, 0),
              child: Transform.rotate(
                angle: a,
                child: Container(
                  width: 34,
                  height: 42,
                  decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(7), border: Border.all(color: Kit.ink, width: 1.3)),
                  child: c != Colors.white
                      ? null
                      : Center(
                          child: Text(label, style: Kit.style(size: 9.5, weight: 1000, color: ink, height: 1.2), maxLines: 2, textAlign: TextAlign.center),
                        ),
                ),
              ),
            ),
        ]),
      );
}

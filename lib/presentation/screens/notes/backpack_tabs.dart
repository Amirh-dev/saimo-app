import 'package:flutter/material.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/free_card_sheet.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/presentation/screens/notes/package_screens.dart';
import 'package:simo_learn/presentation/screens/notes/pastel_cover.dart';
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

/// The store, once for the whole backpack: a dark banner above the tabs with
/// an orange glow, ready books that bounce up from its edge, a sweep of light
/// and a few sparkles. The entrance plays once, then it rests.
class StoreBanner extends StatefulWidget {
  const StoreBanner({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  State<StoreBanner> createState() => _StoreBannerState();
}

class _StoreBannerState extends State<StoreBanner> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900));
  bool _down = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.status == AnimationStatus.dismissed) {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        _c.value = 1;
      } else {
        _c.forward();
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _at(double from, double to, [Curve curve = Curves.linear]) => curve.transform(((_c.value - from) / (to - from)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'فروشگاه سایمو',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: const Duration(milliseconds: 120),
          child: Container(
            height: 144,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: const LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: [Color(0xFF1E1E2A), Color(0xFF2E2433), Color(0xFF3A2228)],
              ),
              boxShadow: const [BoxShadow(color: Color(0x40F14922), blurRadius: 24, offset: Offset(0, 10))],
            ),
            child: AnimatedBuilder(animation: _c, builder: (context, _) => _art(context)),
          ),
        ),
      ),
    );
  }

  Widget _art(BuildContext context) {
    Widget book(int i, PastelDesign d, double angle, double end, double bottom, double w) {
      final v = _at(0.08 + i * 0.12, 0.58 + i * 0.12, Curves.easeOutBack);
      return PositionedDirectional(
        end: end,
        bottom: bottom - (1 - v) * 110,
        child: Transform.rotate(
          angle: angle * v,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 14, offset: Offset(0, 6))],
            ),
            child: BookCover(cover: d.preset, title: '', width: w, showLabel: false),
          ),
        ),
      );
    }

    Widget spark(double end, double top, double size, Color color, double from) => PositionedDirectional(
          end: end,
          top: top,
          child: Opacity(
            opacity: _at(from, from + 0.2),
            child: Transform.scale(scale: _at(from, from + 0.25, Curves.easeOutBack), child: Icon(Icons.auto_awesome, size: size, color: color)),
          ),
        );

    final rtl = Directionality.of(context) == TextDirection.rtl;
    final shine = _at(0.55, 1.0, Curves.easeInOut);
    return Stack(children: [
      // The glow behind the books.
      PositionedDirectional(
        end: -40,
        top: -50,
        child: Container(
          width: 230,
          height: 230,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [Color(0x99F14922), Color(0x00F14922)]),
          ),
        ),
      ),
      // Faint rings, like a stage.
      PositionedDirectional(
        end: 30,
        top: 14,
        child: Container(
          width: 110,
          height: 110,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0x1FFFFFFF), width: 1.5)),
        ),
      ),
      book(0, PastelDesign.sun, 0.30, 4, -30, 58),
      book(1, PastelDesign.dots, -0.24, 96, -26, 58),
      book(2, PastelDesign.grid, 0.04, 44, -8, 68),
      spark(134, 18, 14, const Color(0xFFFFC9A8), 0.62),
      spark(24, 12, 18, Colors.white, 0.70),
      spark(156, 70, 10, Colors.white70, 0.78),
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(22, 0, 156, 0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 24,
              padding: const EdgeInsetsDirectional.fromSTEB(9, 0, 10, 0),
              decoration: BoxDecoration(color: const Color(0x2EF14922), borderRadius: BorderRadius.circular(100)),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(SolarIconsBold.bag3, size: 13, color: Color(0xFFFFB48F)),
                SizedBox(width: 5),
                NText('فروشگاه سایمو', size: 11, weight: 800, color: Color(0xFFFFB48F), maxLines: 1),
              ]),
            ),
            const SizedBox(height: 8),
            const NText('همه‌چی آماده‌ست', size: 21, weight: 1000, color: Colors.white, maxLines: 1, height: 1.35),
            const NText('جزوه، آزمون و فلش‌کارت', size: 12.5, weight: 500, color: Color(0x99FFFFFF), maxLines: 1),
            const SizedBox(height: 12),
            Container(
              height: 34,
              padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 10, 0),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(100),
                boxShadow: const [BoxShadow(color: Color(0x80F14922), blurRadius: 12, offset: Offset(0, 4))],
              ),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                NText('بریم ببینیم', size: 13.5, weight: 900, color: Colors.white, maxLines: 1),
                SizedBox(width: 2),
                Icon(Icons.chevron_right_rounded, size: 20, color: Colors.white),
              ]),
            ),
          ],
        ),
      ),
      // One sweep of light across the banner.
      if (shine > 0 && shine < 1)
        Positioned.fill(
          child: IgnorePointer(
            child: FractionalTranslation(
              translation: Offset((rtl ? 1 - 2.2 * shine : -1 + 2.2 * shine) * 1.0, 0),
              child: Transform(
                transform: Matrix4.skewX(-0.4),
                child: Align(
                  child: Container(
                    width: 70,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(colors: [Color(0x00FFFFFF), Color(0x2EFFFFFF), Color(0x00FFFFFF)]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ]);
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
  const ExamsTab({super.key, required this.exams, required this.tree, required this.onOpen, this.help});

  /// The «؟» beside the heading.
  final Widget? help;

  final List<StoreNote> exams;
  final List<CurriculumNode> tree;
  final ValueChanged<StoreNote> onOpen;

  @override
  Widget build(BuildContext context) {
    final groups = groupExams(exams, tree);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
        child: Row(children: [
          const NText('آزمون‌های من', size: 18, weight: 1000, maxLines: 1),
          if (help != null) ...[const SizedBox(width: 4), help!],
        ]),
      ),
      if (exams.isEmpty)
        const NMessage(
          title: 'هنوز آزمونی نداری',
          body: 'آزمون‌ها رو از «فروشگاه سایمو» بردار، یا با یه بسته بگیر.',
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

/// «فلش‌کارت‌ها»: today's review on top (the box card), then the decks: the
/// ones with cards due today first, then bought notes with cards still to
/// pick, then, under «برای امروز تموم شده», the rest. The store is one row at
/// the foot (the banner stays on the other tabs).
class CardsTab extends StatelessWidget {
  const CardsTab(
      {super.key, required this.boxCard, required this.notes, required this.onReview, required this.onPick, this.onStore, this.help, this.onNewCard});

  /// «کارت تازه»: a card of the student's own, without a note.
  final VoidCallback? onNewCard;

  /// The «؟» beside the heading.
  final Widget? help;

  /// The Leitner box card (start today's review; its icon opens the box).
  final Widget boxCard;

  /// The student's bought notes and card decks, for cards still to pick.
  final List<StoreNote> notes;
  final void Function(ReviewBoxNote deck) onReview;
  final ValueChanged<StoreNote> onPick;

  /// «فلش‌کارت‌های آماده»: the store on its card decks.
  final VoidCallback? onStore;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NotesStore.instance,
      builder: (context, _) {
        final box = NotesStore.instance.box;
        // Note decks before free ones; the order never depends on the counts,
        // so each deck keeps its colour.
        final decks = [...box.notes]..sort((a, b) => (a.free ? 1 : 0).compareTo(b.free ? 1 : 0));
        final byId = {for (final n in notes) n.id: n};
        // Bought notes with cards not yet in the box and no deck yet.
        final waiting = notes.where((n) => n.cardsLeft > 0 && !decks.any((d) => d.noteId == n.id)).toList();

        Widget deck(int i) {
          final d = decks[i], note = byId[d.noteId];
          return _Deck(
            key: ValueKey('deck-${d.noteId}-${d.subject}'),
            title: d.displayTitle,
            subject: d.free ? (d.subject.isEmpty ? 'آزاد' : d.subject) : d.subject,
            colour: d.free ? (AppColors.gray1, Kit.ink) : packagePalette[i % packagePalette.length],
            total: d.total,
            levels: d.levels,
            today: d.due,
            left: note?.cardsLeft ?? 0,
            deck: note?.isDeck ?? false,
            onReview: () => onReview(d),
            onPick: note == null ? null : () => onPick(note),
          );
        }

        final due = [for (var i = 0; i < decks.length; i++) if (decks[i].due > 0) i];
        final done = [for (var i = 0; i < decks.length; i++) if (decks[i].due == 0) i];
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
                if (onNewCard != null) NewCardButton(onTap: onNewCard!, light: true),
              ]),
            ),
          ],
          for (final i in due) deck(i),
          for (var i = 0; i < waiting.length; i++)
            _Deck(
              key: ValueKey('deck-${waiting[i].id}'),
              title: waiting[i].title,
              subject: waiting[i].subject,
              colour: packagePalette[(decks.length + i) % packagePalette.length],
              total: 0,
              levels: const [],
              today: 0,
              left: waiting[i].cardsLeft,
              deck: waiting[i].isDeck,
              onPick: () => onPick(waiting[i]),
            ),
          if (done.isNotEmpty) ...[
            if (due.isNotEmpty || waiting.isNotEmpty)
              const Padding(
                padding: EdgeInsets.fromLTRB(4, 14, 4, 4),
                child: NText('برای امروز تموم شده', size: 12.5, weight: 900, color: AppColors.gray, maxLines: 1),
              ),
            for (final i in done) deck(i),
          ],
          if (onStore != null) ...[
            const SizedBox(height: 14),
            _StoreRow(onTap: onStore!),
          ],
        ]);
      },
    );
  }
}

/// «فلش‌کارت‌های آماده»: one quiet row to the store.
class _StoreRow extends StatelessWidget {
  const _StoreRow({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        key: const ValueKey('cards-store'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: notesSoftShadow),
          child: const Row(children: [
            Icon(SolarIconsOutline.bag3, size: 20, color: AppColors.black1),
            SizedBox(width: 10),
            Expanded(child: NText('فلش‌کارت‌های آماده', size: 14, weight: 900, maxLines: 1)),
            NText('فروشگاه', size: 12.5, weight: 800, color: AppColors.gray, maxLines: 1),
            Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.gray),
          ]),
        ),
      );
}

class _Deck extends StatelessWidget {
  const _Deck({
    super.key,
    required this.title,
    required this.subject,
    required this.colour,
    required this.total,
    required this.levels,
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

  /// Cards in each of the box's five compartments.
  final List<int> levels;
  final int today;
  final int left;

  /// A bought card deck, not a note.
  final bool deck;
  final VoidCallback? onReview;
  final VoidCallback? onPick;

  @override
  Widget build(BuildContext context) {
    final (fill, ink) = colour;
    final Widget end;
    if (today > 0) {
      end = Semantics(
        button: true,
        label: 'مرور ${faNum(today)} کارت امروز',
        excludeSemantics: true,
        child: Container(
          height: 40,
          padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 6, 0),
          decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(100)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            NText('${faNum(today)} تا امروز', size: 12.5, weight: 900, maxLines: 1),
            const SizedBox(width: 6),
            Container(
              width: 28,
              height: 28,
              decoration: const BoxDecoration(color: AppColors.black1, shape: BoxShape.circle),
              // Play points right (▶), as on every player.
              child: const Directionality(textDirection: TextDirection.ltr, child: Icon(Icons.play_arrow_rounded, size: 18, color: Colors.white)),
            ),
          ]),
        ),
      );
    } else if (total > 0) {
      end = const Padding(
        padding: EdgeInsetsDirectional.only(end: 6),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.check_rounded, size: 17, color: kRightInk),
          SizedBox(width: 3),
          NText('تموم', size: 12.5, weight: 900, color: kRightInk, maxLines: 1),
        ]),
      );
    } else {
      end = const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.gray);
    }
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: notesSoftShadow),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: total > 0 ? onReview : onPick,
          child: Row(children: [
            MiniFan(fill: fill, ink: ink, label: subject),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                NText(title, size: 14.5, weight: 900, maxLines: 1),
                const SizedBox(height: 3),
                Row(children: [
                  NText(total > 0 ? '${faNum(total)} کارت' : '${faNum(left)} کارت، هنوز تو جعبه نیست', size: 12, weight: 600, color: AppColors.gray, maxLines: 1),
                  if (total > 0 && levels.length == 5) ...[
                    const SizedBox(width: 8),
                    LevelBars(levels: levels),
                  ],
                ]),
              ]),
            ),
            const SizedBox(width: 8),
            end,
          ]),
        ),
        if (left > 0 && onPick != null && total > 0)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 62, top: 8),
            child: GestureDetector(
              key: const ValueKey('deck-more'),
              onTap: onPick,
              child: Container(
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(100)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  NText('+ ${faNum(left)} کارت دیگه', size: 12, weight: 900, maxLines: 1),
                  const SizedBox(width: 6),
                  NText('تو جعبه نیست، ببین', size: 12, weight: 700, color: AppColors.gray, maxLines: 1),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

/// The deck's cards over the box's five compartments: a compartment is full
/// green when it holds its share of the deck, pale when it holds a little,
/// gray when empty. The first compartment comes first in reading order.
class LevelBars extends StatelessWidget {
  const LevelBars({super.key, required this.levels});
  final List<int> levels;

  @override
  Widget build(BuildContext context) {
    final total = levels.fold<int>(0, (a, b) => a + b);
    return Semantics(
      label: 'خانه‌های جعبه: ${[for (final n in levels) faNum(n)].join('، ')}',
      excludeSemantics: true,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < levels.length; i++) ...[
          if (i > 0) const SizedBox(width: 3),
          Container(
            width: 13,
            height: 6,
            decoration: BoxDecoration(
              color: levels[i] == 0
                  ? const Color(0xFFECECF1)
                  : levels[i] * 5 >= total
                      ? kRightInk
                      : const Color(0xFF9FD3B6),
              borderRadius: BorderRadius.circular(3),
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

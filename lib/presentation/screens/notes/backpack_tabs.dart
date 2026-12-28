import 'package:flutter/material.dart';
import 'package:simo_learn/features/notes/binders.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/box_art.dart';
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
              decoration: BoxDecoration(color: on ? AppColors.inverse : Colors.transparent, borderRadius: BorderRadius.circular(100)),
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
      decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(100), boxShadow: notesSoftShadow),
      child: Row(children: [
        item(BackpackTab.notes, 'جزوه‌ها'),
        item(BackpackTab.exams, 'آزمون‌ها'),
        item(BackpackTab.cards, 'فلش‌کارت‌ها', badge: due),
      ]),
    );
  }
}

/// What the store banner sells on each tab.
enum StoreBannerKind { notes, exams, cards }

/// The store, once for the whole backpack: a short dark banner under the
/// review strip, with three ready covers rising out of its edge. The whole
/// banner is the button. The covers come up once, then rest.
class StoreBanner extends StatefulWidget {
  const StoreBanner({super.key, required this.onTap, this.kind = StoreBannerKind.notes});

  final VoidCallback onTap;
  final StoreBannerKind kind;

  /// How far the front cover stands above the banner.
  static const double rise = 12;

  @override
  State<StoreBanner> createState() => _StoreBannerState();
}

class _StoreBannerState extends State<StoreBanner> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));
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
    final (title, sub) = switch (widget.kind) {
      StoreBannerKind.notes => ('جزوه‌های آماده', 'جزوه، آزمون و فلش‌کارت'),
      StoreBannerKind.exams => ('آزمون‌های آماده', 'زمان‌دار، با پاسخ تشریحی'),
      StoreBannerKind.cards => ('فلش‌کارت‌های آماده', 'دسته‌های کامل برای هر درس'),
    };
    return Semantics(
      button: true,
      label: 'فروشگاه سایمو، $title',
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('store-banner'),
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: const Duration(milliseconds: 120),
          child: Padding(
            padding: const EdgeInsets.only(top: StoreBanner.rise),
            child: Container(
              height: 80,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const RadialGradient(
                  center: AlignmentDirectional(0.95, 1.6),
                  radius: 2.6,
                  colors: [Color(0xFFE0532B), Color(0xFF8A2F1C), Color(0xFF25202A)],
                  stops: [0, 0.38, 0.8],
                ),
                boxShadow: const [BoxShadow(color: ThemeColor(0xFFF2C6B6, 0xFF0A0D1A), offset: Offset(0, 6))],
              ),
              child: Stack(clipBehavior: Clip.none, children: [
                PositionedDirectional(
                  start: 18,
                  top: 0,
                  bottom: 0,
                  end: 172,
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(SolarIconsOutline.bag3, size: 13, color: Color(0xFFFFB79E)),
                      SizedBox(width: 5),
                      NText('فروشگاه سایمو', size: 11, weight: 900, color: Color(0xFFFFB79E), maxLines: 1),
                    ]),
                    NText(title, size: 16, weight: 1000, color: Colors.white, maxLines: 1, height: 1.45),
                    NText(sub, size: 11, weight: 600, color: const Color(0xFFD9C8C2), maxLines: 1),
                  ]),
                ),
                AnimatedBuilder(animation: _c, builder: (context, _) => _fan(switch (widget.kind) {
                      StoreBannerKind.notes => 'جزوه',
                      StoreBannerKind.exams => 'آزمون',
                      StoreBannerKind.cards => 'کارت',
                    })),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  /// Three covers fanned from one point under the banner's edge: the front
  /// one upright and a little above the banner, the others leaning out.
  Widget _fan(String tag) {
    Widget cover(int i, PastelDesign d, double angle, double dx, double w, {bool front = false}) {
      final v = _at(0.06 + i * 0.14, 0.62 + i * 0.14, Curves.easeOutBack);
      return Positioned(
        bottom: -(1 - v) * 100,
        left: 75 - w / 2 + dx,
        child: Transform.rotate(
          angle: angle,
          alignment: Alignment.bottomCenter,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: AppColors.whiteSec, width: 2.5),
              boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 14, offset: Offset(0, 6))],
            ),
            child: Stack(alignment: Alignment.center, children: [
              BookCover(cover: d.preset, title: '', width: w, showLabel: false),
              if (front)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(8)),
                  child: NText(tag, size: 10.5, weight: 1000, maxLines: 1),
                ),
            ]),
          ),
        ),
      );
    }

    Widget sparkle(double opacity, double size, {double? left, double? right, required double top}) => Positioned(
          left: left,
          right: right,
          top: top,
          child: Opacity(opacity: opacity * _at(0.7, 0.9), child: Icon(Icons.auto_awesome, size: size, color: const Color(0xFFFFE6A6))),
        );

    return PositionedDirectional(
      end: 34,
      bottom: 0,
      width: 150,
      height: 80 + StoreBanner.rise + 40,
      child: ClipRect(
        clipper: const _OpenTop(),
        child: Stack(clipBehavior: Clip.none, children: [
          cover(0, PastelDesign.grid, -0.28, -30, 54),
          cover(1, PastelDesign.dots, 0.28, 30, 54),
          cover(2, PastelDesign.sun, 0, 0, 64, front: true),
          // Between the covers and the words, and low on the far side.
          sparkle(1, 13, right: -24, top: 40 + StoreBanner.rise + 18),
          sparkle(0.55, 10, left: -12, top: 40 + StoreBanner.rise + 56),
        ]),
      ),
    );
  }
}

/// Clips only the bottom: the covers stand above the banner but vanish
/// behind its lower edge.
class _OpenTop extends CustomClipper<Rect> {
  const _OpenTop();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-60, -200, size.width + 60, size.height);

  @override
  bool shouldReclip(covariant CustomClipper<Rect> oldClipper) => false;
}

/// «مرور امروز» on every tab: one row on grid paper. The count is the big
/// thing, the button is the one orange thing, and a thin line along the
/// bottom fills as today's review goes. Done, it turns green.
class TodayStrip extends StatelessWidget {
  const TodayStrip({super.key, required this.onReview, required this.onBox, this.onStart});

  /// With an empty box but bought cards waiting: starts with those.
  final VoidCallback? onStart;

  /// Starts (or goes on with) today's review.
  final VoidCallback onReview;

  /// Opens the Leitner box (when nothing is due).
  final VoidCallback onBox;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NotesStore.instance,
      builder: (context, _) {
        final box = NotesStore.instance.box;
        final due = box.dueToday, done = box.reviewedToday;
        final streak = box.streakDays > 1 ? box.streakDays : 0;
        final String title, sub, label;
        String? button;
        var green = false, empty = false;
        final start = box.total == 0 ? onStart : null;
        if (start != null) {
          title = 'کارت‌هایتان آماده است';
          sub = 'انتخاب کنید از کجا شروع شود';
          label = 'کارت‌هایتان آماده است، شروع';
          button = 'شروع';
        } else if (box.total == 0) {
          empty = true;
          title = 'کارت مرور بسازید';
          sub = 'از هر بخش جزوه یک کارت';
          label = 'جعبهٔ لایتنر شما خالی است';
          button = 'چطور؟';
        } else if (due > 0 && done > 0) {
          title = '${faNum(due)} کارت مانده';
          sub = 'از ${faNum(due + done)} کارت امروز';
          label = 'ادامه مرور، ${faNum(due)} کارت مانده';
          button = 'ادامه';
        } else if (due > 0) {
          title = '${faNum(due)} کارت برای مرور امروز';
          sub = 'حدود ${faNum(box.minutesToday)} دقیقه';
          label = 'شروع مرور، ${faNum(due)} کارت';
          button = 'مرور';
        } else if (done > 0) {
          green = true;
          title = 'مرور امروز تمام شد';
          sub = box.tomorrow > 0 ? 'فردا ${faNum(box.tomorrow)} کارت' : 'فردا کارتی ندارید';
          label = title;
        } else {
          title = 'امروز کارتی برای مرور نیست';
          sub = box.tomorrow > 0 ? 'فردا ${faNum(box.tomorrow)} کارت' : 'جعبهٔ لایتنر را ببینید';
          label = title;
        }
        final edge = green ? const ThemeColor(0xFFD9F0E3, 0xFF276452) : const ThemeColor(0xFFF3E2D6, 0xFF614239);
        return Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          child: GestureDetector(
            key: const ValueKey('today-strip'),
            behavior: HitTestBehavior.opaque,
            onTap: start ?? (due > 0 ? onReview : onBox),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: green ? const ThemeColor(0xFFF3FBF6, 0xFF141930) : const ThemeColor(0xFFFFFDF8, 0xFF1C2239),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: green ? const ThemeColor(0xFFCDEBD9, 0xFF276450) : const ThemeColor(0xFFF6E4D8, 0xFF614239), width: 1.5),
                boxShadow: [BoxShadow(color: edge, offset: const Offset(0, 5))],
              ),
              child: CustomPaint(
                painter: const NotebookPaper(),
                child: Stack(children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(10, 10, 10, 12),
                    child: Row(children: [
                      green ? const _DoneMark() : _CardFan(dashed: empty),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          NText(title, size: 15, weight: 1000, maxLines: 1, height: 1.4),
                          Row(children: [
                            Flexible(child: NText(sub, size: 11.5, weight: 700, color: AppColors.gray, maxLines: 1)),
                            if (streak > 0) ...[
                              const SizedBox(width: 8),
                              const Icon(SolarIconsBold.fire, size: 12, color: AppColors.primary),
                              const SizedBox(width: 2),
                              NText('${faNum(streak)} روز', size: 11.5, weight: 1000, color: AppColors.primary, maxLines: 1),
                            ],
                          ]),
                        ]),
                      ),
                      if (button != null) ...[const SizedBox(width: 8), _StripButton(text: button, quiet: empty)],
                    ]),
                  ),
                  // Today's review so far.
                  if (due > 0 && done > 0)
                    PositionedDirectional(
                      start: 0,
                      end: 0,
                      bottom: 0,
                      height: 4,
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: FractionallySizedBox(
                          widthFactor: done / (done + due),
                          child: Container(color: AppColors.primary),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StripButton extends StatelessWidget {
  const _StripButton({required this.text, this.quiet = false});

  final String text;

  /// White instead of orange (nothing to review yet).
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: EdgeInsetsDirectional.fromSTEB(quiet ? 16 : 12, 0, 16, 0),
      decoration: BoxDecoration(
        color: quiet ? AppColors.whiteSec : AppColors.primary,
        borderRadius: BorderRadius.circular(100),
        border: quiet ? Border.all(color: AppColors.gray2, width: 1.5) : null,
        boxShadow: [BoxShadow(color: quiet ? AppColors.gray2 : const Color(0xFFC93A17), offset: const Offset(0, 4))],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (!quiet) ...[
          // Play points right (▶), as on every player.
          const Directionality(textDirection: TextDirection.ltr, child: Icon(Icons.play_arrow_rounded, size: 18, color: Colors.white)),
          const SizedBox(width: 4),
        ],
        NText(text, size: 13, weight: 1000, color: quiet ? AppColors.black1 : Colors.white, maxLines: 1),
      ]),
    );
  }
}

/// Three cards fanned out, drawn in ink like the app's other card art.
class _CardFan extends StatelessWidget {
  const _CardFan({this.dashed = false});

  final bool dashed;

  @override
  Widget build(BuildContext context) {
    Widget card(Color fill, double angle, double dx, double dy) => Transform.translate(
          offset: Offset(dx, dy),
          child: Transform.rotate(
            angle: angle,
            child: Container(
              width: 24,
              height: 32,
              decoration: BoxDecoration(
                color: dashed ? Colors.white.withValues(alpha: 0.6) : fill,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: dashed ? AppColors.gray : AppColors.black1, width: dashed ? 1.2 : 1.8),
              ),
            ),
          ),
        );
    return SizedBox(
      width: 44,
      height: 44,
      child: Stack(alignment: Alignment.center, children: [
        card(const ThemeColor(0xFFCFE0FF, 0xFF223156), -0.22, -6, 2),
        card(const ThemeColor(0xFFFFD3E1, 0xFF3E2642), 0.22, 6, 2),
        card(AppColors.whiteSec, 0, 0, 0),
      ]),
    );
  }
}

class _DoneMark extends StatelessWidget {
  const _DoneMark();

  @override
  Widget build(BuildContext context) => Container(
        width: 42,
        height: 42,
        margin: const EdgeInsets.all(1),
        decoration: const BoxDecoration(color: kRightFill, shape: BoxShape.circle),
        child: const Icon(Icons.check_rounded, color: Colors.white, size: 24),
      );
}

Widget _icon(Color fill, Color ink, IconData icon, {double size = 40}) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(size * 0.3)),
      child: Icon(icon, size: size * 0.5, color: ink),
    );

Widget _chip(String t, {Color fill = AppColors.whiteSec, Color ink = AppColors.black1}) => Container(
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

/// Groups exam sets by their chapter tag, by grade, subject and chapter
/// number; exam sets without one go together by subject, last.
List<ExamGroup> groupExams(List<StoreNote> exams) {
  final groups = <String, ExamGroup>{};
  for (final e in exams) {
    final subject = [e.subject, gradeLabel(e.grade)].where((s) => s.isNotEmpty).join(' ');
    if (e.chapter.isNotEmpty) {
      groups.putIfAbsent('0|${e.grade}|${e.subject}|${e.chapter}', () => ExamGroup(e.chapter, subject, [])).exams.add(e);
    } else {
      groups.putIfAbsent('1|${e.subject}', () => ExamGroup(e.subject.isEmpty ? 'آزمون‌های دیگر' : e.subject, gradeLabel(e.grade), [])).exams.add(e);
    }
  }
  final keys = groups.keys.toList()..sort((a, b) => _numbered(a).compareTo(_numbered(b)));
  return [for (final k in keys) groups[k]!];
}

/// [s] with its numbers padded, so «فصل ۲» sorts before «فصل ۱۰».
String _numbered(String s) => s.replaceAllMapped(RegExp('[0-9۰-۹]+'), (m) {
      final digits = m[0]!.split('').map((c) => '۰۱۲۳۴۵۶۷۸۹'.contains(c) ? '${'۰۱۲۳۴۵۶۷۸۹'.indexOf(c)}' : c).join();
      return digits.padLeft(4, '0');
    });

/// «آزمون‌ها»: the student's exam sets, one card per chapter.
class ExamsTab extends StatelessWidget {
  const ExamsTab({super.key, required this.exams, required this.onOpen, this.help});

  /// The «؟» beside the heading.
  final Widget? help;

  final List<StoreNote> exams;
  final ValueChanged<StoreNote> onOpen;

  @override
  Widget build(BuildContext context) {
    final groups = groupExams(exams);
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
          title: 'هنوز آزمونی ندارید',
          body: 'آزمون‌ها را از «فروشگاه سایمو» بردارید یا همراه یک بسته بگیرید.',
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
    // Not taken yet first is less useful than the author's order; keep it.
    final shown = _all ? g.exams : g.exams.take(3).toList();
    final rest = g.exams.length - shown.length;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
      decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(24), boxShadow: notesSoftShadow),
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
                    NText('${faNum(e.questionCount)} سؤال', size: 11.5, weight: 600, color: AppColors.gray, maxLines: 1),
                  ]),
                ),
                if (e.progress?.bestExamPercent != null)
                  NText('${faNum(e.progress!.bestExamPercent!)}٪', size: 16, weight: 1000, maxLines: 1)
                else
                  _chip('تازه', fill: const ThemeColor(0xFFFFE6DE, 0xFF3C2C39), ink: AppColors.primary),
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
                NText('${faNum(rest)} آزمون دیگر', size: 12.5, weight: 900, maxLines: 1),
                const Icon(Icons.expand_more_rounded, size: 20, color: AppColors.gray),
              ]),
            ),
          ),
      ]),
    );
  }
}

// ------------------------------------------------------------ flashcards

/// A bought package's decks, shown together in the package's order.
class DeckGroup {
  const DeckGroup(this.package, this.decks);
  final StoreNote package;
  final List<StoreNote> decks;

  /// Two decks or more of one package make a group; a deck in two packages
  /// goes with the first.
  static List<DeckGroup> of(List<StoreNote> packages, List<StoreNote> notes) {
    final byId = {for (final n in notes) if (n.isDeck) n.id: n};
    final out = <DeckGroup>[];
    for (final p in packages) {
      final decks = [for (final id in p.itemIds) if (byId[id] case final n?) n];
      if (decks.length < 2) continue;
      out.add(DeckGroup(p, decks));
      for (final n in decks) {
        byId.remove(n.id);
      }
    }
    return out;
  }
}

/// «فلش‌کارت‌ها»: today's review on top (the box card), then the decks: the
/// ones with cards due today first, then bought notes with cards still to
/// pick, then, under «برای امروز تموم شده», the rest. The store is one row at
/// the foot (the banner stays on the other tabs).
class CardsTab extends StatelessWidget {
  const CardsTab(
      {super.key,
      this.onBox,
      required this.notes,
      this.packages = const [],
      required this.onReview,
      required this.onPick,
      this.help,
      this.onNewCard,
      this.onDeckActions,
      this.hidden = const {}});

  /// A long press on a deck in the box: rename or delete it.
  final ValueChanged<ReviewBoxNote>? onDeckActions;

  /// Decks just deleted, still undoable ([deckKey]); they don't show.
  final Set<String> hidden;

  /// «کارت تازه»: a card of the student's own, without a note.
  final VoidCallback? onNewCard;

  /// The «؟» beside the heading.
  final Widget? help;

  /// «جعبهٔ لایتنر»: the whole box, level by level.
  final VoidCallback? onBox;

  /// The student's bought notes and card decks, for cards still to pick.
  final List<StoreNote> notes;

  /// Bought packages: their decks show as one group (see [DeckGroup]).
  final List<StoreNote> packages;
  final void Function(ReviewBoxNote deck) onReview;
  final ValueChanged<StoreNote> onPick;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NotesStore.instance,
      builder: (context, _) {
        final box = NotesStore.instance.box;
        // Note decks before free ones; the order never depends on the counts,
        // so each deck keeps its colour.
        final decks = [
          for (final d in box.notes)
            if (!hidden.contains(deckKey(d))) d
        ]..sort((a, b) => (a.free ? 1 : 0).compareTo(b.free ? 1 : 0));
        final byId = {for (final n in notes) n.id: n};
        final groups = DeckGroup.of(packages, notes);
        final grouped = {for (final g in groups) for (final n in g.decks) n.id};
        // Bought notes with cards not yet in the box and no deck yet.
        final waiting = notes.where((n) => n.cardsLeft > 0 && !grouped.contains(n.id) && !decks.any((d) => d.noteId == n.id)).toList();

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
            onLongPress: onDeckActions == null ? null : () => onDeckActions!(d),
          );
        }

        final due = [for (var i = 0; i < decks.length; i++) if (decks[i].due > 0 && !grouped.contains(decks[i].noteId)) i];
        final done = [for (var i = 0; i < decks.length; i++) if (decks[i].due == 0 && !grouped.contains(decks[i].noteId)) i];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (decks.isNotEmpty || waiting.isNotEmpty || groups.isNotEmpty || onNewCard != null) ...[
            const SizedBox(height: 10),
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
          for (final g in groups)
            _PackageDecks(
              key: ValueKey('package-${g.package.id}'),
              group: g,
              inBox: {for (final d in decks) if (!d.free) d.noteId: d},
              hidden: hidden,
              startOpen: groups.length <= 2,
              onReview: onReview,
              onPick: onPick,
              onDeckActions: onDeckActions,
            ),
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
            if (due.isNotEmpty || waiting.isNotEmpty || groups.isNotEmpty)
              const Padding(
                padding: EdgeInsets.fromLTRB(4, 14, 4, 4),
                child: NText('برای امروز تمام شده', size: 12.5, weight: 900, color: AppColors.gray, maxLines: 1),
              ),
            for (final i in done) deck(i),
          ],
          if (onBox != null && box.total > 0) ...[
            const SizedBox(height: 14),
            _BoxRow(onTap: onBox!, total: box.total),
          ],
        ]);
      },
    );
  }
}

/// One bought package: its name on top, its chapters inside.
class _PackageDecks extends StatefulWidget {
  const _PackageDecks({
    super.key,
    required this.group,
    required this.inBox,
    required this.hidden,
    required this.startOpen,
    required this.onReview,
    required this.onPick,
    this.onDeckActions,
  });

  final DeckGroup group;

  /// The box's decks by note.
  final Map<String, ReviewBoxNote> inBox;
  final Set<String> hidden;
  final bool startOpen;
  final void Function(ReviewBoxNote deck) onReview;
  final ValueChanged<StoreNote> onPick;
  final ValueChanged<ReviewBoxNote>? onDeckActions;

  @override
  State<_PackageDecks> createState() => _PackageDecksState();
}

class _PackageDecksState extends State<_PackageDecks> {
  late bool _open = widget.startOpen;

  @override
  Widget build(BuildContext context) {
    final p = widget.group.package, decks = widget.group.decks;
    final names = DeckNames(decks);
    final started = [for (final n in decks) if (widget.inBox[n.id] case final d?) d];
    final due = started.fold(0, (a, d) => a + d.due);
    final unit = names.unit;
    final count = started.length == decks.length
        ? 'هر ${faNum(decks.length)} $unit در جعبه'
        : started.isEmpty
            ? '${faNum(decks.length)} $unit'
            : '${faNum(started.length)} $unit از ${faNum(decks.length)} $unit در جعبه';
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(26), boxShadow: notesSoftShadow),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          button: true,
          expanded: _open,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _open = !_open),
            child: Row(children: [
              BookCover(title: p.title, subject: p.subject, cover: p.coverUrl, width: 46, showLabel: false),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  NText(p.title, size: 15.5, weight: 1000, maxLines: 2, height: 1.5),
                  NText(!_open && due > 0 ? '$count، ${faNum(due)} کارت امروز' : count, size: 12, weight: 600, color: AppColors.gray, maxLines: 1),
                ]),
              ),
              Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: AppColors.gray),
            ]),
          ),
        ),
        if (_open) ...[
          const SizedBox(height: 12),
          Container(height: 1, color: AppColors.gray1),
          const SizedBox(height: 4),
          for (final (i, n) in decks.indexed) _row(i, n, names.parts[i]),
        ],
      ]),
    );
  }

  Widget _row(int i, StoreNote n, (String?, String) name) {
    final d = widget.inBox[n.id];
    // Just taken out of the box and still undoable: nothing to tap.
    final leaving = d == null && widget.hidden.contains(n.id);
    final left = n.cardsLeft;
    final Widget end;
    if (d != null && d.due > 0) {
      end = NPill('${faNum(d.due)} کارت امروز', background: const ThemeColor(0xFFFFE6DE, 0xFF3C2C39), color: AppColors.primary);
    } else if (d != null) {
      end = const Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.check_rounded, size: 17, color: kRightInk),
        SizedBox(width: 3),
        NText('تمام', size: 12.5, weight: 900, color: kRightInk, maxLines: 1),
      ]);
    } else if (leaving || left == 0) {
      end = const SizedBox.shrink();
    } else {
      end = Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(100)),
        child: const Center(widthFactor: 1, child: NText('افزودن', size: 12.5, weight: 900, maxLines: 1)),
      );
    }
    final onTap = d != null
        ? () => widget.onReview(d)
        : leaving || left == 0
            ? null
            : () => widget.onPick(n);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Semantics(
        button: onTap != null,
        child: GestureDetector(
          key: ValueKey('deck-${n.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          onLongPress: d == null || widget.onDeckActions == null ? null : () => widget.onDeckActions!(d),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              ChapterBadge(index: i, number: name.$1, size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  NText(name.$2, size: 13.5, weight: 900, maxLines: 2, height: 1.5),
                  Row(children: [
                    Flexible(
                      child: NText(d == null ? '${faNum(n.cardCount)} کارت' : '${faNum(d.total)} کارت در جعبه',
                          size: 11.5, weight: 600, color: AppColors.gray, maxLines: 1),
                    ),
                    if (d != null && d.levels.length == 5) ...[const SizedBox(width: 8), LevelBars(levels: d.levels)],
                  ]),
                ]),
              ),
              const SizedBox(width: 8),
              end,
            ]),
          ),
        ),
      ),
      if (d != null && left > 0)
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 46, bottom: 8),
          child: Align(alignment: AlignmentDirectional.centerStart, child: _MoreCards(left: left, onTap: () => widget.onPick(n))),
        ),
    ]);
  }
}

/// «+ ۱۱۶ کارت دیگر»: the cards of a started deck that aren't in the box.
class _MoreCards extends StatelessWidget {
  const _MoreCards({required this.left, required this.onTap});
  final int left;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        key: const ValueKey('deck-more'),
        onTap: onTap,
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(100)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            NText('+ ${faNum(left)} کارت دیگر', size: 12, weight: 900, maxLines: 1),
            const SizedBox(width: 6),
            const NText('در جعبه نیست، ببینید', size: 12, weight: 700, color: AppColors.gray, maxLines: 1),
          ]),
        ),
      );
}

/// «جعبهٔ لایتنر»: one quiet row to the whole box.
class _BoxRow extends StatelessWidget {
  const _BoxRow({required this.onTap, required this.total});
  final VoidCallback onTap;
  final int total;

  @override
  Widget build(BuildContext context) => GestureDetector(
        key: const ValueKey('cards-box'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(20), boxShadow: notesSoftShadow),
          child: Row(children: [
            const Icon(SolarIconsOutline.box, size: 20, color: AppColors.black1),
            const SizedBox(width: 10),
            const Expanded(child: NText('جعبهٔ لایتنر', size: 14, weight: 900, maxLines: 1)),
            NText('${faNum(total)} کارت', size: 12.5, weight: 800, color: AppColors.gray, maxLines: 1),
            const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.gray),
          ]),
        ),
      );
}

/// Names one deck of the box: a note's, or one subject's free cards.
String deckKey(ReviewBoxNote d) => d.free ? 'free:${d.subject.trim()}' : d.noteId;

class _Deck extends StatelessWidget {
  const _Deck({
    this.onLongPress,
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
  final VoidCallback? onLongPress;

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
              decoration: const BoxDecoration(color: AppColors.inverse, shape: BoxShape.circle),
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
          NText('تمام', size: 12.5, weight: 900, color: kRightInk, maxLines: 1),
        ]),
      );
    } else {
      end = const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.gray);
    }
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
      decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(22), boxShadow: notesSoftShadow),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: total > 0 ? onReview : onPick,
          onLongPress: onLongPress,
          child: Row(children: [
            MiniFan(fill: fill, ink: ink, label: subject),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                NText(title, size: 14.5, weight: 900, maxLines: 1),
                const SizedBox(height: 3),
                Row(children: [
                  NText(total > 0 ? '${faNum(total)} کارت' : '${faNum(left)} کارت، هنوز در جعبه نیست', size: 12, weight: 600, color: AppColors.gray, maxLines: 1),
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
            child: _MoreCards(left: left, onTap: onPick!),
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
                  ? const ThemeColor(0xFFECECF1, 0xFF2A3152)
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

/// A tiny pile of cards: the back two wear the subject's binder cover, the
/// front one names the subject.
class MiniFan extends StatelessWidget {
  const MiniFan({super.key, required this.fill, required this.ink, required this.label});
  final Color fill;
  final Color ink;
  final String label;

  @override
  Widget build(BuildContext context) {
    final d = PastelDesign.of(null, seed: placeKey(label));
    Widget card(double angle, double dx, {bool front = false}) => Transform.translate(
          offset: Offset(dx, 0),
          child: Transform.rotate(
            angle: angle,
            child: Container(
              width: 34,
              height: 42,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: front ? AppColors.whiteSec : nightScene(d, placeKey(label)).sky[1],
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: Kit.ink, width: 1.3),
              ),
              child: front
                  ? Center(child: Text(label, style: Kit.style(size: 9.5, weight: 1000, color: ink, height: 1.2), maxLines: 2, textAlign: TextAlign.center))
                  : OverflowBox(
                      maxHeight: 60,
                      alignment: Alignment.topCenter,
                      child: BookCover(cover: d.preset, title: '', width: 34, showLabel: false, seed: placeKey(label)),
                    ),
            ),
          ),
        );
    return SizedBox(
      width: 50,
      height: 48,
      child: Stack(alignment: Alignment.center, children: [card(-0.22, -4), card(0.14, 4), card(0, 0, front: true)]),
    );
  }
}

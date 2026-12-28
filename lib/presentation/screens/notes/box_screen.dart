import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/backpack_tabs.dart';
import 'package:simo_learn/presentation/screens/notes/box_art.dart';
import 'package:simo_learn/presentation/screens/notes/notes_tab.dart';
import 'package:simo_learn/presentation/screens/notes/free_card_sheet.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/pastel_cover.dart';
import 'package:simo_learn/presentation/widgets/re_button.dart';
import 'package:simo_learn/utils/_utils.dart';

/// The Leitner box: today's cards by note, the box with what's learned, and
/// the week ahead. There is no list of cards: tapping goes to review.
class BoxScreen extends StatefulWidget {
  const BoxScreen({super.key});

  @override
  State<BoxScreen> createState() => _BoxScreenState();
}

class _BoxScreenState extends State<BoxScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(NotesStore.instance.refresh(force: true));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NotesStore.instance,
      builder: (context, _) {
        final box = NotesStore.instance.box;
        final due = box.dueToday;
        final start = due > 0 && box.total > 0;
        return NotesPage(
          child: Stack(children: [
            RefreshIndicator(
              color: AppColors.black1,
              onRefresh: () => NotesStore.instance.refresh(force: true),
              child: ListView(
                // Room for the start button floating over the foot.
                padding: EdgeInsets.only(bottom: start ? 110 : 32),
                children: [
                  NotesTopBar(
                    title: 'جعبهٔ لایتنر',
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (box.total > 0 && box.streakDays > 1) ...[_Streak(days: box.streakDays), const SizedBox(width: 8)],
                      NewCardButton(light: true, onTap: () => NotesStore.instance.offline ? null : showFreeCardSheet(context)),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                    child: box.total == 0
                        ? const _EmptyBox()
                        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            if (due > 0) _Today(box: box) else _DayOver(box: box),
                            const SizedBox(height: 26),
                            _Box(box: box),
                            const SizedBox(height: 26),
                            _Week(forecast: box.forecast),
                          ]),
                  ),
                ],
              ),
            ),
            if (start)
              PositionedDirectional(
                start: 0,
                end: 0,
                bottom: 0,
                child: _StartBar(
                  text: '${box.reviewedToday > 0 ? 'ادامه مرور' : 'شروع مرور'}، ${faNum(due)} کارت',
                  onTap: () => openReview(context),
                ),
              ),
          ]),
        );
      },
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, {this.help});

  final String title;
  final VoidCallback? help;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      NText(title, size: 18, weight: 900, maxLines: 1),
      if (help != null) ...[
        const SizedBox(width: 8),
        Semantics(
          container: true,
          button: true,
          label: 'جعبه چطور کار می‌کند؟',
          excludeSemantics: true,
          child: GestureDetector(
            onTap: help,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.all(9),
              child: Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.white, shape: BoxShape.circle, border: Border.all(color: AppColors.gray2, width: 1.5)),
                child: const NText('؟', size: 13.5, weight: 1000, color: AppColors.gray, align: TextAlign.center, maxLines: 1),
              ),
            ),
          ),
        ),
      ],
    ]);
  }
}

class _Streak extends StatelessWidget {
  const _Streak({required this.days});

  final int days;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '${faNum(days)} روز پشت سر هم مرور کرده‌اید',
      excludeSemantics: true,
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(100)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.local_fire_department_rounded, size: 18, color: AppColors.primary),
          const SizedBox(width: 4),
          NText('${faNum(days)} روز', size: 13, weight: 900, color: AppColors.primary, maxLines: 1),
        ]),
      ),
    );
  }
}

/// Today's cards, note by note, with how far the student got.
class _Today extends StatelessWidget {
  const _Today({required this.box});

  final ReviewBox box;

  @override
  Widget build(BuildContext context) {
    final due = box.dueToday;
    final reviewed = box.reviewedToday;
    final all = due + reviewed;
    final waiting = box.notes.where((n) => n.due > 0).toList();
    final done = box.notes.where((n) => n.doneToday).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const _Heading('امروز'),
      const SizedBox(height: 12),
      NCard(
        radius: 28,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (reviewed > 0) ...[
            Row(children: [
              Expanded(child: NText('${faNum(reviewed)} از ${faNum(all)} کارت را مرور کردید', size: 14.5, weight: 900, maxLines: 1)),
              NText('${faNum((reviewed * 100 / all).round())}٪', size: 13, weight: 900, color: AppColors.gray, maxLines: 1),
            ]),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(100),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: reviewed / all),
                duration: const Duration(milliseconds: 400),
                builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 8, backgroundColor: AppColors.gray1, color: AppColors.black1),
              ),
            ),
          ] else
            Row(children: [
              Expanded(
                child: NText(
                  waiting.length > 1 ? '${faNum(due)} کارت از ${faNum(waiting.length)} جزوه' : '${faNum(due)} کارت',
                  size: 14.5,
                  weight: 900,
                  maxLines: 1,
                ),
              ),
              NText('حدود ${faNum(box.minutesToday)} دقیقه', size: 12.5, weight: 700, color: AppColors.gray, maxLines: 1),
            ]),
          if (box.spread > 0 && box.spreadDays > 1) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(18)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.event_note_rounded, size: 20, color: AppColors.black1),
                const SizedBox(width: 8),
                Expanded(
                  child: NText(
                    '${faNum(box.spread)} کارت از روزهای قبل مانده بود؛ آن‌ها را پخش کردیم در ${faNum(box.spreadDays)} روز، از امروز.',
                    size: 12.5,
                    weight: 600,
                    color: AppColors.dark9Color,
                    height: 1.8,
                  ),
                ),
              ]),
            ),
          ],
          const SizedBox(height: 8),
          for (final n in [...waiting, ...done]) ...[
            const Divider(height: 1, color: AppColors.gray2),
            _TodayNote(note: n),
          ],
        ]),
      ),
    ]);
  }
}

class _TodayNote extends StatelessWidget {
  const _TodayNote({required this.note});

  final ReviewBoxNote note;

  @override
  Widget build(BuildContext context) {
    final done = note.due == 0;
    return Semantics(
      container: true,
      button: !done,
      label: done ? '${note.displayTitle}، امروز تمام شد' : '${note.displayTitle}، ${faNum(note.due)} کارت امروز',
      excludeSemantics: true,
      child: InkWell(
        onTap: done ? null : () => openReview(context, noteId: note.noteId, subject: note.reviewSubject),
        borderRadius: BorderRadius.circular(16),
        child: Opacity(
          opacity: done ? 0.6 : 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(children: [
              BookCover(cover: note.cover, title: note.title, subject: note.subject, width: 34, showLabel: false),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  NText(note.displayTitle, size: 14.5, weight: 800, maxLines: 1),
                  const SizedBox(height: 2),
                  Row(children: [
                    Flexible(
                      child: NText(note.subject.isNotEmpty && !note.free ? note.subject : '${faNum(note.total)} کارت',
                          size: 12, weight: 600, color: AppColors.gray, maxLines: 1),
                    ),
                    if (note.levels.length == 5 && note.total > 0) ...[const SizedBox(width: 8), LevelBars(levels: note.levels)],
                  ]),
                ]),
              ),
              if (done)
                Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(color: kRightSoft, borderRadius: BorderRadius.circular(100)),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.check_rounded, size: 18, color: kRightInk),
                    SizedBox(width: 4),
                    NText('تمام', size: 13, weight: 900, color: kRightInk, maxLines: 1),
                  ]),
                )
              else
                // Quiet gray, as in the flashcards tab: the orange button at
                // the foot is the page's one strong action.
                Container(
                  height: 38,
                  padding: const EdgeInsetsDirectional.only(start: 12, end: 6),
                  decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(100)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    NText('${faNum(note.due)} تا', size: 12.5, weight: 900, maxLines: 1),
                    const SizedBox(width: 6),
                    Container(
                      width: 27,
                      height: 27,
                      decoration: const BoxDecoration(color: AppColors.inverse, shape: BoxShape.circle),
                      // Play points right (▶), as on every player.
                      child: const Directionality(textDirection: TextDirection.ltr, child: Icon(Icons.play_arrow_rounded, size: 17, color: Colors.white)),
                    ),
                  ]),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Nothing left today: done (box with a check) or a day off (box with a lid).
class _DayOver extends StatelessWidget {
  const _DayOver({required this.box});

  final ReviewBox box;

  @override
  Widget build(BuildContext context) {
    final done = box.reviewedToday > 0;
    final tomorrow = box.tomorrow;
    return Semantics(
      container: true,
      label: done ? 'امروز تمام شد. ${faNum(box.reviewedToday)} کارت مرور کردید.' : 'امروز کارتی برای مرور نیست.',
      child: _Paper(
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 0, 16),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  NText(done ? 'امروز تمام شد!' : 'امروز استراحت', size: 20, weight: 1000, maxLines: 1),
                  const SizedBox(height: 2),
                  NText(done ? '${faNum(box.reviewedToday)} کارت مرور کردید.' : 'چیزی نوبتش نیست.', size: 13, weight: 600, color: AppColors.gray, height: 1.8),
                  const SizedBox(height: 10),
                  Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(100), boxShadow: notesSoftShadow),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.wb_sunny_rounded, size: 16, color: AppColors.black1),
                      const SizedBox(width: 6),
                      NText(tomorrow > 0 ? 'فردا ${faNum(tomorrow)} کارت' : 'فردا خبری نیست', size: 12.5, weight: 900, maxLines: 1),
                    ]),
                  ),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: SizedBox(height: 178, child: BoxArt(key: ValueKey(done), state: done ? BoxArtState.done : BoxArtState.rest)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Cream notebook paper with a soft shadow (the box's background).
class _Paper extends StatelessWidget {
  const _Paper({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const ThemeColor(0xFFFFFDF8, 0xFF1C2239),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const ThemeColor(0xFFECEBE4, 0xFF2A3152)),
        boxShadow: const [BoxShadow(color: Color(0x12191932), blurRadius: 26, offset: Offset(0, 10))],
      ),
      child: CustomPaint(painter: const NotebookPaper(), child: child),
    );
  }
}

/// The box: what's learned so far, then the five compartments with their
/// counts. Tapping a compartment says which notes are in it.
class _Box extends StatelessWidget {
  const _Box({required this.box});

  final ReviewBox box;

  @override
  Widget build(BuildContext context) {
    final counts = [for (var i = 0; i < 5; i++) i < box.levels.length ? box.levels[i] : 0];
    final learned = counts[4];
    // The compartments hold every card; trust them if the total lags behind.
    final total = [box.total, counts.fold<int>(0, (a, b) => a + b)].reduce((a, b) => a > b ? a : b);
    final share = total == 0 ? 0.0 : (learned / total).clamp(0.0, 1.0);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // The «؟» has a padded 44 px tap area, so less space under this heading.
      _Heading('جعبهٔ شما', help: () => showBoxHelp(context)),
      const SizedBox(height: 4),
      _Paper(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 18, 10, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Semantics(
              container: true,
              label: '${faNum(learned)} از ${faNum(total)} کارت را یاد گرفته‌اید',
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                // One big share; the box below already shows the progress.
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const NText('یاد گرفته‌اید', size: 12.5, weight: 700, color: AppColors.gray, maxLines: 1),
                      NText('${faNum((share * 100).floor())}٪', size: 34, weight: 1000, color: kRightInk, height: 1.2, maxLines: 1),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: NText('${faNum(learned)} از ${faNum(total)} کارت', size: 12.5, weight: 700, color: AppColors.gray, maxLines: 1),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 10),
            BoxCompartments(levels: counts, onTap: (i) => showCompartment(context, box, i)),
            // Each count right under its own compartment, following the box's slant.
            ExcludeSemantics(
              child: LayoutBuilder(builder: (context, c) {
                final w = c.maxWidth;
                // As wide as the gap between compartments, so counts never touch.
                final slot = w * 0.17;
                return SizedBox(
                  height: 50,
                  child: Stack(clipBehavior: Clip.none, children: [
                    for (var i = 0; i < 5; i++)
                      Positioned(
                        left: BoxCompartments.spots[i].$1 * w - slot / 2,
                        width: slot,
                        // One line for all, so they read as a row.
                        top: 4,
                        child: Column(children: [
                          // A big count is shortened («۱٫۲ هزار») and still shrinks to fit.
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: NText(shortCount(counts[i]),
                                size: 19, weight: 1000, color: i == 4 ? kRightInk : AppColors.black1, align: TextAlign.center, maxLines: 1),
                          ),
                          if (i == 4) const NText('یاد گرفتم', size: 10.5, weight: 800, color: kRightInk, align: TextAlign.center, maxLines: 1),
                          if (i == 0) const NText('تازه‌ها', size: 10.5, weight: 800, color: AppColors.gray, align: TextAlign.center, maxLines: 1),
                        ]),
                      ),
                  ]),
                );
              }),
            ),
          ]),
        ),
      ),
    ]);
  }
}

/// The next seven days: short gray bars, today dark, tomorrow named and a
/// step darker.
class _Week extends StatelessWidget {
  const _Week({required this.forecast});

  final List<int> forecast;

  static const _weekday = {
    DateTime.saturday: 'ش',
    DateTime.sunday: 'ی',
    DateTime.monday: 'د',
    DateTime.tuesday: 'س',
    DateTime.wednesday: 'چ',
    DateTime.thursday: 'پ',
    DateTime.friday: 'ج'
  };

  static const _weekdayName = {
    DateTime.saturday: 'شنبه',
    DateTime.sunday: 'یکشنبه',
    DateTime.monday: 'دوشنبه',
    DateTime.tuesday: 'سه‌شنبه',
    DateTime.wednesday: 'چهارشنبه',
    DateTime.thursday: 'پنجشنبه',
    DateTime.friday: 'جمعه'
  };

  @override
  Widget build(BuildContext context) {
    final days = [for (var i = 0; i < 7; i++) i < forecast.length ? forecast[i] : 0];
    final most = days.fold<int>(1, (a, b) => b > a ? b : a);
    final now = DateTime.now();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const _Heading('هفتهٔ پیش رو'),
      const SizedBox(height: 12),
      NCard(
        radius: 28,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Semantics(
                container: true,
                label: '${i == 0 ? 'امروز' : i == 1 ? 'فردا' : _weekdayName[now.add(Duration(days: i)).weekday]}، ${faNum(days[i])} کارت',
                excludeSemantics: true,
                child: Column(children: [
                  NText(faNum(days[i]),
                      size: 12, weight: i <= 1 ? 1000 : 700, color: i <= 1 ? AppColors.black1 : AppColors.gray, align: TextAlign.center, maxLines: 1),
                  const SizedBox(height: 4),
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: days[i] / most),
                    duration: const Duration(milliseconds: 500),
                    builder: (_, v, __) => Container(
                      width: 22,
                      height: 8 + 44 * v,
                      decoration: BoxDecoration(
                        color: i == 0 ? AppColors.inverse : (i == 1 ? const Color(0xFFB4B6C0) : const ThemeColor(0xFFDDDFE6, 0xFF2A3152)),
                        borderRadius: BorderRadius.circular(100),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 24,
                    child: Center(
                      child: i == 0
                          ? Container(
                              height: 24,
                              padding: const EdgeInsets.symmetric(horizontal: 7),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(color: AppColors.inverse, borderRadius: BorderRadius.circular(100)),
                              child: const NText('امروز', size: 10, weight: 800, color: Colors.white, maxLines: 1),
                            )
                          : i == 1
                              ? const NText('فردا', size: 11.5, weight: 900, maxLines: 1)
                              : NText(_weekday[now.add(Duration(days: i)).weekday]!, size: 12, weight: 800, color: AppColors.gray, maxLines: 1),
                    ),
                  ),
                ]),
              ),
            ),
        ]),
      ),
    ]);
  }
}

/// «شروع مرور، N کارت ▶» floating over the foot; the list fades out under it.
class _StartBar extends StatelessWidget {
  const _StartBar({required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 16),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00F5F5F9), AppColors.gray1],
          stops: [0, 0.45],
        ),
      ),
      child: Semantics(
        button: true,
        label: text,
        excludeSemantics: true,
        child: GestureDetector(
          key: const ValueKey('box-start'),
          onTap: onTap,
          child: Container(
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(100),
              boxShadow: const [BoxShadow(color: Color(0xFFC43815), offset: Offset(0, 5))],
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              NText(text, size: 16, weight: 1000, color: Colors.white, maxLines: 1),
              const SizedBox(width: 10),
              Container(
                width: 30,
                height: 30,
                decoration: const BoxDecoration(color: Color(0x33FFFFFF), shape: BoxShape.circle),
                // Play points right (▶), as on every player.
                child: const Directionality(textDirection: TextDirection.ltr, child: Icon(Icons.play_arrow_rounded, size: 19, color: Colors.white)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _EmptyBox extends StatelessWidget {
  const _EmptyBox();

  @override
  Widget build(BuildContext context) {
    return _Paper(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 30, 24, 24),
        child: Column(children: [
          const SizedBox(height: 150, child: Center(child: BoxArt(state: BoxArtState.empty))),
          const SizedBox(height: 18),
          const NText('جعبهٔ شما هنوز خالی است', size: 19, weight: 1000, align: TextAlign.center),
          const SizedBox(height: 6),
          const NText('از بخش فلش‌کارت‌ها مستقیم کارت بسازید، یا در جزوه هر بلاک را به چپ بکشید تا به جعبهٔ لایتنر اضافه شود.',
              size: 13, weight: 500, color: AppColors.gray, align: TextAlign.center, height: 1.9),
          const SizedBox(height: 18),
          ReButton(text: 'رفتن به جزوه‌ها', onPressed: () => Navigator.of(context).maybePop()),
        ]),
      ),
    );
  }
}

Widget _sheetHandle() => Center(
      child: Container(
        width: 40,
        height: 5,
        margin: const EdgeInsets.only(bottom: 18),
        decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(100)),
      ),
    );

Future<void> _sheet(BuildContext context, List<Widget> children) => showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ),
      ),
    );

/// The «؟» beside «جعبه‌ت»: how cards move through the box.
Future<void> showBoxHelp(BuildContext context) {
  Widget row(IconData icon, Color ink, Color bg, String title, String body) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
            child: Icon(icon, color: ink),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              NText(title, size: 14.5, weight: 900),
              NText(body, size: 12.5, weight: 500, color: AppColors.gray, height: 1.8),
            ]),
          ),
        ]),
      );
  return _sheet(context, [
    _sheetHandle(),
    const NText('جعبه چطور کار می‌کند؟', size: 18, weight: 1000),
    const SizedBox(height: 16),
    row(Icons.check_rounded, kRightInk, kRightSoft, 'یادم بود', 'کارت به خانهٔ بعد می‌رود و دیرتر برمی‌گردد.'),
    row(Icons.replay_rounded, kWrongInk, kWrongSoft, 'یادم نبود', 'آخر همان مرور یک بار دیگر می‌آید، بعد فردا.'),
    row(Icons.emoji_events_rounded, const Color(0xFF1C9A62), kRightSoft, 'خانهٔ آخر', 'کارتی را که به این‌جا برسد یاد گرفته‌اید؛ گاهی برای یادآوری برمی‌گردد.'),
    const SizedBox(height: 6),
    ReButton(text: 'فهمیدم', background: AppColors.inverse, onPressed: () => Navigator.of(context).pop()),
  ]);
}

const _compartmentNames = ['خانهٔ اول', 'خانهٔ دوم', 'خانهٔ سوم', 'خانهٔ چهارم', 'یاد گرفتم'];
const _compartmentAbout = [
  'کارت‌های تازه و آن‌هایی که یادتان نبود؛ زود برمی‌گردند.',
  'تازه دارید یادشان می‌گیرید؛ چند روز بعد برمی‌گردند.',
  'در نیمهٔ راه‌اند؛ هر چند روز یک بار برمی‌گردند.',
  'تقریباً یادشان گرفته‌اید؛ دیر به دیر برمی‌گردند.',
  'این‌ها را یاد گرفته‌اید؛ فقط گاهی برای یادآوری برمی‌گردند.',
];

/// One compartment: how many cards it holds and from which notes.
Future<void> showCompartment(BuildContext context, ReviewBox box, int index) {
  final count = index < box.levels.length ? box.levels[index] : 0;
  final notes = [
    for (final n in box.notes)
      if (n.levels.length > index && n.levels[index] > 0) n
  ]..sort((a, b) => b.levels[index].compareTo(a.levels[index]));
  final learned = index == 4;
  return _sheet(context, [
    _sheetHandle(),
    Row(children: [
      Container(
        height: 30,
        constraints: const BoxConstraints(minWidth: 34),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: learned ? const Color(0xFF1C9A62) : const ThemeColor(0xFFFFFDF6, 0xFF141930),
          borderRadius: BorderRadius.circular(9),
          boxShadow: const [BoxShadow(color: Color(0x335A4632), blurRadius: 2, offset: Offset(0, 1))],
        ),
        child: learned
            ? const Icon(Icons.check_rounded, size: 20, color: Colors.white)
            : NText(faNum(index + 1), size: 17, weight: 1000, color: const ThemeColor(0xFF5A4632, 0xFFD1B89F), maxLines: 1),
      ),
      const SizedBox(width: 10),
      Expanded(child: NText(_compartmentNames[index], size: 18, weight: 1000, maxLines: 1)),
      NText('${faNum(count)} کارت', size: 13, weight: 700, color: AppColors.gray, maxLines: 1),
    ]),
    const SizedBox(height: 6),
    NText(count == 0 ? 'این خانه فعلاً خالی است.' : _compartmentAbout[index], size: 12.5, weight: 500, color: AppColors.gray, height: 1.8),
    const SizedBox(height: 10),
    Flexible(
      child: SingleChildScrollView(
        child: Column(children: [
          for (final n in notes) ...[
            const Divider(height: 1, color: AppColors.gray2),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(children: [
                BookCover(cover: n.cover, title: n.title, subject: n.subject, width: 30, showLabel: false),
                const SizedBox(width: 12),
                Expanded(child: NText(n.title, size: 14, weight: 800, maxLines: 1)),
                NText('${faNum(n.levels[index])} کارت', size: 13, weight: 800, maxLines: 1),
              ]),
            ),
          ],
        ]),
      ),
    ),
    const SizedBox(height: 8),
    ReButton(text: 'باشه', background: AppColors.inverse, onPressed: () => Navigator.of(context).pop()),
  ]);
}

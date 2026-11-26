import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/box_art.dart';
import 'package:simo_learn/presentation/screens/notes/notes_tab.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/pastel_cover.dart';
import 'package:simo_learn/presentation/widgets/re_button.dart';
import 'package:simo_learn/utils/_utils.dart';

/// The Leitner box: today's cards by note, the week ahead, and how the
/// compartments work. There is no list of cards: tapping goes to review.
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
        final today = box.notes.where((n) => n.due > 0).toList();
        return NotesPage(
          bottom: box.dueToday == 0
              ? null
              : Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                  child: ReButton(text: 'شروع مرور امروز', onPressed: () => openReview(context)),
                ),
          child: RefreshIndicator(
            color: AppColors.black1,
            onRefresh: () => NotesStore.instance.refresh(force: true),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                const NotesTopBar(title: 'جعبه لایتنر'),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (box.total == 0)
                      const NMessage(
                        title: 'جعبه‌ت خالیه',
                        body: 'تو جزوه‌ها دکمه جعبه‌ی کنار چیزهای مهم رو بزن، یا سوال‌هایی که غلط زدی رو بنداز این‌جا.',
                        iconWidget: BoxIcon(size: 30),
                      )
                    else ...[
                      _Heading('کارت‌های امروز', box.dueToday > 0 ? '${faNum(box.dueToday)} کارت، حدود ${faNum(box.minutesToday)} دقیقه' : null),
                      const SizedBox(height: 12),
                      if (today.isEmpty)
                        NCard(
                          radius: 28,
                          child: NText(
                            box.reviewedToday > 0
                                ? 'امروز همه رو مرور کردی. فردا ${faNum(box.tomorrow)} کارت داری.'
                                : 'امروز کارتی نداری. فردا ${faNum(box.tomorrow)} کارت داری.',
                            size: 13.5,
                            weight: 600,
                            color: AppColors.gray,
                            height: 1.8,
                          ),
                        )
                      else
                        NCard(
                          radius: 28,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                          child: Column(children: [
                            for (var i = 0; i < today.length; i++) ...[
                              if (i > 0) const Divider(height: 1, color: AppColors.gray2),
                              _TodayNote(note: today[i]),
                            ],
                          ]),
                        ),
                      const SizedBox(height: 26),
                      _Heading('هفته پیش رو', 'میانگین روزی ${faNum((box.forecast.fold<int>(0, (a, b) => a + b) / 7).round())} کارت'),
                      const SizedBox(height: 12),
                      _Forecast(forecast: box.forecast),
                      const SizedBox(height: 26),
                      const _Heading('خونه‌های جعبه', null),
                      const SizedBox(height: 12),
                      _Compartments(levels: box.levels),
                    ],
                  ]),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.trailing);

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Expanded(child: NText(title, size: 18, weight: 900, maxLines: 1)),
      if (trailing != null) NText(trailing!, size: 12.5, weight: 600, color: AppColors.gray, maxLines: 1),
    ]);
  }
}

class _TodayNote extends StatelessWidget {
  const _TodayNote({required this.note});

  final ReviewBoxNote note;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => openReview(context, noteId: note.noteId),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          BookCover(title: note.title, width: 34, showLabel: false),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              NText(note.title, size: 14.5, weight: 800, maxLines: 1),
              NText('${faNum(note.total)} کارت تو جعبه', size: 12, weight: 500, color: AppColors.gray, maxLines: 1),
            ]),
          ),
          Container(
            constraints: const BoxConstraints(minWidth: 44),
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(100)),
            child: NText(faNum(note.due), size: 13.5, weight: 900, align: TextAlign.center, maxLines: 1),
          ),
        ]),
      ),
    );
  }
}

/// The next seven days as capsules: today dark, the busiest day blue.
class _Forecast extends StatelessWidget {
  const _Forecast({required this.forecast});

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

  @override
  Widget build(BuildContext context) {
    final days = [for (var i = 0; i < 7; i++) i < forecast.length ? forecast[i] : 0];
    final most = days.fold<int>(1, (a, b) => b > a ? b : a);
    var busiest = -1;
    for (var i = 1; i < 7; i++) {
      if (days[i] == most && days[i] > 0 && busiest < 0) busiest = i;
    }
    final now = DateTime.now();
    return NCard(
      radius: 28,
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
      child: Row(children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Column(children: [
                Container(
                  height: 120,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFAFAFB),
                    borderRadius: BorderRadius.circular(100),
                    border: Border.all(color: const Color(0xFFEEEFF3)),
                  ),
                  padding: const EdgeInsets.all(2),
                  child: Column(children: [
                    const SizedBox(height: 6),
                    NText(faNum(days[i]), size: 12.5, weight: 900, color: const Color(0xFF4A4A52), align: TextAlign.center, maxLines: 1),
                    const Spacer(),
                    TweenAnimationBuilder<double>(
                      tween: Tween(end: days[i] / most),
                      duration: const Duration(milliseconds: 500),
                      builder: (_, v, __) => Container(
                        height: days[i] == 0 ? 0 : 22 + 66 * v,
                        decoration: BoxDecoration(
                          color: i == 0 ? AppColors.black1 : (i == busiest ? AppColors.secondary : const Color(0xFFC7D0FA)),
                          borderRadius: BorderRadius.circular(100),
                        ),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 8),
                Container(
                  height: 30,
                  constraints: const BoxConstraints(minWidth: 30),
                  alignment: Alignment.center,
                  padding: EdgeInsets.symmetric(horizontal: i == 0 ? 6 : 0),
                  decoration: BoxDecoration(
                    color: i == 0 ? AppColors.black1 : Colors.transparent,
                    shape: i == 0 ? BoxShape.rectangle : BoxShape.circle,
                    borderRadius: i == 0 ? BorderRadius.circular(100) : null,
                    border: i == 0 ? null : Border.all(color: AppColors.gray2),
                  ),
                  child: NText(i == 0 ? 'امروز' : _weekday[now.add(Duration(days: i)).weekday]!,
                      size: i == 0 ? 10.5 : 11.5, weight: 800, color: i == 0 ? Colors.white : AppColors.gray, align: TextAlign.center, maxLines: 1),
                ),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// The box itself, on notebook paper: a stack per compartment as big as
/// the count in it, the exact numbers underneath.
class _Compartments extends StatelessWidget {
  const _Compartments({required this.levels});

  final List<int> levels;

  @override
  Widget build(BuildContext context) {
    final counts = [for (var i = 0; i < 5; i++) i < levels.length ? levels[i] : 0];
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDF8),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFECEBE4)),
        boxShadow: const [BoxShadow(color: Color(0x12191932), blurRadius: 26, offset: Offset(0, 10))],
      ),
      child: CustomPaint(
        painter: const NotebookPaper(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 14, 10, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            BoxCompartments(levels: counts),
            const SizedBox(height: 10),
            // Under each compartment its count; compartment I is on the right.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(children: [
                for (var i = 0; i < 5; i++)
                  Expanded(
                    child: Column(children: [
                      // A big count is shortened («۱٫۲ هزار») and still shrinks to fit.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: NText(shortCount(counts[i]),
                            size: 19, weight: 1000, color: i == 4 ? kRightInk : AppColors.black1, align: TextAlign.center, maxLines: 1),
                      ),
                      NText(i == 4 ? 'یاد گرفتم' : 'کارت', size: 10.5, weight: 700, color: AppColors.gray, align: TextAlign.center, maxLines: 1),
                    ]),
                  ),
              ]),
            ),
            const SizedBox(height: 12),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: NText('یادت بود؟ کارت می‌ره خونه بعد و دیرتر برمی‌گرده. یادت نبود؟ آخر همون مرور یه بار دیگه میاد، بعد فردا.',
                  size: 12, weight: 500, color: AppColors.gray, height: 1.9),
            ),
          ]),
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/notes_tab.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/widgets/re_button.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:solar_icons/solar_icons.dart';

/// The Leitner box: how many cards sit in each compartment, per note, and
/// the streak.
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
        final most = box.levels.fold<int>(1, (a, b) => b > a ? b : a);
        return NotesPage(
          bottom: box.dueToday == 0
              ? null
              : Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                  child: ReButton(text: 'مرور ${faNum(box.dueToday)} کارت', onPressed: () => openReview(context)),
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        Expanded(child: _Stat(value: faNum(box.dueToday), label: 'برای امروز')),
                        const SizedBox(width: 10),
                        Expanded(child: _Stat(value: faNum(box.total), label: 'کل کارت‌ها')),
                        const SizedBox(width: 10),
                        Expanded(child: _Stat(value: '${faNum(box.streakDays)} روز', label: 'پشت سر هم')),
                      ]),
                      const SizedBox(height: 16),
                      NCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const NText('خونه‌های جعبه', size: 16, weight: 900),
                            const SizedBox(height: 12),
                            for (var i = 0; i < 5; i++) ...[
                              Row(children: [
                                SizedBox(width: 64, child: NText(i == 4 ? 'یاد گرفتم' : 'خونه ${faNum(i + 1)}', size: 12, weight: 700, color: i == 4 ? kRightInk : AppColors.black1, maxLines: 1)),
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(100),
                                    child: TweenAnimationBuilder<double>(
                                      tween: Tween(end: box.levels[i] / most),
                                      duration: const Duration(milliseconds: 500),
                                      builder: (_, v, __) => LinearProgressIndicator(
                                        value: v,
                                        minHeight: 14,
                                        backgroundColor: AppColors.gray2,
                                        color: i == 4 ? AppColors.success : Color.lerp(AppColors.black1, const Color(0xFFB0B0B5), i / 4),
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(width: 36, child: NText(faNum(box.levels[i]), size: 12, weight: 800, align: TextAlign.left, maxLines: 1)),
                              ]),
                              const SizedBox(height: 10),
                            ],
                            const NText('هر بار بلد باشی، کارت می‌ره خونه بعد و دیرتر برمی‌گرده. یادت نباشه، برمی‌گرده خونه اول.',
                                size: 12, weight: 500, color: AppColors.gray, height: 1.9),
                          ],
                        ),
                      ),
                      if (box.notes.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        const NText('بر اساس جزوه', size: 18, weight: 800),
                        const SizedBox(height: 10),
                        for (final n in box.notes) ...[
                          NCard(
                            radius: 100,
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                            onTap: n.due > 0 ? () => openReview(context, noteId: n.noteId) : null,
                            child: Row(children: [
                              Expanded(child: NText(n.title, size: 14, weight: 700, maxLines: 1)),
                              NText('${faNum(n.total)} کارت', size: 12, weight: 600, color: AppColors.gray, maxLines: 1),
                              if (n.due > 0) ...[
                                const SizedBox(width: 8),
                                NPill('${faNum(n.due)} امروز', background: AppColors.black1, color: Colors.white),
                              ],
                            ]),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ],
                      if (box.total == 0)
                        const NMessage(
                          title: 'جعبه‌ت خالیه',
                          body: 'تو درسنامه‌ها دکمه جعبه‌ی کنار چیزهای مهم رو بزن، یا سوال‌هایی که غلط زدی رو بنداز این‌جا.',
                          icon: SolarIconsOutline.layers,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return NCard(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        NText(value, size: 20, weight: 900, maxLines: 1),
        NText(label, size: 11, weight: 600, color: AppColors.gray, maxLines: 1),
      ]),
    );
  }
}

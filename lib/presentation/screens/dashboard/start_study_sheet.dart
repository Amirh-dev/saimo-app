import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simo_learn/features/dashboard/dashboard_repository.dart';
import 'package:simo_learn/features/free_study/free_study.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/utils/_utils.dart';

/// What the student picked to study.
sealed class StartChoice {
  const StartChoice();
}

class StartTask extends StartChoice {
  const StartTask(this.task);
  final DashboardTaskItem task;
}

/// No plan: the timer runs and the app asks afterwards.
class StartFree extends StartChoice {
  const StartFree();
}

/// Today's unfinished tasks, the half-done ones first (closest to the end
/// on top), then the ones not started, in the day's order. Free sessions
/// are not tasks: they stay out of the list.
List<DashboardTaskItem> unfinishedTasks(List<DashboardTaskItem> today) {
  final open = [
    for (final t in today)
      if (!t.isDone && t.title != kFreeStudyTitle) t,
  ];
  final started = [for (final t in open) if (t.progressSeconds > 0) t]
    ..sort((a, b) => b.percentage.compareTo(a.percentage));
  final fresh = [for (final t in open) if (t.progressSeconds <= 0) t];
  return [...started, ...fresh];
}

/// «شروع مطالعه» with unfinished tasks today: the student picks one, so
/// planned work comes before a free session; free study waits at the
/// bottom, quietly.
/// [today] must hold at least one unfinished task.
Future<StartChoice?> showStartStudySheet(BuildContext context, List<DashboardTaskItem> today) {
  return showModalBottomSheet<StartChoice>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => StartStudySheet(tasks: unfinishedTasks(today)),
  );
}

class StartStudySheet extends StatelessWidget {
  const StartStudySheet({super.key, required this.tasks});

  final List<DashboardTaskItem> tasks;

  @override
  Widget build(BuildContext context) {
    final started = tasks.where((t) => t.progressSeconds > 0).toList();
    final fresh = tasks.where((t) => t.progressSeconds <= 0).toList();
    final maxHeight = MediaQuery.sizeOf(context).height * 0.82;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: const BoxDecoration(
        color: AppColors.whiteSec,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: SafeArea(
        top: false,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 10),
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const ThemeColor(0xFFDCDDE3, 0xFF2A3152),
                    borderRadius: BorderRadius.circular(100),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                child: Row(
                  children: [
                    const Expanded(
                      child: ReText('سراغ کدوم بریم؟',
                          textAlign: TextAlign.right, fontSize: 18, fontWeight: 1000),
                    ),
                    Semantics(
                      button: true,
                      label: 'بستن',
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).maybePop(),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: const BoxDecoration(color: AppColors.gray1, shape: BoxShape.circle),
                          child: const Icon(Icons.close_rounded, size: 20, color: AppColors.black1),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: const ReText(
                  'یکی از تسک‌های امروزت رو شروع کن.',
                  textAlign: TextAlign.right,
                  fontSize: 13,
                  color: AppColors.gray,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
              Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    children: [
                      if (started.isNotEmpty) ...[
                        const _Section('تسک‌های نیمه‌کاره'),
                        for (final t in started) _TaskRow(task: t),
                      ],
                      if (fresh.isNotEmpty) ...[
                        if (started.isNotEmpty) const SizedBox(height: 6),
                        const _Section('تسک‌های شروع‌نشده'),
                        for (final t in fresh) _TaskRow(task: t),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 10),
              // The way out with no plan: a plain outline, under the tasks.
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: OutlinedButton(
                  key: const ValueKey('start-free'),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    Navigator.of(context).pop(const StartFree());
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.black1,
                    minimumSize: const Size.fromHeight(52),
                    shape: const StadiumBorder(),
                    side: const BorderSide(color: ThemeColor(0xFFD5D7DE, 0xFF2A3152), width: 1.5),
                  ),
                  child: const ReText('مطالعه آزاد، بدون تسک', fontSize: 14, fontWeight: FontWeight.w900),
                ),
              ),
              const SizedBox(height: 6),
              const Center(
                child: ReText(
                  'آخرش باید بگی چی خوندی',
                  fontSize: 10.5,
                  color: AppColors.gray,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
        child: ReText(text, textAlign: TextAlign.right, fontSize: 12, fontWeight: FontWeight.w900, color: AppColors.gray),
      );
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.task});

  final DashboardTaskItem task;

  @override
  Widget build(BuildContext context) {
    final started = task.progressSeconds > 0;
    final done = convertToPersianNumbers('${task.progressSeconds ~/ 60}');
    final plan = convertToPersianNumbers('${task.maxDuration}');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.gray1,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          key: ValueKey('start-task-${task.id}'),
          borderRadius: BorderRadius.circular(24),
          onTap: () {
            HapticFeedback.selectionClick();
            Navigator.of(context).pop(StartTask(task));
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ReText(task.title, textAlign: TextAlign.right, fontSize: 14, fontWeight: FontWeight.w900, maxLines: 1),
                      const SizedBox(height: 6),
                      if (started)
                        Row(
                          children: [
                            ReText('$done از $plan دقیقه', fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.gray),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(100),
                                child: LinearProgressIndicator(
                                  value: (task.percentage / 100).clamp(0.0, 1.0),
                                  minHeight: 4,
                                  backgroundColor: AppColors.gray2,
                                  valueColor: const AlwaysStoppedAnimation(AppColors.secondary),
                                ),
                              ),
                            ),
                          ],
                        )
                      else
                        ReText('$plan دقیقه', textAlign: TextAlign.right, fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.gray),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                  child: const Icon(Icons.play_arrow_rounded, color: AppColors.onDark, size: 22, textDirection: TextDirection.ltr),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

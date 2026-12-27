import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/free_study/free_study.dart';
import 'package:simo_learn/presentation/screens/tasks/task_mapping.dart';
import 'package:simo_learn/presentation/screens/tasks/task_report_popup.dart';
import 'package:simo_learn/presentation/screens/tasks/tasks_api.dart';
import 'package:simo_learn/presentation/screens/tasks/weekly/week_plan.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';

/// Yesterday's tasks that can still be done today: never started (a started
/// timer belongs to the day it ran on), and not a repeating task today has
/// its own copy of. [tasks] are both days'.
List<Map<String, dynamic>> leftoversOf(
    List<Map<String, dynamic>> tasks, Jalali today) {
  bool on(Map<String, dynamic> task, Jalali day) {
    final date = task['date'];
    return date is Jalali && isSameJalaliDay(date, day);
  }

  final repeatingToday = {
    for (final task in tasks)
      if (task['recurrenceId'] != null && on(task, today)) task['recurrenceId'],
  };
  return [
    for (final task in tasks)
      if (on(task, today.addDays(-1)) &&
          task['status'] == 'pending' &&
          (task['elapsedSeconds'] as int? ?? 0) == 0 &&
          task['title'] != kFreeStudyTitle &&
          !repeatingToday.contains(task['recurrenceId']))
        task,
  ];
}

/// «۲ تسک از دیروز مونده», with one tap to bring them to today. Takes no
/// room on a day with nothing left over, or once closed for the day.
class LeftoverStrip extends StatefulWidget {
  const LeftoverStrip({super.key, required this.api, this.refreshedAt});

  final TasksApi api;

  /// When the home last heard from the server; a change asks again here.
  final DateTime? refreshedAt;

  @override
  State<LeftoverStrip> createState() => _LeftoverStripState();
}

class _LeftoverStripState extends State<LeftoverStrip> {
  static const String _closedKey = 'leftovers_closed_day';

  List<Map<String, dynamic>> _tasks = const [];
  bool _moving = false;
  int _request = 0;

  static Jalali get _today {
    final now = Jalali.now();
    return Jalali(now.year, now.month, now.day);
  }

  static String _dayKey(Jalali day) => '${day.year}-${day.month}-${day.day}';

  @override
  void initState() {
    super.initState();
    if (widget.refreshedAt != null) unawaited(_load());
  }

  @override
  void didUpdateWidget(LeftoverStrip old) {
    super.didUpdateWidget(old);
    if (old.refreshedAt != widget.refreshedAt && !_moving) unawaited(_load());
  }

  Future<void> _load() async {
    final request = ++_request;
    final today = _today;
    try {
      final prefs = await SharedPreferences.getInstance();
      final closed = prefs.getString(_closedKey) == _dayKey(today);
      final tasks = closed
          ? const <Map<String, dynamic>>[]
          : leftoversOf(
              await widget.api.fetchSchedule(
                  start: today.addDays(-1), end: today.addDays(1)),
              today);
      if (!mounted || request != _request) return;
      setState(() => _tasks = tasks);
    } catch (error) {
      // An extra on the home: it just stays as it was.
      debugPrint('Leftovers failed: $error');
    }
  }

  Future<void> _close() async {
    HapticFeedback.selectionClick();
    _request++;
    setState(() => _tasks = const []);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_closedKey, _dayKey(_today));
  }

  Future<void> _bring() async {
    if (_moving) return;
    HapticFeedback.lightImpact();
    _request++;
    setState(() => _moving = true);
    final today = _today;
    final left = [..._tasks];
    var moved = 0;
    Object? failure;
    for (final task in _tasks) {
      try {
        await widget.api.moveTask(task, today);
        left.remove(task);
        moved++;
      } catch (error) {
        failure = error;
      }
    }
    if (!mounted) return;
    setState(() {
      _moving = false;
      _tasks = left;
    });
    if (failure != null) {
      showReToast(
        context,
        failure is TaskActionException
            ? failure.message
            : 'جابه‌جایی تسک ناموفق بود. دوباره امتحان کن.',
        ReToastType.failed,
      );
    } else {
      showReToast(context, convertToPersianNumbers('$moved تسک به امروز اومد'),
          ReToastType.success);
    }
  }

  /// How much there is; for a single task, which one.
  String get _detail {
    final minutes =
        _tasks.fold<int>(0, (sum, task) => sum + taskPlannedMinutes(task));
    final length =
        minutes == 0 ? null : studiedLabel(Duration(minutes: minutes));
    final only = _tasks.length == 1 ? '${_tasks.single['title'] ?? ''}' : null;
    return [
      if (only != null && only.isNotEmpty) only,
      if (length != null) length else if (only == null) 'چک‌لیست',
    ].join('، ');
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: _tasks.isEmpty
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: _strip(),
            ),
    );
  }

  Widget _strip() {
    return Container(
      key: const ValueKey('home-leftovers'),
      height: 66,
      padding: const EdgeInsetsDirectional.only(start: 13, end: 6),
      decoration: BoxDecoration(
        color: AppColors.whiteSec,
        borderRadius: BorderRadius.circular(100),
        boxShadow: [
          BoxShadow(
            color: AppColors.scrim.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
                color: ThemeColor(0xFFFCF1DC, 0xFF3A3233), shape: BoxShape.circle),
            child: const Icon(Icons.history_rounded,
                size: 21, color: ThemeColor(0xFFB9780A, 0xFFF0B430)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ReText(
                  convertToPersianNumbers(
                      '${_tasks.length} تسک از دیروز مونده'),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w900,
                  color: AppColors.black1,
                  maxLines: 1,
                  textAlign: TextAlign.right,
                ),
                const SizedBox(height: 2),
                ReText(
                  _detail,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.gray,
                  maxLines: 1,
                  textAlign: TextAlign.right,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            button: true,
            child: GestureDetector(
              key: const ValueKey('home-leftovers-bring'),
              behavior: HitTestBehavior.opaque,
              onTap: _bring,
              child: Container(
                height: 42,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: AppColors.inverse,
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Kept in place, so the button does not change size.
                    Opacity(
                      opacity: _moving ? 0 : 1,
                      child: const ReText(
                        'بیار به امروز',
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: AppColors.onDark,
                      ),
                    ),
                    if (_moving)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.2, color: AppColors.onDark),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: 'بستن',
            child: GestureDetector(
              key: const ValueKey('home-leftovers-close'),
              behavior: HitTestBehavior.opaque,
              onTap: _moving ? null : _close,
              child: const SizedBox(
                width: 40,
                height: 48,
                child:
                    Icon(Icons.close_rounded, size: 18, color: AppColors.gray),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

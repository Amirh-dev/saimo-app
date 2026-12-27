import 'package:simo_learn/features/task_kind/task_kind.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/dashboard/dashboard_repository.dart';
import 'package:simo_learn/features/free_study/free_study.dart';
import 'package:simo_learn/features/study_hall/hall_avatar.dart';
import 'package:simo_learn/features/study_hall/hall_avatar_store.dart';
import 'package:simo_learn/features/study_hall/study_hall_api.dart';
import 'package:simo_learn/presentation/screens/dashboard/start_study_sheet.dart';
import 'package:simo_learn/presentation/screens/study_hall/desk_free_sheet.dart';
import 'package:simo_learn/presentation/screens/study_hall/study_desk_screen.dart';
import 'package:simo_learn/presentation/screens/tasks/task_timer_service.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';

/// «شروع مطالعه» on the home. With any unfinished task today it always
/// asks which one (free sessions are not listed; free study resumes one left
/// paused), half-done on top,
/// free study last and quiet. With nothing to pick it asks only how many
/// minutes, then a free session of that length starts; what it was is asked
/// afterwards. While a timer runs, the card leads back to the desk instead.
class FreeStudyCard extends StatefulWidget {
  const FreeStudyCard({
    super.key,
    this.todayTasks,
    this.onBack,
    this.api,
    this.timer,
    this.openDesk,
    this.chooser,
    this.minutesPicker,
    this.hallRepository,
  });

  /// Today's tasks, to go on with a free session left paused.
  final List<DashboardTaskItem>? todayTasks;

  /// Called after the desk closes (the home reloads).
  final VoidCallback? onBack;

  /// Tests pass their own.
  final FreeStudyApi? api;
  final TaskTimerService? timer;
  final Future<void> Function(BuildContext context, Map<String, dynamic> task,
      {required bool autostart})? openDesk;

  /// Tests answer the «سراغ کدوم بریم؟» sheet themselves.
  final Future<StartChoice?> Function(
      BuildContext context, List<DashboardTaskItem> today)? chooser;

  /// Tests answer «چند دقیقه می‌خونی؟» themselves.
  final Future<FreeStudyChoice?> Function(BuildContext context)? minutesPicker;

  /// Where the character comes from (tests pass their own).
  final StudyHallRepository? hallRepository;

  @override
  State<FreeStudyCard> createState() => _FreeStudyCardState();
}

class _FreeStudyCardState extends State<FreeStudyCard> {
  late final TaskTimerService _timer =
      widget.timer ?? TaskTimerService.instance;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    // The home desk shows your own character from the first frame: the copy
    // on the phone at once, then the server's (the same on every phone).
    final store = HallAvatarStore.instance;
    unawaited(store.load());
    final repo = _hallRepository();
    if (repo != null) {
      unawaited(store.syncOnce(() async => (await repo.load()).myAvatar, repo.saveAvatar));
    }
  }

  StudyHallRepository? _hallRepository() {
    final given = widget.hallRepository;
    if (given != null) return given;
    try {
      return StudyHallRepository(context.read<GraphQLRepository>());
    } catch (_) {
      return null; // No backend here (some tests).
    }
  }

  bool get _studying =>
      _timer.hasActiveTask && _timer.isRunning && !_timer.isCompleted;

  Future<void> _open(Map<String, dynamic> task, {required bool autostart}) {
    final open = widget.openDesk;
    if (open != null) return open(context, task, autostart: autostart);
    return Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) =>
          StudyDeskScreen(task: task, onPop: () {}, autostart: autostart),
    ));
  }

  /// Just the desk, no task and no timer: to look at it.
  Future<void> _viewDesk() async {
    HapticFeedback.selectionClick();
    await _open(<String, dynamic>{}, autostart: false);
    widget.onBack?.call();
  }

  Future<void> _tap() async {
    if (_starting) return;
    HapticFeedback.mediumImpact();

    // A timer already going: back to it.
    final current = _timer.taskData;
    if (current != null && !_timer.isCompleted && _timer.isRunning) {
      await _open(current, autostart: false);
      widget.onBack?.call();
      return;
    }

    final today = widget.todayTasks ?? const <DashboardTaskItem>[];
    final pausedFree =
        today.where((t) => t.title == kFreeStudyTitle && !t.isDone).firstOrNull;

    // Something to pick: always ask, free study included.
    if (unfinishedTasks(today).isNotEmpty) {
      final choice =
          await (widget.chooser ?? showStartStudySheet)(context, today);
      if (!mounted || choice == null) return;
      if (choice case StartTask(:final task)) {
        await _open(task.toMap(), autostart: true);
        widget.onBack?.call();
        return;
      }
      // Free study: a session left paused today goes on, not doubled.
      if (pausedFree != null) {
        await _open(pausedFree.toMap(), autostart: true);
        widget.onBack?.call();
        return;
      }
      await _askMinutesAndStart();
      return;
    }

    // No task, but a free session left paused with time on it: go on.
    if (pausedFree != null && pausedFree.progressSeconds > 0) {
      await _open(pausedFree.toMap(), autostart: true);
      widget.onBack?.call();
      return;
    }

    // Nothing to pick: only how long, then a free session of that length.
    await _askMinutesAndStart(leftover: pausedFree);
  }

  /// Free study has a length: ask it, then start a session that long.
  Future<void> _askMinutesAndStart({DashboardTaskItem? leftover}) async {
    final choice =
        await (widget.minutesPicker ?? showDeskFreeSheet)(context);
    if (!mounted || choice == null) return;
    if (leftover != null) {
      // An empty one left over: drop it rather than keep two.
      unawaited(_api().delete(leftover.id).catchError((Object _) {}));
    }
    await _startFree(minutes: choice.minutes, kinds: choice.kinds);
  }

  FreeStudyApi _api() =>
      widget.api ?? FreeStudyApi(context.read<GraphQLRepository>());

  /// A new free session, [minutes] long and counting down.
  Future<void> _startFree(
      {required int minutes, required List<TaskKind> kinds}) async {
    setState(() => _starting = true);
    Map<String, dynamic>? task;
    try {
      task = await _api().create(minutes: minutes, kinds: kinds);
    } catch (error) {
      debugPrint('Free study start failed: $error');
    } finally {
      if (mounted) setState(() => _starting = false);
    }
    if (!mounted) return;
    if (task == null) {
      showReToast(context, 'شروع نشد. اینترنتت رو چک کن و دوباره بزن.',
          ReToastType.failed);
      return;
    }
    await _open(task, autostart: true);
    widget.onBack?.call();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_timer, HallAvatarStore.instance]),
      builder: (context, _) {
        final studying = _studying;
        final card = _desk(studying);
        // The orange button starts studying; the rest of the card only
        // opens the desk to look at (or, while studying, goes back to it).
        return GestureDetector(
          key: const ValueKey('free-study-view'),
          behavior: HitTestBehavior.opaque,
          onTap: studying ? _tap : _viewDesk,
          child:
              KeyedSubtree(key: const ValueKey('free-study-card'), child: card),
        );
      },
    );
  }

  /// Your own character at the desk, at night by the city's lit windows: the
  /// study hall's look, brought to the home.
  Widget _desk(bool studying) {
    final avatar = HallAvatarStore.instance.avatar;
    return Container(
      height: 168,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2F3363), Color(0xFF1B1D33)],
        ),
        boxShadow: [
          BoxShadow(
              color: const Color(0xFF1B1D33).withValues(alpha: 0.28),
              blurRadius: 24,
              offset: const Offset(0, 12)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: _SkylinePainter())),
          // The desk edge the character sits at.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 26,
            child: Container(color: const Color(0xFF6B4A35)),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 26,
            height: 5,
            child: Container(color: const Color(0xFF8A6246)),
          ),
          // A warm lamp glow behind the character.
          Positioned(
            left: 4,
            bottom: 10,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  const Color(0xFFFFC566)
                      .withValues(alpha: studying ? 0.45 : 0.22),
                  const Color(0xFFFFC566).withValues(alpha: 0),
                ]),
              ),
            ),
          ),
          Positioned(
            left: 18,
            bottom: 22,
            width: 116,
            height: 132,
            child: SvgPicture.string(
              hallAvatarSvg(avatar,
                  viewBox: '-64 -176 128 150', mood: 'normal'),
              alignment: Alignment.bottomCenter,
            ),
          ),
          if (!studying)
            Positioned(
              left: 14,
              top: 14,
              child: Semantics(
                button: true,
                label: 'دیدن میز من',
                excludeSemantics: true,
                child: Container(
                  key: const ValueKey('free-study-view-chip'),
                  height: 28,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(100),
                    border:
                        Border.all(color: Colors.white.withValues(alpha: 0.16)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.chair_alt_rounded,
                          size: 14, color: Color(0xFFE4E5F0)),
                      SizedBox(width: 4),
                      ReText('میز من',
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFE4E5F0)),
                    ],
                  ),
                ),
              ),
            ),
          Positioned(
            right: 18,
            top: 18,
            bottom: 38,
            left: 150,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ReText(
                  studying ? 'داری درس می‌خونی' : 'میزت آماده‌ست',
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: AppColors.onDark,
                  maxLines: 1,
                ),
                const SizedBox(height: 4),
                if (studying)
                  ReText(_clock(_timer.elapsedSeconds),
                      key: const ValueKey('free-study-clock'),
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFFFFC566))
                else
                  const ReText('تسک‌های امروزت منتظرتن.',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFB9BBCB),
                      maxLines: 1),
                const Spacer(),
                Semantics(
                  button: true,
                  label: studying ? 'برگرد سر میز' : 'شروع مطالعه',
                  excludeSemantics: true,
                  child: GestureDetector(
                    key: const ValueKey('free-study-start'),
                    behavior: HitTestBehavior.opaque,
                    onTap: _tap,
                    child: Container(
                      height: 42,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(100),
                        boxShadow: [
                          BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.45),
                              blurRadius: 16,
                              offset: const Offset(0, 6))
                        ],
                      ),
                      child: _starting
                          ? const Center(
                              child: SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2.4,
                                      color: AppColors.onDark)))
                          : Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(
                                  studying
                                      ? Icons.chair_alt_rounded
                                      : Icons.play_arrow_rounded,
                                  color: AppColors.onDark,
                                  size: 20),
                              const SizedBox(width: 6),
                              ReText(studying ? 'برگرد سر میز' : 'شروع مطالعه',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.onDark),
                            ]),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Night buildings with a few warm windows, as from the desk's window.
class _SkylinePainter extends CustomPainter {
  const _SkylinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(7);
    final body = Paint()..color = const Color(0xFF262A4F);
    final lit = Paint()
      ..color = const Color(0xFFFFD27A).withValues(alpha: 0.75);
    final dim = Paint()..color = const Color(0xFF34396A);
    // Stars.
    final star = Paint()..color = Colors.white.withValues(alpha: 0.5);
    for (var i = 0; i < 14; i++) {
      canvas.drawCircle(
          Offset(rnd.nextDouble() * size.width,
              rnd.nextDouble() * size.height * .4),
          rnd.nextDouble() * 1.1 + .4,
          star);
    }
    var x = -6.0;
    while (x < size.width) {
      final w = 34 + rnd.nextDouble() * 30;
      final h = size.height * (.35 + rnd.nextDouble() * .3);
      final top = size.height - 26 - h;
      canvas.drawRRect(
          RRect.fromRectAndCorners(Rect.fromLTWH(x, top, w, h),
              topLeft: const Radius.circular(3),
              topRight: const Radius.circular(3)),
          body);
      for (var wy = top + 8; wy < size.height - 36; wy += 13) {
        for (var wx = x + 6; wx < x + w - 8; wx += 11) {
          canvas.drawRRect(
              RRect.fromRectAndRadius(
                  Rect.fromLTWH(wx, wy, 6, 7), const Radius.circular(1.5)),
              rnd.nextDouble() < .22 ? lit : dim);
        }
      }
      x += w + 4;
    }
  }

  @override
  bool shouldRepaint(_SkylinePainter old) => false;
}

/// «۲۳:۰۵» under an hour, «۱:۰۲:۱۰» past it.
String _clock(int seconds) {
  final h = seconds ~/ 3600, m = (seconds % 3600) ~/ 60, s = seconds % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return convertToPersianNumbers(
      h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}');
}

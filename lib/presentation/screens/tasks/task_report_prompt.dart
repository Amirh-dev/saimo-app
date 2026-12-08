import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simo_learn/core/global/global_data.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/free_study/free_study.dart';
import 'package:simo_learn/features/tags/tag_suggestion_repository.dart';
import 'package:simo_learn/features/onboarding/onboarding_store.dart';
import 'package:simo_learn/presentation/screens/consultants/active_counselor_store.dart';
import 'package:simo_learn/presentation/screens/consultants/counseling_screen.dart';
import 'package:simo_learn/presentation/screens/onboarding/onboarding_widgets.dart';
import 'package:simo_learn/presentation/screens/tasks/weekly/week_plan.dart'
    show taskPlannedMinutes;
import 'package:simo_learn/presentation/screens/tasks/task_mapping.dart';
import 'package:simo_learn/presentation/screens/tasks/task_report_popup.dart';
import 'package:simo_learn/presentation/screens/tasks/task_timer_service.dart';
import 'package:simo_learn/presentation/screens/tasks/tasks_api.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';

/// Asks for a report whenever a timed task runs out, on whatever screen the
/// user is. Lives beside the timer banner, above every route; draws nothing.
/// A free study session that ends asks first what it was. While the app
/// runs, a free session's plan also grows here ([FreeStudyExtender]).
class TaskReportPrompt extends StatefulWidget {
  const TaskReportPrompt({super.key, required this.navigatorKey});

  final GlobalKey<NavigatorState> navigatorKey;

  @override
  State<TaskReportPrompt> createState() => _TaskReportPromptState();
}

class _TaskReportPromptState extends State<TaskReportPrompt> {
  StreamSubscription<Map<String, dynamic>>? _subscription;
  bool _open = false;
  late final FreeStudyExtender _extender = FreeStudyExtender(
    api: () => FreeStudyApi(context.read<GraphQLRepository>()),
  );

  @override
  void initState() {
    super.initState();
    _subscription = TaskTimerService.instance.completions.listen(_ask);
    _extender.attach();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _extender.detach();
    super.dispose();
  }

  Future<void> _ask(Map<String, dynamic> task) async {
    // A report already on screen wins; never stack two.
    if (_open) return;
    final overlayContext = widget.navigatorKey.currentState?.overlay?.context;
    if (overlayContext == null || task['id'] == null) return;

    final repository = context.read<GraphQLRepository>();
    final api = GraphQLTasksApi(repository);
    _open = true;
    try {
      final TaskReport? saved;
      if (task['title'] == kFreeStudyTitle) {
        if (!await _settleFree(overlayContext, FreeStudyApi(repository), task)) {
          return;
        }
        if (!overlayContext.mounted) return;
        final free = FreeStudyApi(repository);
        saved = await showFreeStudyPopup(
          overlayContext,
          studied: Duration(seconds: task['elapsedSeconds'] as int? ?? 0),
          onDetails: (details) async {
            await free.name(task['id'] as String,
                title: details.title, tags: details.tags);
            task['title'] = details.title;
            task['tags'] = details.tags;
          },
          onSubmit: (report) => api.saveReport(task, report),
          suggestTags: TagSuggestionRepository(repository).suggestTags,
          tagCatalog: () => GlobalData.instance.tagCatalog,
        );
      } else {
        saved = await showTaskReportPopup(
          overlayContext,
          initial: task['report'] as TaskReport?,
          onSubmit: (report) => api.saveReport(task, report),
        );
      }
      if (saved != null && overlayContext.mounted) {
        task['report'] = saved;
        showReToast(overlayContext, 'گزارش تسک ثبت شد', ReToastType.success);
      }
      // Reported or skipped, the first finished task is when a new student
      // hears about counselors.
      if (overlayContext.mounted) {
        await _offerCounselorOnce(overlayContext, task);
      }
    } finally {
      _open = false;
    }
  }

  /// A finished free session keeps only what was studied: under a minute it
  /// is removed (false: nothing to ask about), otherwise its plan is cut to
  /// the minutes studied.
  Future<bool> _settleFree(BuildContext overlayContext, FreeStudyApi free,
      Map<String, dynamic> task) async {
    final id = task['id'] as String;
    final elapsed = task['elapsedSeconds'] as int? ?? 0;
    if (elapsed < kFreeStudyMinimum.inSeconds) {
      try {
        await free.delete(id);
      } catch (error) {
        debugPrint('Free study delete failed: $error');
      }
      if (overlayContext.mounted) {
        showReToast(overlayContext, 'کمتر از یک دقیقه بود؛ ثبت نشد.',
            ReToastType.info);
      }
      return false;
    }
    final minutes = freeStudyPlannedMinutes(elapsed);
    task['durationSeconds'] = minutes * 60;
    try {
      await free.setPlannedMinutes(id, minutes);
    } catch (error) {
      // The session still counts; only its plan stays a block long.
      debugPrint('Free study trim failed: $error');
    }
    return true;
  }

  Future<void> _offerCounselorOnce(
      BuildContext overlayContext, Map<String, dynamic> task) async {
    final onboarding = OnboardingStore.instance;
    if (!onboarding.shouldOfferCounselor) return;
    onboarding.markOfferShown();
    // Someone who already has a counselor needs no offer.
    if (ActiveCounselorStore.instance.counselor != null) return;

    final minutes = taskPlannedMinutes(task);
    final seeCounselors = await showFirstTaskDoneSheet(
      overlayContext,
      title: task['title']?.toString() ?? '',
      minutes: minutes > 0 ? minutes : (task['durationM'] as int? ?? 0),
    );
    if (seeCounselors) {
      unawaited(widget.navigatorKey.currentState?.push(
        MaterialPageRoute<void>(builder: (_) => const CounselingScreen()),
      ));
    }
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

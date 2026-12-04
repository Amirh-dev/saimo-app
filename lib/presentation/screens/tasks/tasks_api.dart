import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:simo_learn/data/analytics/analytics_events.dart';
import 'package:simo_learn/data/analytics/app_analytics.dart';
import 'package:simo_learn/features/onboarding/onboarding_store.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/data/notifications/task_reminder_service.dart';
import 'package:simo_learn/presentation/screens/tasks/task_mapping.dart';

/// A failure whose [message] can be shown to the user as is.
class TaskActionException implements Exception {
  const TaskActionException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Why saving a task failed, in words the user can act on. [error] is what
/// was thrown, or the server's own (English) message; anything not
/// recognised gets [fallback].
String taskFailureMessage(Object? error, {required String fallback}) {
  if (error is TaskActionException) return error.message;
  if (error is UnauthorizedException) {
    return 'لطفاً دوباره وارد حسابت شو.';
  }
  final text = (error ?? '').toString();
  final lower = text.toLowerCase();
  const offlineHints = [
    'socketexception',
    'failed host lookup',
    'connection refused',
    'connection closed',
    'connection reset',
    'network is unreachable',
    'clientexception',
    'timed out',
    'timeoutexception',
  ];
  if (error is TimeoutException || offlineHints.any(lower.contains)) {
    return 'اینترنت وصل نیست؛ اتصالت رو چک کن و دوباره امتحان کن.';
  }
  if (lower.contains('blocked tags')) {
    final colon = text.lastIndexOf(':');
    final tag = colon < 0 ? '' : text.substring(colon + 1).trim();
    return tag.isEmpty
        ? 'یکی از تگ‌ها قابل استفاده نیست؛ برش دار و دوباره ثبت کن.'
        : 'تگ «$tag» قابل استفاده نیست؛ برش دار و دوباره ثبت کن.';
  }
  if (lower.contains('failed to process tags')) {
    // The server rejects a tag name too long for it (more than 25 Persian
    // letters, as its length check counts bytes).
    return 'یکی از تگ‌ها ثبت نشد؛ یک اسم کوتاه‌تر براش بنویس و دوباره ثبت کن.';
  }
  if (lower.contains('goal not found')) {
    return 'هدف این تسک پیدا نشد؛ شاید حذف شده باشه.';
  }
  if (lower.contains('weekday')) {
    return 'روزهای تکرار درست انتخاب نشدن؛ دوباره انتخاب کن.';
  }
  if (lower.contains('already has an occurrence')) {
    return 'این تسک تکراری برای اون روز هم برنامه‌ریزی شده.';
  }
  if (lower.contains('duration')) {
    return 'مدت زمان تسک رو انتخاب کن.';
  }
  if (lower.contains('internal server error') ||
      lower.contains('status code: 5') ||
      lower.contains('statuscode: 5')) {
    return 'سرور فعلاً جواب نمی‌ده؛ کمی بعد دوباره امتحان کن.';
  }
  return fallback;
}

/// What the quick-add sheet creates: a task with a title and, optionally, a
/// duration (a timed task), tags and weekly repeat days.
class QuickTaskDraft {
  const QuickTaskDraft({
    required this.title,
    required this.day,
    this.timedMinutes,
    this.tags = const [],
    this.weekdays = const [],
  });

  final String title;
  final Jalali day;
  final int? timedMinutes;
  final List<String> tags;

  /// Recurrence codes («SAT»…) in week order for a weekly task; empty for a
  /// one-day task on [day].
  final List<String> weekdays;

  bool get isTimed => timedMinutes != null;
  bool get isWeekly => weekdays.isNotEmpty;
}

/// Task operations the planning views need, as screen-ready task maps.
abstract class TasksApi {
  /// Tasks dated in `[start, end)`, without canceled occurrences.
  Future<List<Map<String, dynamic>>> fetchSchedule({
    required Jalali start,
    required Jalali end,
  });

  /// Moves the task to [day] at the same time of day. For a recurring task
  /// only this occurrence moves.
  Future<void> moveTask(Map<String, dynamic> task, Jalali day);

  Future<Map<String, dynamic>> createQuickTask(QuickTaskDraft draft);

  /// Marks the task done, or back to do when [done] is false.
  Future<void> setTaskDone(Map<String, dynamic> task, {required bool done});

  /// Saves [report] for a completed task, replacing any earlier one.
  Future<void> saveReport(Map<String, dynamic> task, TaskReport report);
}

class GraphQLTasksApi implements TasksApi {
  GraphQLTasksApi(this._repository);

  final GraphQLRepository _repository;

  TaskReminderService get _reminders => TaskReminderService.instance;

  static const int _schedulePageSize = 500;

  static const String _scheduleQuery = '''
query WeekSchedule(\$input: TaskScheduleInput!) {
  taskSchedule(input: \$input) {
$kTaskFields
  }
}
''';

  static const String _updateMutation = r'''
mutation PlanUpdateTask($id: ID!, $input: UpdateTaskInput!) {
  updateTask(id: $id, input: $input) { id }
}
''';

  static const String _reportMutation = r'''
mutation SaveTaskReport($taskID: ID!, $input: SaveTaskCompletionReportInput!) {
  saveTaskCompletionReport(taskID: $taskID, input: $input) { id }
}
''';

  static const String _createMutation = '''
mutation QuickCreateTask(\$input: CreateTaskInput!) {
  createTask(input: \$input) {
$kTaskFields
  }
}
''';

  @override
  Future<List<Map<String, dynamic>>> fetchSchedule({
    required Jalali start,
    required Jalali end,
  }) async {
    final tasks = <Map<String, dynamic>>[];
    for (var offset = 0;; offset += _schedulePageSize) {
      final data = await _repository.rawRequest(
        query: _scheduleQuery,
        variables: {
          'input': {
            'start': rfc3339Local(start.toDateTime()),
            'end': rfc3339Local(end.toDateTime()),
            'limit': _schedulePageSize,
            'offset': offset,
          },
        },
      );

      final page = (data['taskSchedule'] as List?) ?? const [];
      for (final task in page.whereType<Map<String, dynamic>>()) {
        final id = task['id'] as String?;
        // Safety net: a finished task must never keep a pending reminder.
        if (id != null && task['status'] == 'COMPLETED') {
          unawaited(_reminders.cancel(id));
        }
        if (task['status'] == 'CANCELED') continue;
        tasks.add(plannedTaskFromApi(task));
      }
      if (page.length < _schedulePageSize) return tasks;
    }
  }

  @override
  Future<void> moveTask(Map<String, dynamic> task, Jalali day) async {
    final taskId = _requireId(task);
    final target = _onDay(day, task['dateTime'] as DateTime?);

    // A one-off reminder follows its task; a recurring task's weekly
    // reminder belongs to the recurrence and stays as it is.
    final reminder = task['reminderTime'] as DateTime?;
    final movedReminder = task['recurrenceId'] == null &&
            task['reminder'] == true &&
            reminder != null
        ? _onDay(day, reminder)
        : null;

    try {
      await _updateTask(taskId, {
        'date': rfc3339Local(target),
        if (movedReminder != null) 'reminderTime': rfc3339Local(movedReminder),
      });
    } catch (error) {
      debugPrint('GraphQLTasksApi.moveTask: $error');
      throw TaskActionException(
        error.toString().contains('already has an occurrence')
            ? 'این تسک تکراری برای اون روز هم برنامه‌ریزی شده.'
            : 'جابه‌جایی تسک ناموفق بود. دوباره امتحان کن.',
      );
    }

    AppAnalytics.instance.taskMoved();
    if (movedReminder != null) {
      await _reminders.cancel(taskId);
      await _reminders.scheduleOnce(
        taskId: taskId,
        title: task['title'] as String? ?? '',
        when: movedReminder,
      );
    }
  }

  @override
  Future<void> setTaskDone(Map<String, dynamic> task,
      {required bool done}) async {
    final taskId = _requireId(task);
    try {
      await _updateTask(taskId, {'status': done ? 'COMPLETED' : 'TODO'});
    } catch (error) {
      debugPrint('GraphQLTasksApi.setTaskDone: $error');
      throw TaskActionException(
        done
            ? 'ثبت انجام تسک ناموفق بود. دوباره امتحان کن.'
            : 'برگرداندن تسک ناموفق بود. دوباره امتحان کن.',
      );
    }
    if (done) {
      AppAnalytics.instance
          .taskCompleted(timed: isTimedTask(task), via: 'check');
    } else {
      AppAnalytics.instance.taskReopened();
    }
    if (done) OnboardingStore.instance.markStudied();
    // A finished task must never keep a pending reminder.
    if (done) await _reminders.cancel(taskId);
  }

  @override
  Future<void> saveReport(Map<String, dynamic> task, TaskReport report) async {
    final taskId = _requireId(task);
    try {
      final data = await _repository.rawRequest(
        query: _reportMutation,
        variables: {'taskID': taskId, 'input': report.toInput()},
      );
      if (data['saveTaskCompletionReport'] == null) {
        throw const TaskActionException(
            'saveTaskCompletionReport returned no report');
      }
      AppAnalytics.instance.taskReportSaved();
    } catch (error) {
      debugPrint('GraphQLTasksApi.saveReport: $error');
      throw TaskActionException(taskFailureMessage(
        error,
        fallback: 'ثبت گزارش ناموفق بود. دوباره امتحان کن.',
      ));
    }
  }

  @override
  Future<Map<String, dynamic>> createQuickTask(QuickTaskDraft draft) async {
    final data = await _repository.rawRequest(
      query: _createMutation,
      variables: {
        'input': {
          'title': draft.title,
          'type': draft.isTimed ? 'TIMED' : 'NORMAL',
          // The server takes exactly one of `date` and `recurrence`.
          if (draft.isWeekly)
            'recurrence': {'weekdays': draft.weekdays}
          else
            'date': rfc3339Local(_onDay(draft.day, null)),
          if (draft.isTimed) 'durationM': draft.timedMinutes,
          'hasReminder': false,
          // The server infers the subject from the tags, as with the full form.
          if (draft.tags.isNotEmpty) 'tagNames': draft.tags,
        },
      },
    );

    final created = data['createTask'];
    if (created is! Map<String, dynamic>) {
      throw const TaskActionException('ثبت تسک ناموفق بود؛ دوباره امتحان کن.');
    }
    AppAnalytics.instance.taskCreated(
      timed: draft.isTimed,
      source: 'quick_add',
      weekdays: draft.weekdays.length,
      reminder: false,
      plannedMinutes: draft.timedMinutes,
      tagCount: draft.tags.length,
    );
    OnboardingStore.instance.markPlanned();
    return plannedTaskFromApi(created);
  }

  Future<void> _updateTask(String taskId, Map<String, dynamic> input) async {
    final data = await _repository.rawRequest(
      query: _updateMutation,
      variables: {'id': taskId, 'input': input},
    );
    if (data['updateTask'] == null) {
      throw const TaskActionException('updateTask returned no task');
    }
  }

  String _requireId(Map<String, dynamic> task) {
    final taskId = task['id'] as String?;
    if (taskId == null || taskId.isEmpty) {
      throw const TaskActionException('این تسک پیدا نشد');
    }
    return taskId;
  }

  /// [day] at [time]'s time of day, or at its start without one.
  static DateTime _onDay(Jalali day, DateTime? time) {
    final date = day.toDateTime();
    return DateTime(
        date.year, date.month, date.day, time?.hour ?? 0, time?.minute ?? 0);
  }
}

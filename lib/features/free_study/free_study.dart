import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/presentation/screens/tasks/task_mapping.dart';
import 'package:simo_learn/presentation/screens/tasks/task_timer_service.dart';

/// Free study: the timer starts at once, with no task picked first; when it
/// stops, the student says what it was (a title and its tags).
///
/// Underneath it is an ordinary timed task, so statistics, the study hall and
/// the fish count it with no server change. While it runs it is titled
/// [kFreeStudyTitle]; naming it afterwards gives it the student's title.
///
/// The server stops a timed task at its planned minutes, so the task is
/// planned in blocks of [kFreeStudyBlockMinutes] and grows by a block while
/// the timer runs (see [FreeStudyExtender]), up to [kFreeStudyMaxMinutes]. A
/// timer left running when the app dies thus counts at most one block, as a
/// planned task would. On finishing, the plan is cut to the minutes studied.
const String kFreeStudyTitle = 'مطالعه آزاد';
const int kFreeStudyBlockMinutes = 120;
const int kFreeStudyMaxMinutes = 720;

/// The block grows once less than this is left.
const Duration kFreeStudyExtendWithin = Duration(minutes: 10);

/// Sessions shorter than this are not kept.
const Duration kFreeStudyMinimum = Duration(minutes: 1);

/// Whether [task] is a free study session still going (running or paused).
bool isFreeStudyTask(Map<String, dynamic>? task) {
  if (task == null || task['title'] != kFreeStudyTitle) return false;
  final status = task['status'];
  if (status == 'done' || status == 'COMPLETED') return false;
  return task['type'] == null || task['type'] == 'TIMED';
}

/// A finished free session nobody named: still «مطالعه آزاد», so the task
/// list cannot say what was studied. The list marks it to be named.
bool isUnnamedFreeStudy(Map<String, dynamic>? task) {
  if (task == null || task['title'] != kFreeStudyTitle) return false;
  final status = task['status'];
  if (status != 'done' && status != 'COMPLETED') return false;
  return task['type'] == null || task['type'] == 'TIMED';
}

/// The minutes a finished session is planned at: what was studied, rounded
/// up, at least one.
int freeStudyPlannedMinutes(int elapsedSeconds) =>
    math.max(1, (elapsedSeconds / 60).ceil());

/// The server calls free study makes. Everything goes through `createTask`,
/// `updateTask` and `deleteTask`, which every server already has.
class FreeStudyApi {
  FreeStudyApi(this._repository);

  final GraphQLRepository _repository;

  static const String _create = '''
mutation FreeStudyCreate(\$input: CreateTaskInput!) {
  createTask(input: \$input) {
$kTaskFields
  }
}
''';

  static const String _update = r'''
mutation FreeStudyUpdate($id: ID!, $input: UpdateTaskInput!) {
  updateTask(id: $id, input: $input) { id }
}
''';

  static const String _delete = r'''
mutation FreeStudyDelete($id: ID!) {
  deleteTask(id: $id)
}
''';

  /// A new free study task for now, as the screens map tasks. [minutes] and
  /// [title] come from the desk, where the student sets a length (and maybe
  /// says what it is); the home's one-tap start uses the open block.
  Future<Map<String, dynamic>> create({DateTime? now, int minutes = kFreeStudyBlockMinutes, String? title}) async {
    final data = await _repository.rawRequest(query: _create, variables: {
      'input': {
        'title': (title == null || title.trim().isEmpty) ? kFreeStudyTitle : title.trim(),
        'type': 'TIMED',
        // Now, so it sits where it happened in the day's list.
        'date': rfc3339Local(now ?? DateTime.now()),
        'durationM': minutes,
        'hasReminder': false,
      },
    });
    final created = data['createTask'];
    if (created is! Map<String, dynamic>) {
      throw StateError('createTask returned no task');
    }
    return plannedTaskFromApi(created);
  }

  Future<void> setPlannedMinutes(String id, int minutes) =>
      _updateTask(id, {'durationM': minutes});

  /// Gives a finished session the student's [title] and [tags].
  Future<void> name(String id,
          {required String title, required List<String> tags}) =>
      _updateTask(id, {'title': title, 'tagNames': tags});

  Future<void> delete(String id) async {
    await _repository.rawRequest(query: _delete, variables: {'id': id});
  }

  Future<void> _updateTask(String id, Map<String, dynamic> input) async {
    final data = await _repository.rawRequest(
      query: _update,
      variables: {'id': id, 'input': input},
    );
    if (data['updateTask'] == null) {
      throw StateError('updateTask returned no task');
    }
  }
}

/// Grows a running free study session's plan by a block before it runs out,
/// so the server keeps counting. Listens to the app's timer for as long as
/// the app runs; [attach] once.
class FreeStudyExtender {
  FreeStudyExtender({TaskTimerService? timer, required this.api})
      : _timer = timer ?? TaskTimerService.instance;

  final TaskTimerService _timer;
  final FreeStudyApi Function() api;
  bool _extending = false;
  bool _attached = false;

  /// After a failed try, when to try again.
  DateTime? _retryAt;

  void attach() {
    if (_attached) return;
    _attached = true;
    unawaited(TimedFreeStudy.instance.load());
    _timer.addListener(_check);
  }

  void detach() {
    if (!_attached) return;
    _attached = false;
    _timer.removeListener(_check);
  }

  void _check() {
    if (_extending || !_timer.isRunning) return;
    final retryAt = _retryAt;
    if (retryAt != null && DateTime.now().isBefore(retryAt)) return;
    final task = _timer.taskData;
    final id = _timer.activeTaskId;
    if (id == null || !isFreeStudyTask(task)) return;
    // A length the student chose ends there; only open sessions grow.
    if (TimedFreeStudy.instance.contains(id)) return;
    if (_timer.remainingSeconds > kFreeStudyExtendWithin.inSeconds) return;
    final minutes = _timer.totalSeconds ~/ 60;
    if (minutes >= kFreeStudyMaxMinutes) return;
    unawaited(_extend(id, task!,
        math.min(kFreeStudyMaxMinutes, minutes + kFreeStudyBlockMinutes)));
  }

  Future<void> _extend(String id, Map<String, dynamic> task, int minutes) async {
    _extending = true;
    try {
      await api().setPlannedMinutes(id, minutes);
      _retryAt = null;
      if (_timer.activeTaskId == id) {
        _timer.extendTotal(minutes * 60);
        task['durationSeconds'] = minutes * 60;
      }
    } catch (error) {
      // The block's end is still minutes away: try again shortly.
      _retryAt = DateTime.now().add(const Duration(seconds: 30));
      debugPrint('FreeStudyExtender: $error');
    } finally {
      _extending = false;
    }
  }
}

/// The longest free session the desk lets a student set.
const int kFreeStudyMaxChosenMinutes = 120;

/// Unnamed free sessions started at the desk with a length the student
/// chose: they count down and end there instead of growing in blocks. The
/// server cannot tell them apart from open sessions, so this phone keeps
/// their IDs.
class TimedFreeStudy {
  TimedFreeStudy._();

  static final TimedFreeStudy instance = TimedFreeStudy._();
  static const _key = 'free_study_timed';
  static const _keep = 40;

  final List<String> _ids = [];
  bool _loaded = false;

  bool contains(Object? id) => id is String && _ids.contains(id);

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final id in prefs.getStringList(_key) ?? const <String>[]) {
        if (!_ids.contains(id)) _ids.add(id);
      }
    } catch (_) {}
  }

  Future<void> add(String id) async {
    if (_ids.contains(id)) return;
    _ids.add(id);
    if (_ids.length > _keep) _ids.removeRange(0, _ids.length - _keep);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, List.of(_ids));
    } catch (_) {}
  }

  @visibleForTesting
  void debugReset() {
    _ids.clear();
    _loaded = false;
  }
}

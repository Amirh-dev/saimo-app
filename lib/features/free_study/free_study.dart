import 'package:simo_learn/features/task_kind/task_kind.dart';
import 'dart:math' as math;

import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/presentation/screens/tasks/task_mapping.dart';

/// Free study: the timer starts at once, with no task picked first; when it
/// stops, the student says what it was (a title and its tags).
///
/// Underneath it is an ordinary timed task, so statistics, the study hall and
/// the fish count it with no server change. While it runs it is titled
/// [kFreeStudyTitle]; naming it afterwards gives it the student's title.
///
/// Free study has no topic, but it has a length: the student picks the
/// minutes before it starts, and the timer ends there like any task. It never
/// grows. Ending early cuts the plan to the minutes studied.
const String kFreeStudyTitle = 'مطالعه آزاد';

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

  /// A new free study task for now, [minutes] long, as the screens map tasks.
  Future<Map<String, dynamic>> create(
      {DateTime? now,
      required int minutes,
      String? title,
      List<TaskKind> kinds = const [TaskKind.study]}) async {
    final data = await _repository.rawRequest(query: _create, variables: {
      'input': {
        'title': (title == null || title.trim().isEmpty) ? kFreeStudyTitle : title.trim(),
        'type': 'TIMED',
        // Now, so it sits where it happened in the day's list.
        'date': rfc3339Local(now ?? DateTime.now()),
        'durationM': minutes,
        'hasReminder': false,
        // What kind of work it is; the subject is named afterwards.
        'tagNames': [for (final kind in kinds) kind.tag],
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

/// The longest free session a student can set.
const int kFreeStudyMaxChosenMinutes = 120;

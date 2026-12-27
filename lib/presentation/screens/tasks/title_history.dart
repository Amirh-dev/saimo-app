import 'package:flutter/foundation.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/free_study/free_study.dart';
import 'package:simo_learn/presentation/screens/tasks/task_mapping.dart';
import 'package:simo_learn/presentation/screens/tasks/tasks_api.dart';
import 'package:simo_learn/utils/helpers.dart';

/// A title the student has used before, with what they last chose for it.
class PastTask {
  const PastTask({required this.title, this.minutes, this.tags = const []});

  final String title;

  /// Null for a checklist.
  final int? minutes;
  final List<String> tags;
}

/// The student's own past titles, to finish the one being typed.
class TitleHistory {
  TitleHistory(this._repository);

  final GraphQLRepository _repository;

  /// How far back, and ahead (a week planned already), titles are read. The
  /// server takes 84 days at most.
  static const int _daysBack = 60;
  static const int _daysAhead = 14;
  static const int _pageSize = 500;

  /// Shorter than this, almost anything matches.
  static const int _minTyped = 2;

  static final RegExp _latin = RegExp('[A-Za-z]');

  static const String _query = r'''
query TaskTitleHistory($input: TaskScheduleInput!) {
  taskSchedule(input: $input) { title type durationM tags { name moderationStatus } }
}
''';

  /// By [_fold]ed title; the one used last is last.
  final Map<String, ({PastTask task, int uses})> _past = {};
  Future<void>? _loading;
  bool _loaded = false;

  /// Reads the past once; a failure is quiet and tried again next time.
  Future<void> load() {
    if (_loaded) return Future.value();
    return _loading ??= _load().whenComplete(() => _loading = null);
  }

  Future<void> _load() async {
    try {
      final now = Jalali.now();
      final today = Jalali(now.year, now.month, now.day);
      final rows = <Map<String, dynamic>>[];
      for (var offset = 0;; offset += _pageSize) {
        final data = await _repository.rawRequest(query: _query, variables: {
          'input': {
            'start': rfc3339Local(today.addDays(-_daysBack).toDateTime()),
            'end': rfc3339Local(today.addDays(_daysAhead).toDateTime()),
            'limit': _pageSize,
            'offset': offset,
          },
        });
        final page = (data['taskSchedule'] as List?) ?? const [];
        rows.addAll(page.whereType<Map<String, dynamic>>());
        if (page.length < _pageSize) break;
      }
      // Tasks added while this ran are newer: put them back on top.
      final added = _past.values.map((entry) => entry.task).toList();
      _past.clear();
      for (final row in rows) {
        final tags = row['tags'];
        _note(PastTask(
          title: row['title'] as String? ?? '',
          minutes: row['type'] == 'TIMED' ? row['durationM'] as int? : null,
          tags: [
            if (tags is List)
              for (final tag in tags.whereType<Map>())
                // A blocked tag can no longer be saved.
                if (tag['name'] is String &&
                    tag['moderationStatus'] != 'BLOCKED')
                  tag['name'] as String,
          ],
        ));
      }
      added.forEach(_note);
      _loaded = true;
    } catch (error) {
      debugPrint('Title history failed: $error');
    }
  }

  void add(QuickTaskDraft draft) => _note(PastTask(
      title: draft.title, minutes: draft.timedMinutes, tags: draft.tags));

  void _note(PastTask task) {
    final title = task.title.trim();
    if (title.isEmpty ||
        title == kFreeStudyTitle ||
        // The rest of a mixed-direction title would not sit after the typed
        // part in the field.
        title.contains(_latin)) {
      return;
    }
    final key = _fold(title);
    // Removed first, so it goes to the end: the latest use.
    final uses = (_past.remove(key)?.uses ?? 0) + 1;
    _past[key] = (
      task: PastTask(title: title, minutes: task.minutes, tags: task.tags),
      uses: uses,
    );
  }

  /// The past task whose title goes on from [typed]: the most used, the
  /// latest among equals. Null when none does.
  PastTask? complete(String typed) {
    final start = _fold(typed.trimLeft());
    if (start.trim().length < _minTyped) return null;
    ({PastTask task, int uses})? best;
    for (final entry in _past.entries) {
      if (entry.key.length <= start.length || !entry.key.startsWith(start)) {
        continue;
      }
      if (best == null || entry.value.uses >= best.uses) best = entry.value;
    }
    return best?.task;
  }

  /// The letters keyboards write differently made one, character for
  /// character, so a folded title cuts at the same place as the real one.
  static String _fold(String text) => convertToPersianNumbers(text)
      .replaceAll('ي', 'ی')
      .replaceAll('ك', 'ک')
      .replaceAll('\u200c', ' ')
      .toLowerCase();
}

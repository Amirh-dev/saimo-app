import 'package:simo_learn/data/graphql/graphql_repository.dart';

/// One day of the weekly report.
class ReportDay {
  const ReportDay({
    required this.start,
    required this.studySeconds,
    required this.taskCount,
    required this.completedTasks,
    required this.totalQuestions,
    required this.correctAnswers,
    this.rating,
  });

  final DateTime start;
  final int studySeconds;
  final int taskCount;
  final int completedTasks;
  final int totalQuestions;
  final int correctAnswers;
  final double? rating;

  factory ReportDay.fromJson(Map<String, dynamic> j) => ReportDay(
        start: DateTime.parse(j['start'] as String).toLocal(),
        studySeconds: (j['studySeconds'] as num).toInt(),
        taskCount: (j['taskCount'] as num).toInt(),
        completedTasks: (j['completedTasks'] as num).toInt(),
        totalQuestions: (j['totalQuestions'] as num).toInt(),
        correctAnswers: (j['correctAnswers'] as num).toInt(),
        rating: (j['averagePerformanceRating'] as num?)?.toDouble(),
      );
}

/// One subject (a root tag) of the weekly report.
class ReportSubject {
  const ReportSubject({
    required this.name,
    required this.misc,
    required this.studySeconds,
    required this.totalQuestions,
    required this.correctAnswers,
    this.rating,
  });

  final String name;

  /// «متفرقه»: tasks without a tag.
  final bool misc;
  final int studySeconds;
  final int totalQuestions;
  final int correctAnswers;
  final double? rating;

  /// Whole percent of right answers, or null without tests.
  int? get accuracy => totalQuestions > 0 ? (correctAnswers * 100 / totalQuestions).round() : null;

  factory ReportSubject.fromJson(Map<String, dynamic> j) => ReportSubject(
        name: j['tagName'] as String,
        misc: j['isMiscellaneous'] == true,
        studySeconds: (j['studySeconds'] as num).toInt(),
        totalQuestions: (j['totalQuestions'] as num).toInt(),
        correctAnswers: (j['correctAnswers'] as num).toInt(),
        rating: (j['averagePerformanceRating'] as num?)?.toDouble(),
      );
}

/// The premium weekly report: a Saturday-to-Friday week of the student.
class WeeklyReport {
  const WeeklyReport({
    required this.start,
    required this.fullName,
    required this.studySeconds,
    required this.previousStudySeconds,
    required this.plannedSeconds,
    required this.days,
    required this.subjects,
    required this.weeks,
    required this.hourMinutes,
    this.major,
  });

  final DateTime start;
  final String fullName;

  /// The server's major value (SCIENCE…), or null.
  final String? major;
  final int studySeconds;
  final int previousStudySeconds;
  final int plannedSeconds;
  final List<ReportDay> days;

  /// Busiest first, «متفرقه» last.
  final List<ReportSubject> subjects;

  /// The last four weeks' study, this one last: (week start, seconds).
  final List<(DateTime, int)> weeks;

  /// Minutes in each hour, 24 per day, the seven days in order.
  final List<int> hourMinutes;

  int get totalQuestions => days.fold(0, (a, d) => a + d.totalQuestions);
  int get correctAnswers => days.fold(0, (a, d) => a + d.correctAnswers);
  int get taskCount => days.fold(0, (a, d) => a + d.taskCount);
  int get completedTasks => days.fold(0, (a, d) => a + d.completedTasks);
  int get activeDays => days.where((d) => d.studySeconds > 0).length;
  bool get empty => studySeconds == 0 && taskCount == 0;

  /// The average self-rating of the week's reports, or null.
  double? get rating {
    final rated = [for (final d in days) if (d.rating != null) d.rating!];
    return rated.isEmpty ? null : rated.reduce((a, b) => a + b) / rated.length;
  }

  /// Minutes of day [day] in [hour] (0-23).
  int minutesAt(int day, int hour) {
    final i = day * 24 + hour;
    return i < hourMinutes.length ? hourMinutes[i] : 0;
  }

  factory WeeklyReport.fromJson(Map<String, dynamic> j) {
    final subjects = [
      for (final s in j['subjects'] as List) ReportSubject.fromJson(s as Map<String, dynamic>),
    ].where((s) => s.studySeconds > 0 || s.totalQuestions > 0).toList()
      ..sort((a, b) => a.misc != b.misc ? (a.misc ? 1 : -1) : b.studySeconds.compareTo(a.studySeconds));
    return WeeklyReport(
      start: DateTime.parse(j['start'] as String).toLocal(),
      fullName: (j['fullName'] as String?)?.trim() ?? '',
      major: j['major'] as String?,
      studySeconds: (j['studySeconds'] as num).toInt(),
      previousStudySeconds: (j['previousStudySeconds'] as num).toInt(),
      plannedSeconds: (j['plannedSeconds'] as num).toInt(),
      days: [for (final d in j['days'] as List) ReportDay.fromJson(d as Map<String, dynamic>)],
      subjects: subjects,
      weeks: [
        for (final w in j['weeks'] as List)
          (DateTime.parse((w as Map<String, dynamic>)['start'] as String).toLocal(), (w['studySeconds'] as num).toInt()),
      ],
      hourMinutes: [for (final m in j['hourMinutes'] as List) (m as num).toInt()],
    );
  }
}

/// Saturday 00:00 (device time) of the week holding [day].
DateTime weekStartOf(DateTime day) {
  final d = DateTime(day.year, day.month, day.day);
  // DateTime.saturday is 6; a Jalali week starts on Saturday.
  return DateTime(d.year, d.month, d.day - (d.weekday - DateTime.saturday) % 7);
}

class WeeklyReportRepository {
  WeeklyReportRepository(this._graphql);

  final GraphQLRepository _graphql;

  static const _query = r'''
query WeeklyReport($start: Time!) {
  weeklyReport(start: $start) {
    start fullName major studySeconds previousStudySeconds plannedSeconds hourMinutes
    days { start studySeconds taskCount completedTasks totalQuestions correctAnswers averagePerformanceRating }
    subjects { tagName isMiscellaneous studySeconds totalQuestions correctAnswers averagePerformanceRating }
    weeks { start studySeconds }
  }
}
''';

  /// The week from [start] (a Saturday 00:00). Throws without premium.
  Future<WeeklyReport> load(DateTime start) async {
    final data = await _graphql.rawRequest(
      query: _query,
      variables: {'start': start.toUtc().toIso8601String()},
    );
    return WeeklyReport.fromJson(data['weeklyReport'] as Map<String, dynamic>);
  }
}

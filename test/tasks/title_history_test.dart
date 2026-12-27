import 'package:flutter_test/flutter_test.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/presentation/screens/tasks/tasks_api.dart';
import 'package:simo_learn/presentation/screens/tasks/title_history.dart';

class _Repository implements GraphQLRepository {
  _Repository(this.rows, {this.fail = false});
  final List<Map<String, dynamic>> rows;
  bool fail;
  int calls = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName != #rawRequest) {
      return super.noSuchMethod(invocation);
    }
    calls++;
    return fail
        ? Future<Map<String, dynamic>>.error('offline')
        : Future<Map<String, dynamic>>.value({'taskSchedule': rows});
  }
}

Map<String, dynamic> _row(String title,
        {int? minutes = 45, List<Map<String, dynamic>> tags = const []}) =>
    {
      'title': title,
      'type': minutes == null ? 'CHECKLIST' : 'TIMED',
      'durationM': minutes,
      'tags': tags,
    };

void main() {
  test('the most used title wins, the latest among equals', () async {
    final history = TitleHistory(_Repository([
      _row('مرور زیست'),
      _row('مرور مشتق', minutes: 30),
      _row('مرور مشتق', minutes: 60),
      _row('مرور فیزیک'),
      _row('تست شیمی'),
      _row('تست ریاضی', minutes: null),
    ]));
    await history.load();
    expect(history.complete('مرور')?.title, 'مرور مشتق');
    expect(history.complete('مرور')?.minutes, 60);
    expect(history.complete('مرور ف')?.title, 'مرور فیزیک');
    expect(history.complete('تست')?.title, 'تست ریاضی');
    expect(history.complete('تست')?.minutes, isNull);
  });

  test('says nothing for one letter, a whole title or no match', () async {
    final history = TitleHistory(_Repository([_row('مرور مشتق')]));
    await history.load();
    expect(history.complete('م'), isNull);
    expect(history.complete('م '), isNull);
    expect(history.complete('مرور مشتق'), isNull);
    expect(history.complete('مشتق'), isNull);
  });

  test('keyboard variants match; free study and Latin titles stay out',
      () async {
    final history = TitleHistory(_Repository([
      _row('مطالعه آزاد'),
      _row('زیست‌شناسی فصل 2'),
      _row('لغت English'),
    ]));
    await history.load();
    expect(history.complete('زيست شناسی')?.title, 'زیست‌شناسی فصل 2');
    expect(history.complete('زیست شناسی فصل ۲'), isNull);
    expect(history.complete('مطالعه'), isNull);
    expect(history.complete('لغت'), isNull);
  });

  test('blocked tags are not brought back', () async {
    final history = TitleHistory(_Repository([
      _row('مرور مشتق', tags: [
        {'name': 'حسابان', 'moderationStatus': 'APPROVED'},
        {'name': 'بد', 'moderationStatus': 'BLOCKED'},
      ]),
    ]));
    await history.load();
    expect(history.complete('مرور')?.tags, ['حسابان']);
  });

  test('a new task counts at once; a failed load is tried again', () async {
    final repository = _Repository([_row('مرور زیست')], fail: true);
    final history = TitleHistory(repository);
    await history.load();
    history.add(QuickTaskDraft(
        title: 'مرور عربی', timedMinutes: 25, day: Jalali(1405, 10, 6)));
    expect(history.complete('مرور')?.title, 'مرور عربی');
    repository.fail = false;
    await history.load();
    await history.load();
    expect(repository.calls, 2);
    expect(history.complete('مرور')?.title, 'مرور عربی');
    expect(history.complete('مرور ز')?.title, 'مرور زیست');
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/presentation/screens/dashboard/leftover_strip.dart';
import 'package:simo_learn/presentation/screens/tasks/tasks_api.dart';
import 'package:simo_learn/presentation/widgets/notice_card.dart';

import '../tasks/support/app_fonts.dart';
import '../tasks/support/task_fixtures.dart';

final Jalali _now = Jalali.now();
final Jalali _today = Jalali(_now.year, _now.month, _now.day);
final Jalali _yesterday = _today.addDays(-1);

Finder _key(String value) => find.byKey(ValueKey(value));

Future<void> _pump(WidgetTester tester, FakeTasksApi api,
    {DateTime? at, double width = 390}) async {
  tester.view
    ..physicalSize = Size(width, 400)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(children: [
          LeftoverStrip(api: api, refreshedAt: at ?? DateTime(2026, 1, 1)),
        ]),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

/// Lets the toast finish.
Future<void> _finish(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 10));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('only never-started tasks of yesterday that today has no copy of', () {
    final left = leftoversOf([
      buildTask(_yesterday, id: 'open', timedMinutes: 45),
      buildTask(_yesterday, id: 'done', timedMinutes: 45, done: true),
      buildTask(_yesterday, id: 'begun', timedMinutes: 45, elapsedMinutes: 5),
      buildTask(_yesterday, id: 'free', title: 'مطالعه آزاد', timedMinutes: 45),
      buildTask(_yesterday, id: 'daily', recurrenceId: 'r1'),
      buildTask(_yesterday, id: 'weekly', recurrenceId: 'r2'),
      buildTask(_today, id: 'daily-today', recurrenceId: 'r1'),
      buildTask(_today, id: 'today', timedMinutes: 45),
      buildTask(_today.addDays(-2), id: 'older', timedMinutes: 45),
    ], _today);
    expect(left.map((task) => task['id']), ['open', 'weekly']);
  });

  testWidgets('brings them all to today and goes away', (tester) async {
    final api = FakeTasksApi(schedule: [
      buildTask(_yesterday, id: 'a', timedMinutes: 45),
      buildTask(_yesterday, id: 'b', timedMinutes: 30),
    ]);
    await _pump(tester, api);
    expect(find.text('۲ تسک از دیروز مونده'), findsOneWidget);
    expect(find.text('۱ ساعت و ۱۵ دقیقه'), findsOneWidget);
    expect(ymd(api.scheduleRequests.single.start), ymd(_yesterday));

    await tester.tap(_key('home-leftovers-bring'));
    await tester.pumpAndSettle();
    expect(api.moves.map((move) => move.$1), ['a', 'b']);
    expect(ymd(api.moves.first.$2), ymd(_today));
    expect(_key('home-leftovers'), findsNothing);
    await _finish(tester);
  });

  testWidgets('a single task is named, on a small phone too', (tester) async {
    await _pump(
        tester,
        FakeTasksApi(schedule: [
          buildTask(_yesterday,
              title: 'حل تست‌های حرکت‌شناسی فصل اول', timedMinutes: 45),
        ]),
        width: 320);
    expect(
        find.text('حل تست‌های حرکت‌شناسی فصل اول، ۴۵ دقیقه'), findsOneWidget);
  });

  testWidgets('what could not move stays', (tester) async {
    final api =
        FakeTasksApi(schedule: [buildTask(_yesterday, timedMinutes: 45)])
          ..moveError = const TaskActionException('نشد');
    await _pump(tester, api);
    await tester.tap(_key('home-leftovers-bring'));
    // The toast counts down, so settling would outlast it.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(_key('home-leftovers'), findsOneWidget);
    expect(tester.widget<NoticeCard>(find.byType(NoticeCard)).title, 'نشد');
    await _finish(tester);
  });

  testWidgets('closed, it stays away for the day', (tester) async {
    final api =
        FakeTasksApi(schedule: [buildTask(_yesterday, timedMinutes: 45)]);
    await _pump(tester, api);
    await tester.tap(_key('home-leftovers-close'));
    await tester.pumpAndSettle();
    expect(_key('home-leftovers'), findsNothing);
    await _pump(tester, api, at: DateTime(2026, 1, 2));
    expect(_key('home-leftovers'), findsNothing);
  });

  testWidgets('nothing left over takes no room', (tester) async {
    await _pump(tester, FakeTasksApi());
    expect(tester.getSize(find.byType(LeftoverStrip)).height, 0);
  });
}

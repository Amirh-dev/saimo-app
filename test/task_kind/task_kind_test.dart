import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/task_kind/task_kind.dart';
import 'package:simo_learn/presentation/screens/study_hall/desk_free_sheet.dart';
import 'package:simo_learn/presentation/screens/tasks/tag_selection.dart';
import 'package:simo_learn/presentation/screens/tasks/task_mapping.dart';
import 'package:simo_learn/presentation/screens/tasks/task_report_popup.dart';
import 'package:simo_learn/presentation/screens/tasks/tasks_api.dart';
import 'package:simo_learn/presentation/screens/tasks/weekly/plan_sheets.dart';

import '../tasks/support/app_fonts.dart';
import '../tasks/support/task_fixtures.dart';

Finder _key(String value) => find.byKey(ValueKey(value));

const _test = 'آزمون / تست';

/// The server's activity tags, as parentTags sends them (Dec 2026).
const _catalog = (
  names: [_test, 'مطالعه', 'مرور', 'جمع بندی', 'فیزیک', 'فیزیک دهم'],
  aliases: {
    _test: ['تست زنی', 'تست', 'آزمون آزمایشی', 'آزمون'],
    'مطالعه': ['خواندن'],
  },
  children: {
    'فیزیک': ['فیزیک دهم'],
  },
);

bool _isOn(WidgetTester tester, String key) => tester
    .getSemantics(_key(key))
    .flagsCollection
    .isSelected
    .toBoolOrNull() ?? false;

Future<void> _open(WidgetTester tester, Future<void> Function(BuildContext) open) async {
  await tester.binding.setSurfaceSize(const Size(390, 1000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(onPressed: () => open(context), child: const Text('open')),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  group('kinds from tags', () {
    test('only the three activity tags are kinds; none is study', () {
      expect(kindsOfTags(['فیزیک دهم']), [TaskKind.study]);
      expect(kindsOfTags(['مرور', 'فیزیک']), [TaskKind.review]);
      expect(kindsOfTags([_test, 'مطالعه']), [TaskKind.study, TaskKind.test]);
      // Other activity tags stay ordinary tags.
      expect(kindsOfTags(['جمع بندی', 'تحلیل آزمون', 'کلاس']), [TaskKind.study]);
      expect(isKindTag('جمع بندی'), isFalse);
    });

    test('every saved task gets a kind tag', () {
      expect(withKindTag(['فیزیک']), ['فیزیک', 'مطالعه']);
      expect(withKindTag(['فیزیک', 'مرور']), ['فیزیک', 'مرور']);
      expect(withoutKindTags(['فیزیک', _test]), ['فیزیک']);
    });

    test('test tasks are known from either form of tags', () {
      expect(isTestTask([_test]), isTrue);
      expect(
          isTestTask([
            {'name': _test, 'moderationStatus': 'APPROVED'},
          ]),
          isTrue);
      expect(isTestTask(['مطالعه']), isFalse);
      expect(isTestTask(null), isFalse);
    });

    test('naming a session keeps the kind it was started as', () {
      expect(namedSessionTags(['فیزیک دهم', 'مطالعه'], [_test]), ['فیزیک دهم', _test]);
      expect(namedSessionTags(['فیزیک دهم'], const []), ['فیزیک دهم', 'مطالعه']);
    });

    test('the list shows the kind and keeps it out of the subject', () {
      final task = taskFromApi({
        'id': 't',
        'title': 'تست',
        'type': 'TIMED',
        'date': '2026-12-10T08:00:00Z',
        'status': 'TODO',
        'tags': [
          {'name': _test, 'moderationStatus': 'APPROVED', 'parent': null},
          {
            'name': 'فیزیک دهم',
            'moderationStatus': 'APPROVED',
            'parent': {'name': 'فیزیک'},
          },
        ],
      });
      expect(task['kinds'], [TaskKind.test]);
      expect(task['subtitle'], 'فیزیک دهم');
      expect(task['subject'], 'فیزیک');
      expect(kindsText([TaskKind.study, TaskKind.test]), 'مطالعه و تست');
      expect(kindsText(TaskKind.values), 'مطالعه، تست و مرور');
    });
  });

  group('TagSelection kinds', () {
    test('a title naming the test tag turns test on', () async {
      final selection = TagSelection(
        suggest: (_) async => [_test, 'فیزیک دهم'],
        readCatalog: () => _catalog,
        initialTitle: 'تست فیزیک دهم',
      )..suggestNow();
      await Future<void>.delayed(Duration.zero);
      expect(selection.kinds, [TaskKind.test]);
      expect(selection.selectedWithKind, contains('فیزیک دهم'));
      expect(selection.selectedWithKind, isNot(contains('مطالعه')));
    });

    test('kinds turn on and off; the last stays on', () {
      final selection = TagSelection(readCatalog: () => _catalog);
      expect(selection.kinds, [TaskKind.study]);
      // The default study gives way to the first pick.
      selection.toggleKind(TaskKind.test);
      expect(selection.kinds, [TaskKind.test]);
      selection.toggleKind(TaskKind.study);
      expect(selection.kinds, [TaskKind.study, TaskKind.test]);
      selection.toggleKind(TaskKind.test);
      expect(selection.kinds, [TaskKind.study]);
      selection.toggleKind(TaskKind.study);
      expect(selection.kinds, [TaskKind.study]);
      expect(selection.selectedWithKind, ['مطالعه']);
    });

    test('typing a tag never offers a kind tag', () {
      final selection = TagSelection(readCatalog: () => _catalog);
      expect(selection.matches('تست'), isEmpty);
      expect(selection.matches('خواندن'), isEmpty);
      expect(selection.matches('فیز'), ['فیزیک', 'فیزیک دهم']);
    });
  });

  testWidgets('quick add: the kind row, not a chip, shows the test tag', (tester) async {
    final drafts = <QuickTaskDraft>[];
    await _open(
      tester,
      (context) => showQuickAddSheet(
        context,
        initialDay: testToday,
        today: testToday,
        suggestTags: (_) async => [_test, 'فیزیک دهم'],
        tagCatalog: () => _catalog,
        onSubmit: (draft) async {
          drafts.add(draft);
          return null;
        },
        onMoreOptions: (_) {},
      ),
    );
    expect(_isOn(tester, 'quick-add-kind-study'), isTrue);

    await tester.enterText(_key('quick-add-title'), 'تست فیزیک دهم');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(_key('quick-add-tag-$_test'), findsNothing);
    expect(_key('quick-add-tag-فیزیک دهم'), findsOneWidget);
    expect(_isOn(tester, 'quick-add-kind-test'), isTrue);
    expect(_isOn(tester, 'quick-add-kind-study'), isFalse);

    await tester.ensureVisible(_key('quick-add-kind-review'));
    await tester.pumpAndSettle();
    await tester.tap(_key('quick-add-kind-review'));
    await tester.pumpAndSettle();
    await tester.tap(_key('quick-add-submit'));
    await tester.pumpAndSettle();

    expect(drafts.single.tags, ['فیزیک دهم', _test, 'مرور']);
  });

  testWidgets('report: a test task asks the counts straight away', (tester) async {
    final saved = <TaskReport>[];
    await _open(
      tester,
      (context) => showTaskReportPopup(context, testTask: true, onSubmit: (r) async => saved.add(r)),
    );
    expect(_key('task-report-test-header'), findsOneWidget);
    expect(find.text('تست زدم'), findsNothing);
    expect(_key('task-report-total'), findsOneWidget);

    await tester.tap(find.text('۴').first);
    await tester.enterText(find.descendant(of: _key('task-report-total'), matching: find.byType(EditableText)), '30');
    await tester.enterText(find.descendant(of: _key('task-report-correct'), matching: find.byType(EditableText)), '19');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('ثبت گزارش'));
    await tester.tap(find.text('ثبت گزارش'));
    await tester.pumpAndSettle();

    expect(saved.single.totalQuestions, 30);
    expect(saved.single.correctAnswers, 19);
  });

  testWidgets('report: a test task may leave the counts empty', (tester) async {
    final saved = <TaskReport>[];
    await _open(
      tester,
      (context) => showTaskReportPopup(context, testTask: true, onSubmit: (r) async => saved.add(r)),
    );
    await tester.tap(find.text('۳').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('ثبت گزارش'));
    await tester.tap(find.text('ثبت گزارش'));
    await tester.pumpAndSettle();

    expect(saved.single.rating, 3);
    expect(saved.single.tookTest, isFalse);
  });

  testWidgets('free study sheet: picks kinds and remembers them', (tester) async {
    SharedPreferences.setMockInitialValues({});
    FreeStudyChoice? choice;
    await _open(tester, (context) async => choice = await showDeskFreeSheet(context));

    expect(_isOn(tester, 'desk-free-kind-study'), isTrue);
    await tester.tap(_key('desk-free-kind-test'));
    await tester.ensureVisible(_key('desk-free-minutes-60'));
    await tester.pumpAndSettle();
    await tester.tap(_key('desk-free-minutes-60'));
    await tester.pumpAndSettle();
    // The default study gives way to the first pick.
    expect(find.text('شروع ۶۰ دقیقه تست'), findsOneWidget);
    await tester.tap(_key('desk-free-kind-study'));
    await tester.pumpAndSettle();
    expect(find.text('شروع ۶۰ دقیقه مطالعه و تست'), findsOneWidget);
    await tester.tap(_key('desk-free-kind-study'));
    await tester.pumpAndSettle();
    expect(find.text('شروع ۶۰ دقیقه تست'), findsOneWidget);
    await tester.tap(_key('desk-free-start'));
    await tester.pumpAndSettle();
    expect(choice?.minutes, 60);
    expect(choice?.kinds, [TaskKind.test]);

    // The next time it starts from that choice.
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(_isOn(tester, 'desk-free-kind-test'), isTrue);
    expect(_isOn(tester, 'desk-free-kind-study'), isFalse);
    expect(find.text('شروع ۶۰ دقیقه تست'), findsOneWidget);
  });
}

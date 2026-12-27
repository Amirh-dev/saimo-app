import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:simo_learn/presentation/screens/tasks/tasks_api.dart';
import 'package:simo_learn/presentation/screens/tasks/title_history.dart';
import 'package:simo_learn/presentation/screens/tasks/weekly/plan_sheets.dart';

import 'support/task_fixtures.dart';

Finder _key(String value) => find.byKey(ValueKey(value));

/// Lets the title's tag request go out (after the typing pause) and land.
Future<void> _waitForSuggestions(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
}

/// Taps a sheet control that may sit below the fold of its scroll view.
Future<void> _tapInSheet(WidgetTester tester, String key) async {
  await tester.ensureVisible(_key(key));
  await tester.pumpAndSettle();
  // Just at the edge it can still sit under the pinned buttons.
  final sheetScroll = find
      .descendant(
          of: _key('quick-add-sheet'), matching: find.byType(Scrollable))
      .first;
  if (sheetScroll.evaluate().isNotEmpty &&
      tester.getBottomLeft(_key(key)).dy >
          tester.getTopLeft(_key('quick-add-submit')).dy - 8) {
    await tester.drag(sheetScroll, const Offset(0, -200));
    await tester.pumpAndSettle();
  }
  await tester.tap(_key(key));
}

/// Pumps a button that opens a sheet through [open] when tapped.
Future<void> _pumpOpener(
  WidgetTester tester,
  Future<void> Function(BuildContext context) open,
) async {
  await tester.binding.setSurfaceSize(const Size(390, 1000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
                onPressed: () => open(context), child: const Text('open')),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  group('quick add sheet', () {
    late List<QuickTaskDraft> drafts;
    late List<QuickTaskDraft> handedOver;

    Future<void> openQuickAdd(
      WidgetTester tester, {
      Jalali? day,
      bool timed = true,
      bool firstTask = false,
      QuickTaskDraft? like,
      Future<List<String>> Function(String title)? suggest,
      PastTask? Function(String typed)? complete,
    }) {
      drafts = [];
      handedOver = [];
      return _pumpOpener(
        tester,
        (context) => showQuickAddSheet(
          context,
          initialDay: day ?? testToday,
          today: testToday,
          initialTimed: timed,
          firstTask: firstTask,
          like: like,
          completeTitle: complete,
          suggestTags: suggest ?? (_) async => const ['ریاضی', 'فیزیک'],
          tagCatalog: () => (
            names: const ['ریاضی', 'فیزیک', 'حسابان', 'حسابداری', 'زیست'],
            aliases: const {},
            children: const {},
          ),
          onSubmit: (draft) async {
            drafts.add(draft);
            return null;
          },
          onMoreOptions: handedOver.add,
        ),
      );
    }

    testWidgets('the first task asks only for a title and a duration',
        (tester) async {
      await openQuickAdd(tester, firstTask: true);

      expect(find.text('اولین تسکت'), findsOneWidget);
      expect(find.text('چند دقیقه؟'), findsOneWidget);
      expect(_key('quick-add-play-note'), findsOneWidget);
      expect(find.text('نوع'), findsNothing);
      expect(find.text('روز انجام'), findsNothing);
      expect(_key('quick-add-more'), findsNothing);

      // A tag the title names shows in one line under it.
      await tester.enterText(_key('quick-add-title'), 'تمرین ریاضی');
      await _waitForSuggestions(tester);
      expect(_key('quick-add-simple-tags'), findsOneWidget);

      await _tapInSheet(tester, 'quick-add-minutes-60');
      await tester.pump();
      await tester.tap(_key('quick-add-submit'));
      await tester.pumpAndSettle();

      final draft = drafts.single;
      expect(draft.title, 'تمرین ریاضی');
      expect(draft.timedMinutes, 60);
      expect(draft.tags, ['ریاضی', 'مطالعه']);
      expect(ymd(draft.day), ymd(testToday));
      // Closed: the next step is on the tasks screen.
      expect(_key('quick-add-sheet'), findsNothing);
    });

    testWidgets('«بیشتر» opens the full sheet and keeps what was typed',
        (tester) async {
      await openQuickAdd(tester, firstTask: true);
      await tester.enterText(_key('quick-add-title'), 'خلاصه زیست');
      await _tapInSheet(tester, 'quick-add-minutes-25');
      await tester.pump();

      await tester.tap(_key('quick-add-simple-more'));
      await tester.pumpAndSettle();
      expect(find.text('تسک جدید'), findsOneWidget);
      expect(find.text('روز انجام'), findsOneWidget);
      expect(tester.widget<TextField>(_key('quick-add-title')).controller!.text,
          'خلاصه زیست');

      await tester.tap(_key('quick-add-submit'));
      await tester.pumpAndSettle();
      expect(drafts.single.timedMinutes, 25);
      expect(_key('quick-add-sheet'), findsNothing);
    });

    group('finishing a title from past tasks', () {
      const past = PastTask(
          title: 'مرور مشتق', minutes: 60, tags: ['حسابان', 'آزمون / تست']);
      PastTask? complete(String typed) => typed.length >= 2 &&
              typed.length < past.title.length &&
              past.title.startsWith(typed)
          ? past
          : null;
      String title(WidgetTester tester) =>
          tester.widget<TextField>(_key('quick-add-title')).controller!.text;

      testWidgets('«تکمیل» brings the title, its length and its tags',
          (tester) async {
        await openQuickAdd(tester,
            complete: complete, suggest: (_) async => const []);
        expect(_key('title-complete'), findsNothing);
        await tester.enterText(_key('quick-add-title'), 'مرور');
        await tester.pump();
        expect(_key('title-completion'), findsOneWidget);

        await tester.tap(_key('title-complete'));
        await _waitForSuggestions(tester);
        expect(title(tester), 'مرور مشتق');
        expect(_key('title-complete'), findsNothing);
        // Still typing: there may be more to add.
        expect(tester.testTextInput.isVisible, isTrue);

        await tester.tap(_key('quick-add-submit'));
        await tester.pumpAndSettle();
        expect(drafts.single.timedMinutes, 60);
        expect(drafts.single.tags, containsAll(['حسابان', 'آزمون / تست']));
        expect(drafts.single.tags, isNot(contains('مطالعه')));
      });

      testWidgets('tapping the faint text works too; a chosen length stays',
          (tester) async {
        await openQuickAdd(tester,
            complete: complete, suggest: (_) async => const []);
        await _tapInSheet(tester, 'quick-add-minutes-25');
        await tester.pumpAndSettle();
        await tester.enterText(_key('quick-add-title'), 'مرور م');
        await tester.pump();
        await tester.ensureVisible(_key('quick-add-title'));
        await tester.pumpAndSettle();
        await tester.tap(_key('title-completion'));
        await _waitForSuggestions(tester);
        expect(title(tester), 'مرور مشتق');
        await tester.tap(_key('quick-add-submit'));
        await tester.pumpAndSettle();
        expect(drafts.single.timedMinutes, 25);
      });

      testWidgets('ignored, it changes nothing; replaced, its tags go',
          (tester) async {
        await openQuickAdd(tester,
            complete: complete, suggest: (_) async => const []);
        await tester.enterText(_key('quick-add-title'), 'مرور');
        await tester.pump();
        await tester.tap(_key('title-complete'));
        await _waitForSuggestions(tester);
        await tester.enterText(_key('quick-add-title'), 'خلاصه شیمی');
        await _waitForSuggestions(tester);
        expect(_key('title-completion'), findsNothing);
        await tester.tap(_key('quick-add-submit'));
        await tester.pumpAndSettle();
        expect(drafts.single.title, 'خلاصه شیمی');
        expect(drafts.single.tags, isNot(contains('حسابان')));
        expect(drafts.single.tags, isNot(contains('آزمون / تست')));
      });
    });

    testWidgets('fields run title, tags, type and time, then day',
        (tester) async {
      await openQuickAdd(tester);
      double top(Finder finder) => tester.getTopLeft(finder).dy;

      final title = top(_key('quick-add-title'));
      final tags = top(find.text('تگ‌ها'));
      final type = top(find.text('نوع'));
      final minutes = top(_key('quick-add-durations'));
      final day = top(find.text('روز انجام'));
      expect(title, lessThan(tags));
      expect(tags, lessThan(type));
      expect(type, lessThan(minutes));
      expect(minutes, lessThan(day));
    });

    testWidgets('adds a timed task with a tag and closes', (tester) async {
      await openQuickAdd(tester);

      await tester.enterText(_key('quick-add-title'), 'تست فصل ۲');
      await _waitForSuggestions(tester);
      await _tapInSheet(tester, 'quick-add-type-timed');
      await tester.pumpAndSettle();
      await _tapInSheet(tester, 'quick-add-minutes-60');
      await _tapInSheet(
          tester, 'quick-add-tag-ریاضی'); // suggested, off: turn on
      await tester.drag(
          find
              .descendant(
                  of: _key('quick-add-sheet'),
                  matching: find.byType(Scrollable))
              .first,
          const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(_key('week-day-chip-4').hitTestable().first);
      await tester.pump();
      await tester.tap(_key('quick-add-submit'));
      await tester.pumpAndSettle();

      final draft = drafts.single;
      expect(draft.title, 'تست فصل ۲');
      expect(ymd(draft.day), [1405, 7, 22]);
      expect(draft.timedMinutes, 60);
      expect(draft.tags, ['ریاضی', 'مطالعه']);

      // The screen behind takes it from here.
      expect(_key('quick-add-sheet'), findsNothing);
    });

    testWidgets('another one starts with the last one\'s type, length and days',
        (tester) async {
      await openQuickAdd(
        tester,
        like: QuickTaskDraft(
          title: 'قبلی',
          day: testToday,
          timedMinutes: 60,
          tags: const ['ریاضی'],
          weekdays: const ['SAT', 'MON'],
        ),
      );
      expect(find.text('قبلی'), findsNothing);
      await tester.enterText(_key('quick-add-title'), 'مرور');
      await tester.pump();
      await tester.tap(_key('quick-add-submit'));
      await tester.pumpAndSettle();

      final draft = drafts.single;
      expect(draft.timedMinutes, 60);
      expect(draft.weekdays, ['SAT', 'MON']);
      // Tags come from the new title, not the last task.
      expect(draft.tags, ['مطالعه']);
    });

    testWidgets(
        'adds a 45-minute timed task; no tags before they are suggested',
        (tester) async {
      await openQuickAdd(tester);

      expect(find.text('تنظیمات پیشرفته'), findsOneWidget);
      await tester.enterText(_key('quick-add-title'), 'خرید کتاب');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(drafts.single.timedMinutes, 45);
      expect(drafts.single.tags, ['مطالعه']);
      expect(ymd(drafts.single.day), [1405, 7, 20]);
    });

    testWidgets('«هر هفته» swaps the dated week for weekdays and sends them',
        (tester) async {
      await openQuickAdd(tester, day: Jalali(1405, 7, 23)); // Thursday
      await tester.enterText(_key('quick-add-title'), 'مرور زیست');

      await _tapInSheet(tester, 'repeat-weekly');
      await tester.pumpAndSettle();
      // Starts from the picked day; in the header and under the circles.
      expect(find.text('هر پنجشنبه'), findsNWidgets(2));
      expect(find.text('روزهای انجام'), findsOneWidget);
      expect(_key('repeat-first-day'), findsOneWidget);

      // Saturday has no date and is never crossed out, past or not.
      await _tapInSheet(tester, 'repeat-day-SAT');
      await tester.pumpAndSettle();
      await _tapInSheet(tester, 'quick-add-submit');
      await tester.pumpAndSettle();

      expect(drafts.single.weekdays, ['SAT', 'THU']);
      expect(drafts.single.isWeekly, isTrue);
    });

    testWidgets('weekly with no day says so and sends nothing', (tester) async {
      await openQuickAdd(tester);
      await tester.enterText(_key('quick-add-title'), 'مرور');
      await _tapInSheet(tester, 'repeat-weekly');
      await tester.pumpAndSettle();
      await _tapInSheet(tester, 'repeat-day-MON'); // the preselected day, off
      await tester.pumpAndSettle();

      await _tapInSheet(tester, 'quick-add-submit');
      await tester.pumpAndSettle();
      expect(
          find.text('حداقل یک روز رو برای تکرار انتخاب کن.'), findsOneWidget);
      expect(drafts, isEmpty);
    });

    testWidgets('weekly days go along to the advanced form', (tester) async {
      await openQuickAdd(tester);
      await tester.enterText(_key('quick-add-title'), 'مرور');
      await _tapInSheet(tester, 'repeat-weekly');
      await tester.pumpAndSettle();
      await tester.tap(_key('quick-add-more'));
      await tester.pumpAndSettle();

      expect(handedOver.single.weekdays, ['MON']);
    });

    testWidgets('only a checklist warns that it stays out of the stats',
        (tester) async {
      const warning = 'تو آمار زمان مطالعه حساب نمی‌شه.';
      await openQuickAdd(tester);
      expect(find.text(warning), findsNothing);

      await _tapInSheet(tester, 'quick-add-type-checklist');
      await tester.pumpAndSettle();
      expect(find.text(warning), findsOneWidget);

      await _tapInSheet(tester, 'quick-add-type-timed');
      await tester.pumpAndSettle();
      expect(find.text(warning), findsNothing);
    });

    testWidgets('offers two hours', (tester) async {
      await openQuickAdd(tester);

      await _tapInSheet(tester, 'quick-add-minutes-120');
      await tester.enterText(_key('quick-add-title'), 'آزمون جامع');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(drafts.single.timedMinutes, 120);
    });

    testWidgets('needs a title and does not offer past days', (tester) async {
      await openQuickAdd(tester);
      // The day picker sits last, below the fold.
      await tester.ensureVisible(_key('day-picker-weeks'));
      await tester.pumpAndSettle();

      await tester.tap(_key('quick-add-submit'));
      // Saturday has passed: it is shown crossed out, and tapping it does
      // nothing.
      expect(_key('week-day-chip-0'), findsNothing);
      expect(_key('week-day-past-0'), findsOneWidget);
      await tester.tap(_key('week-day-past-0'));
      await tester.enterText(_key('quick-add-title'), 'مرور');
      await tester.pump();
      await tester.tap(_key('quick-add-submit'));
      await tester.pumpAndSettle();

      expect(drafts, hasLength(1));
      expect(ymd(drafts.single.day), [1405, 7, 20]);
    });

    testWidgets('browses to later weeks but not earlier ones', (tester) async {
      await openQuickAdd(tester);
      // The day picker sits last, below the fold.
      await tester.ensureVisible(_key('day-picker-weeks'));
      await tester.pumpAndSettle();

      await tester.tap(_key('day-picker-prev'));
      await tester.pump();
      await tester.tap(_key('day-picker-next'));
      await tester.pumpAndSettle();
      await tester.tap(_key('week-day-chip-0'));
      await tester.enterText(_key('quick-add-title'), 'هفته بعد');
      await tester.pump();
      await tester.tap(_key('quick-add-submit'));
      await tester.pumpAndSettle();

      expect(ymd(drafts.single.day), [1405, 7, 25]);
    });

    testWidgets('a drag sideways browses weeks like the arrows',
        (tester) async {
      await openQuickAdd(tester);
      final weeks = _key('day-picker-weeks');
      // The day picker sits last, below the fold.
      await tester.ensureVisible(_key('day-picker-weeks'));
      await tester.pumpAndSettle();
      // Later weeks lie where the reading direction goes.
      final rtl = Directionality.of(tester.element(weeks)) == TextDirection.rtl;
      final forward = Offset(rtl ? 300 : -300, 0);

      // Nothing before this week: the drag springs back.
      await tester.fling(weeks, -forward, 1000);
      await tester.pumpAndSettle();
      expect(find.text('این هفته'), findsOneWidget);

      await tester.fling(weeks, forward, 1000);
      await tester.pumpAndSettle();
      expect(find.text('هفته بعد'), findsOneWidget);

      await tester.tap(_key('week-day-chip-0'));
      await tester.enterText(_key('quick-add-title'), 'هفته بعد');
      await tester.pump();
      await tester.tap(_key('quick-add-submit'));
      await tester.pumpAndSettle();
      expect(ymd(drafts.single.day), [1405, 7, 25]);
    });

    testWidgets('advanced settings take over everything chosen so far',
        (tester) async {
      await openQuickAdd(tester, day: Jalali(1405, 7, 23));

      await tester.enterText(_key('quick-add-title'), 'پروژه');
      await _waitForSuggestions(tester);
      await _tapInSheet(tester, 'quick-add-minutes-90');
      await _tapInSheet(
          tester, 'quick-add-tag-ریاضی'); // suggested, off: turn on
      await tester.pump();
      await tester.tap(_key('quick-add-more'));
      await tester.pumpAndSettle();

      expect(_key('quick-add-sheet'), findsNothing);
      final draft = handedOver.single;
      expect(ymd(draft.day), [1405, 7, 23]);
      expect(draft.title, 'پروژه');
      expect(draft.timedMinutes, 90);
      expect(draft.tags, ['ریاضی', 'مطالعه']);
    });

    testWidgets('offers the server\'s tags for the title, and custom tags',
        (tester) async {
      final asked = <String>[];
      await openQuickAdd(tester, suggest: (title) async {
        asked.add(title);
        return title.contains('هندسه')
            ? ['هندسه', 'ریاضی']
            : ['فیزیک', 'ریاضی'];
      });

      // No tags at all before a title.
      expect(_key('quick-add-tags-hint'), findsOneWidget);
      expect(_key('quick-add-tag-new'), findsNothing);

      await tester.enterText(_key('quick-add-title'), 'تمرین هندسه');
      await _waitForSuggestions(tester);
      expect(asked, ['تمرین هندسه']); // once, after typing pauses

      // Only the tag the title names (هندسه) comes selected; another is
      // picked by hand, and a custom one added.
      await _tapInSheet(tester, 'quick-add-tag-ریاضی');
      await _tapInSheet(tester, 'quick-add-tag-new');
      await tester.pumpAndSettle();
      await tester.enterText(_key('quick-add-tag-input'), 'فصل ۳');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      // A new title asks again and selects what it names; the tags picked
      // by hand stay.
      await tester.enterText(_key('quick-add-title'), 'تمرین فیزیک');
      await _waitForSuggestions(tester);
      expect(asked, ['تمرین هندسه', 'تمرین فیزیک']);
      expect(_key('quick-add-tag-هندسه'), findsNothing);

      await tester.tap(_key('quick-add-submit'));
      await tester.pumpAndSettle();
      expect(drafts.single.tags, ['فیزیک', 'ریاضی', 'فصل ۳', 'مطالعه']);
    });

    testWidgets('typing a tag offers the known tags that match',
        (tester) async {
      await openQuickAdd(tester);
      await tester.enterText(_key('quick-add-title'), 'مرور ریاضی');
      await _waitForSuggestions(tester);

      await _tapInSheet(tester, 'quick-add-tag-new');
      await tester.pumpAndSettle();
      await tester.enterText(_key('quick-add-tag-input'), 'حساب');
      await tester.pump();

      expect(_key('quick-add-tag-match-حسابان'), findsOneWidget);
      expect(_key('quick-add-tag-match-حسابداری'), findsOneWidget);
      expect(_key('quick-add-tag-match-زیست'), findsNothing);
      // Already picked tags (named by the title) are not offered again.
      await tester.enterText(_key('quick-add-tag-input'), 'ریا');
      await tester.pump();
      expect(_key('quick-add-tag-match-ریاضی'), findsNothing);

      await tester.enterText(_key('quick-add-tag-input'), 'حساب');
      await tester.pump();
      await _tapInSheet(tester, 'quick-add-tag-match-حسابان');
      await tester.pumpAndSettle();
      expect(_key('quick-add-tag-input'), findsNothing);

      await tester.tap(_key('quick-add-submit'));
      await tester.pumpAndSettle();
      expect(drafts.single.tags, ['ریاضی', 'حسابان', 'مطالعه']);
    });
    testWidgets('a vague title asks for a fuller one instead of guessing',
        (tester) async {
      await openQuickAdd(tester);
      expect(_key('quick-add-tags-info'), findsNothing);

      // From the first letter, a note on what tags are for.
      await tester.enterText(_key('quick-add-title'), 'تست فصل ۲');
      await tester.pump();
      expect(_key('quick-add-tags-about'), findsOneWidget);

      await _waitForSuggestions(tester);
      expect(_key('quick-add-tags-clarify'), findsOneWidget);

      // Once the user picks a tag there is nothing to ask.
      await _tapInSheet(tester, 'quick-add-tag-فیزیک');
      await tester.pumpAndSettle();
      expect(_key('quick-add-tags-clarify'), findsNothing);

      // A title naming a tag selects it; nothing to ask either.
      await tester.enterText(_key('quick-add-title'), 'تست ریاضی');
      await _waitForSuggestions(tester);
      expect(_key('quick-add-tags-clarify'), findsNothing);

      await tester.tap(_key('quick-add-submit'));
      await tester.pumpAndSettle();
      expect(drafts.single.tags, ['ریاضی', 'فیزیک', 'مطالعه']);
    });

    testWidgets('a fixed typo keeps the tags the user turned off',
        (tester) async {
      await openQuickAdd(tester);

      await tester.enterText(_key('quick-add-title'), 'تمرن ریاضی فیزیک');
      await _waitForSuggestions(tester);
      await _tapInSheet(tester, 'quick-add-tag-ریاضی');
      await tester.enterText(_key('quick-add-title'), 'تمرین ریاضی فیزیک');
      await _waitForSuggestions(tester); // same tags come back

      await tester.tap(_key('quick-add-submit'));
      await tester.pumpAndSettle();
      expect(drafts.single.tags, ['فیزیک', 'مطالعه']);
    });

    testWidgets('timed comes first, and the sheet can start on checklist',
        (tester) async {
      await openQuickAdd(tester, timed: false);

      // RTL: the first option sits on the right.
      expect(
        tester.getCenter(_key('quick-add-type-timed')).dx,
        greaterThan(tester.getCenter(_key('quick-add-type-checklist')).dx),
      );
      expect(_key('quick-add-minutes-45'), findsNothing);
      await tester.enterText(_key('quick-add-title'), 'خرید کتاب');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(drafts.single.isTimed, isFalse);
    });
  });

  testWidgets('move sheet returns the picked day and does not offer past ones',
      (tester) async {
    Jalali? picked;
    var closed = false;
    final task = buildTask(Jalali(1405, 7, 21), title: 'جابه‌جایی');
    await _pumpOpener(tester, (context) async {
      picked = await showMoveTaskSheet(context, task: task, today: testToday);
      closed = true;
    });

    expect(find.text('«جابه‌جایی»'), findsOneWidget);
    expect(_key('week-day-chip-0'), findsNothing);
    await tester.tap(_key('week-day-past-0'));
    await tester.pumpAndSettle();
    expect(closed, isFalse);

    await tester.tap(_key('week-day-chip-5'));
    await tester.pumpAndSettle();
    expect(closed, isTrue);
    expect(ymd(picked!), [1405, 7, 23]);
  });
}

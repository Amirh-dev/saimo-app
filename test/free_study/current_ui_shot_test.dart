import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:ferry/ferry.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:gql_exec/gql_exec.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/data/auth/token_storage.dart';
import 'package:simo_learn/data/graphql/graphql_console_logger.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/free_study/free_study.dart';
import 'package:simo_learn/presentation/screens/dashboard/free_study_card.dart';
import 'package:simo_learn/presentation/screens/tasks/index.dart';
import 'package:simo_learn/presentation/screens/tasks/task_timer_service.dart';
import 'package:simo_learn/utils/colors.dart';
import 'package:simo_learn/presentation/screens/tasks/task_report_popup.dart';
import 'package:simo_learn/presentation/screens/tasks/weekly/plan_sheets.dart';

import '../tasks/support/app_fonts.dart';

/// Screenshots of today's task screens; set SHOT_DIR to write them.
Map<String, dynamic> _task(String id, String title, Jalali day,
        {int hour = 9, int? minutes, bool done = false, List<String> tags = const []}) =>
    {
      'id': id,
      'title': title,
      'shortDescription': null,
      'note': null,
      'type': minutes == null ? 'NORMAL' : 'TIMED',
      'date': day.toDateTime().add(Duration(hours: hour)).toUtc().toIso8601String(),
      'durationM': minutes,
      'hasReminder': false,
      'reminderTime': null,
      'recurringDays': null,
      'recurrenceID': null,
      'elapsedSeconds': done && minutes != null ? minutes * 60 : 0,
      'timerStartedAt': null,
      'status': done ? 'COMPLETED' : 'TODO',
      'goal': null,
      'tags': [
        for (final t in tags)
          {'id': 't-$t', 'name': t, 'moderationStatus': 'APPROVED', 'parent': null},
      ],
    };

class _Repo extends GraphQLRepository {
  _Repo(TokenStorage storage, this.schedule)
      : super(
          Client(link: Link.function((request, [forward]) => const Stream<Response>.empty())),
          tokenStorage: storage,
          logger: GraphQLConsoleLogger(endpoint: 'https://example.invalid/graphql'),
        );
  final List<Map<String, dynamic>> schedule;

  @override
  Future<Map<String, dynamic>> rawRequest({required String query, Map<String, dynamic> variables = const {}, bool requiresAuth = true}) async {
    if (query.contains('taskSchedule')) return {'taskSchedule': schedule};
    if (query.contains('getTasks')) return {'getTasks': schedule};
    return const {};
  }
}

void main() {
  final shotDir = Platform.environment['SHOT_DIR'];

  testWidgets('current task screens', (tester) async {
    await tester.runAsync(loadAppFonts);
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Future<void> shoot(String name) async {
      await tester.pump(const Duration(milliseconds: 600));
      final b = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
      final png = await tester.runAsync(() async {
        final image = await b.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ImageByteFormat.png);
        return data!.buffer.asUint8List();
      });
      File('$shotDir/$name.png').writeAsBytesSync(png!);
    }

    final today = Jalali.now();
    SharedPreferences.setMockInitialValues({});
    final storage = await TokenStorage.create();
    final repo = _Repo(storage, [
      _task('a', 'حل تست حرکت‌شناسی', today, hour: 8, minutes: 45, done: true, tags: ['فیزیک دهم']),
      _task('b', 'مرور مشتق', today, hour: 11, minutes: 30, done: true, tags: ['ریاضی دوازدهم']),
      _task('c', 'خواندن فصل ۲ زیست', today, hour: 16, minutes: 60, tags: ['زیست یازدهم']),
      _task('d', 'لغت‌های درس ۳ عربی', today, hour: 20),
    ]);

    await tester.pumpWidget(RepositoryProvider<GraphQLRepository>.value(
      value: repo,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        builder: (context, child) => RepaintBoundary(key: const ValueKey('shot'), child: child),
        home: const TasksScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    await shoot('1_tasks');

    // The report popup, over the list.
    final ctx = tester.element(find.byType(TasksScreen));
    showTaskReportPopup(ctx, onSubmit: (_) async {});
    await tester.pumpAndSettle();
    await shoot('2_report');
    Navigator.of(ctx).pop();
    await tester.pumpAndSettle();

    // Quick add with a title typed.
    showQuickAddSheet(ctx,
        initialDay: today,
        today: today,
        onSubmit: (_) async => null,
        onMoreOptions: (_) {},
        suggestTags: (title) async => ['فیزیک دهم', 'حرکت‌شناسی']);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('quick-add-title')), 'حل تست حرکت‌شناسی فیزیک دهم');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await shoot('3_quick_add');
    Navigator.of(ctx).pop();
    await tester.pumpAndSettle();

    // Free study: step one, empty.
    showFreeStudyPopup(ctx,
        studied: const Duration(minutes: 47),
        onDetails: (_) async {},
        onSubmit: (_) async {},
        suggestTags: (title) async => ['فیزیک دهم', 'حرکت‌شناسی']);
    await tester.pumpAndSettle();
    await shoot('4_free_empty');
    await tester.enterText(find.byKey(const ValueKey('free-study-title')), 'حل تست حرکت‌شناسی فیزیک دهم');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await shoot('5_free_named');
    await tester.tap(find.byKey(const ValueKey('free-study-save')));
    await tester.pumpAndSettle();
    await shoot('6_free_report');
    Navigator.of(ctx).pop();
    await tester.pumpAndSettle();

    // The list afterwards: one session named, one left for later.
    repo.schedule
      ..add(_task('e', 'حل تست حرکت‌شناسی فیزیک دهم', today, hour: 9, minutes: 47, done: true, tags: ['فیزیک دهم']))
      ..add(_task('f', 'مطالعه آزاد', today, hour: 9, minutes: 21, done: true));
    await tester.pumpWidget(RepositoryProvider<GraphQLRepository>.value(
      value: repo,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        builder: (context, child) => RepaintBoundary(key: const ValueKey('shot'), child: child),
        home: TasksScreen(key: UniqueKey()),
      ),
    ));
    await tester.pumpAndSettle();
    await shoot('7_list_after');

    // Tapping the unnamed session asks only what it was, not the edit page.
    await tester.tap(find.byKey(const ValueKey('unnamed-free-f')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('free-study-title')), findsOneWidget);
    expect(find.byKey(const ValueKey('task-report-step')), findsNothing);
    expect(find.text('مرحله'), findsNothing);
    await shoot('7b_name_popup');
    await tester.tap(find.byKey(const ValueKey('free-study-later')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('free-study-title')), findsNothing);

    // The home card, idle and while studying.
    Widget home() => MaterialApp(
          debugShowCheckedModeBanner: false,
          builder: (context, child) => RepaintBoundary(key: const ValueKey('shot'), child: child),
          home: Scaffold(
            backgroundColor: AppColors.gray1,
            body: Directionality(
              textDirection: TextDirection.rtl,
              child: SafeArea(
                child: Column(children: [
                  const SizedBox(height: 16),
                  FreeStudyCard(key: UniqueKey(), openDesk: (c, t, {required autostart}) async {}),
                ]),
              ),
            ),
          ),
        );
    await tester.pumpWidget(home());
    await shoot('9_home_card');
    final timer = TaskTimerService.instance;
    timer.clear();
    timer.resumeRunning(taskId: 'free-1', totalSeconds: kFreeStudyBlockMinutes * 60, elapsedSeconds: 0,
        startedAt: DateTime.now().subtract(const Duration(minutes: 23, seconds: 40)),
        taskData: {'id': 'free-1', 'title': kFreeStudyTitle, 'type': 'TIMED', 'status': 'paused'});
    await tester.pumpWidget(home());
    await shoot('10_home_card_running');
    timer.clear();
    await tester.pump(const Duration(seconds: 2));
  }, skip: shotDir == null);
}

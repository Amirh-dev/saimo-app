import 'dart:async';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:ferry/ferry.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/app/app.dart';
// ignore: depend_on_referenced_packages
import 'package:gql_exec/gql_exec.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/data/auth/token_storage.dart';
import 'package:simo_learn/data/graphql/graphql_console_logger.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/dashboard/cubit/dashboard_cubit.dart';
import 'package:simo_learn/features/dashboard/dashboard_repository.dart';
import 'package:simo_learn/features/onboarding/onboarding_store.dart';
import 'package:simo_learn/features/profile/profile_repository.dart';
import 'package:simo_learn/presentation/screens/app_tabs_shell.dart';
import 'package:simo_learn/presentation/screens/consultants/active_counselor_store.dart';
import 'package:simo_learn/presentation/screens/dashboard/index.dart';
import 'package:simo_learn/presentation/screens/tasks/task_timer_service.dart';

import '../tasks/support/app_fonts.dart';

final _allGoals = [
  DashboardGoal(
      id: 'g1', title: 'قبولی پزشکی تهران', targetDate: DateTime(2027, 6, 20)),
  DashboardGoal(
      id: 'g2',
      title: 'تراز ۷۵۰۰ در آزمون بعدی',
      targetDate: DateTime(2027, 1, 10)),
  const DashboardGoal(id: 'g3', title: 'هر روز ۶ ساعت مطالعه'),
];

class _Repository implements DashboardRepository {
  _Repository(this.tasks, {this.goals = 3});
  final List<DashboardTask> tasks;
  final int goals;
  final changes = StreamController<String>.broadcast();

  @override
  Stream<String> get serverChanges => changes.stream;
  @override
  Future<DashboardCache> readCache() async => const DashboardCache();
  @override
  Future<void> clearCache() async {}
  @override
  Future<ProfileUser> getProfile() async => const ProfileUser(
      id: 'u',
      username: 'sara',
      fullName: 'سارا رضایی',
      simoCoins: 0,
      score: 0,
      isPremium: false);
  @override
  Future<List<DashboardGoal>> getGoals() async =>
      _allGoals.take(goals).toList();
  @override
  Future<List<DashboardTask>> getTasks() async => tasks;
  @override
  Future<DashboardConsistency> getConsistency() async =>
      const DashboardConsistency(
        level: 2,
        maxLevel: 5,
        countedToday: false,
        plannedSeconds: 8100,
        progressSeconds: 2700,
        studiedSeconds: 2700,
        minStudySeconds: 5400,
        targetPercentage: 70,
        remainingSeconds: 2700,
        fraction: 0.33,
      );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

DashboardTask _task(String id, String title, int minutes,
    {int elapsed = 0, bool done = false}) {
  final now = DateTime.now();
  return DashboardTask(
    id: id,
    title: title,
    type: 'TIMED',
    status: done ? 'COMPLETED' : 'PENDING',
    createdAt: now,
    completedAt: done ? now : null,
    date: now,
    durationM: minutes,
    elapsedSeconds: elapsed,
    timerStartedAt: null,
  );
}

Future<DashboardCubit> _pumpHome(WidgetTester tester, {int goals = 3}) async {
  await tester.runAsync(loadAppFonts);
  tester.view
    ..physicalSize = const Size(390 * 2, 1500 * 2)
    ..devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  OnboardingStore.instance.reset();
  ActiveCounselorStore.instance.debugReset();
  ActiveCounselorStore.instance.set(null);
  if (Platform.environment['SHOT_RUNNING'] == '1') {
    TaskTimerService.instance.resumeRunning(
      taskId: 'free-1',
      totalSeconds: 120 * 60,
      elapsedSeconds: 0,
      startedAt:
          DateTime.now().subtract(const Duration(minutes: 23, seconds: 40)),
      taskData: {
        'id': 'free-1',
        'title': 'مطالعه آزاد',
        'type': 'TIMED',
        'status': 'running'
      },
    );
  }
  final cubit = DashboardCubit(
      _Repository(goals: goals, [
        _task('a', 'حل تست حرکت‌شناسی', 45, elapsed: 45 * 60, done: true),
        _task('b', 'مرور مشتق', 60, elapsed: 20 * 60),
        _task('c', 'زیست فصل ۲', 30),
      ]),
      settle: Duration.zero);
  final graphql = GraphQLRepository(
    Client(
        link: Link.function(
            (request, [forward]) => const Stream<Response>.empty())),
    tokenStorage: await TokenStorage.create(),
    logger: GraphQLConsoleLogger(endpoint: 'https://example.invalid/graphql'),
  );
  await tester.pumpWidget(RepositoryProvider.value(
    value: graphql,
    child: BlocProvider.value(
      value: cubit,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        builder: (context, child) =>
            RepaintBoundary(key: const ValueKey('shot'), child: child),
        theme: saimoTheme(),
        home: const AppTabsShell(
            titles: ['خوش اومدی'], tabs: [DashboardScreen()]),
      ),
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(seconds: 2));
  await tester.pump(const Duration(seconds: 2));
  return cubit;
}

Future<void> _close(WidgetTester tester, DashboardCubit cubit) async {
  TaskTimerService.instance.clear();
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(minutes: 5));
  await tester.runAsync(cubit.close);
}

/// The whole home, top to bottom; set SHOT_DIR to write it.
void main() {
  final shotDir = Platform.environment['SHOT_DIR'];
  final name = Platform.environment['SHOT_NAME'] ?? 'home_full';

  testWidgets('no goal: one pill that asks for it', (tester) async {
    final cubit = await _pumpHome(tester, goals: 0);
    expect(find.byKey(const ValueKey('home-goal-empty')), findsOneWidget);
    expect(find.text('هدفت چیه؟'), findsOneWidget);
    expect(find.byKey(const ValueKey('home-goals')), findsNothing);
    await _close(tester, cubit);
  });

  testWidgets('several goals: nearest first, swiped sideways', (tester) async {
    final cubit = await _pumpHome(tester);
    expect(find.text('تراز ۷۵۰۰ در آزمون بعدی'), findsOneWidget);
    await tester.fling(
        find.byKey(const ValueKey('home-goals')), const Offset(300, 0), 1500);
    for (var f = 0; f < 30; f++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('قبولی پزشکی تهران'), findsOneWidget);
    await _close(tester, cubit);
  });

  testWidgets('home screenshot', (tester) async {
    final cubit = await _pumpHome(tester,
        goals: int.parse(Platform.environment['SHOT_GOALS'] ?? '3'));
    final swipes = int.parse(Platform.environment['SHOT_SWIPE'] ?? '0');
    for (var i = 0; i < swipes; i++) {
      await tester.fling(
          find.byKey(const ValueKey('home-goals')), const Offset(300, 0), 1500);
      for (var f = 0; f < 30; f++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }
    if (Platform.environment['SHOT_SHEET'] == '1') {
      await tester.tap(find.byKey(const ValueKey('free-study-start')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }
    final b = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('shot')));
    final png = await tester.runAsync(() async {
      final image = await b.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    File('$shotDir/$name.png').writeAsBytesSync(png!);
    await _close(tester, cubit);
  }, skip: shotDir == null);
}

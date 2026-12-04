import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:ferry/ferry.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
// gql_exec is a transitive test fixture API exposed through Ferry's link stack.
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

import 'package:simo_learn/presentation/widgets/desktop_frame.dart';
import '../tasks/support/app_fonts.dart';

class _Repository implements DashboardRepository {
  _Repository(this.tasks);

  List<DashboardTask> tasks;
  int taskFetches = 0;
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
        username: 'ali',
        fullName: 'علی رضایی',
        simoCoins: 0,
        score: 0,
        isPremium: false,
      );

  @override
  Future<List<DashboardGoal>> getGoals() async => const [];

  @override
  Future<List<DashboardTask>> getTasks() async {
    taskFetches++;
    return tasks;
  }

  @override
  Future<DashboardConsistency> getConsistency() async =>
      const DashboardConsistency(
        level: 1,
        maxLevel: 5,
        countedToday: false,
        plannedSeconds: 6300,
        progressSeconds: 1500,
        studiedSeconds: 1500,
        minStudySeconds: 5400,
        targetPercentage: 85.7,
        remainingSeconds: 3900,
        fraction: 0.28,
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

DashboardTask _task(String id, String title, int minutes, {int elapsed = 0}) {
  final now = DateTime.now();
  return DashboardTask(
    id: id,
    title: title,
    type: 'TIMED',
    status: 'PENDING',
    createdAt: now,
    completedAt: null,
    date: now,
    durationM: minutes,
    elapsedSeconds: elapsed,
    timerStartedAt: null,
  );
}

Future<DashboardCubit> _pumpHome(WidgetTester tester, List<DashboardTask> tasks,
    {required Size size, bool framed = true}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  ActiveCounselorStore.instance.debugReset();
  ActiveCounselorStore.instance.set(null);
  final cubit = DashboardCubit(_Repository(tasks), settle: Duration.zero);
  final graphql = GraphQLRepository(
    Client(
      link:
          Link.function((request, [forward]) => const Stream<Response>.empty()),
    ),
    tokenStorage: await TokenStorage.create(),
    logger: GraphQLConsoleLogger(endpoint: 'https://example.invalid/graphql'),
  );
  await tester.pumpWidget(
    RepositoryProvider.value(
      value: graphql,
      child: BlocProvider.value(
        value: cubit,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          scrollBehavior: const AppScrollBehavior(),
          builder: (context, child) => RepaintBoundary(
            key: const ValueKey('shot'),
            child: framed ? DesktopFrame(child: child!) : child!,
          ),
          home: const AppTabsShell(
            titles: ['خوش اومدی'],
            tabs: [DashboardScreen()],
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 2));
  return cubit;
}

Future<void> _closeHome(WidgetTester tester, DashboardCubit cubit) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(minutes: 5));
  await tester.runAsync(cubit.close);
}

List<DashboardTask> _day() => [
      _task('physics', 'فیزیک', 60, elapsed: 25 * 60),
      _task('chemistry', 'شیمی', 45),
      _task('math', 'ریاضی', 90, elapsed: 20 * 60),
    ];

void main() {
  setUpAll(loadAppFonts);

  testWidgets('a wide window keeps the app in a phone-wide column',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    OnboardingStore.instance.reset();
    final cubit = await _pumpHome(tester, _day(), size: const Size(1440, 900));
    final frame = find.byKey(const ValueKey('desktop-frame'));
    expect(frame, findsOneWidget);
    expect(tester.getSize(frame).width, DesktopFrame.columnWidth);
    final inner = tester.element(find.byType(DashboardScreen));
    expect(MediaQuery.sizeOf(inner).width, DesktopFrame.columnWidth);
    await _closeHome(tester, cubit);
  });

  testWidgets('the column sits in the middle of the window', (tester) async {
    SharedPreferences.setMockInitialValues({});
    OnboardingStore.instance.reset();
    final cubit = await _pumpHome(tester, _day(), size: const Size(900, 800));
    final column = tester.getRect(find.byKey(const ValueKey('desktop-frame')));
    expect(column.left, (900 - DesktopFrame.columnWidth) / 2);
    expect(column.height, 800);
    await _closeHome(tester, cubit);
  });

  testWidgets('a phone keeps the whole screen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    OnboardingStore.instance.reset();
    final cubit = await _pumpHome(tester, _day(), size: const Size(390, 844));
    expect(find.byKey(const ValueKey('desktop-frame')), findsNothing);
    final inner = tester.element(find.byType(DashboardScreen));
    expect(MediaQuery.sizeOf(inner).width, 390);
    await _closeHome(tester, cubit);
  });

  test('a mouse can drag scroll views', () {
    expect(const AppScrollBehavior().dragDevices,
        contains(ui.PointerDeviceKind.mouse));
  });

  final shotDir = Platform.environment['DESKTOP_SHOTS'];
  testWidgets('shots', skip: shotDir == null, (tester) async {
    Future<void> shoot(String name) async {
      final b = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('shot')));
      final png = await tester.runAsync(() async {
        final image = await b.toImage(pixelRatio: 1);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        return data!.buffer.asUint8List();
      });
      File('$shotDir/$name.png').writeAsBytesSync(png!);
    }

    Future<void> shot(String name, Size size, {required bool framed}) async {
      SharedPreferences.setMockInitialValues({});
      OnboardingStore.instance.reset();
      final cubit = await _pumpHome(tester, _day(), size: size, framed: framed);
      await shoot(name);
      await _closeHome(tester, cubit);
    }

    await shot('laptop_before', const Size(1440, 900), framed: false);
    await shot('laptop_after', const Size(1440, 900), framed: true);
    await shot('small_laptop_before', const Size(1024, 720), framed: false);
    await shot('small_laptop_after', const Size(1024, 720), framed: true);
    await shot('phone_unchanged', const Size(390, 844), framed: true);
  });
}

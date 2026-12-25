import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/focus/focus_mode.dart';
import 'package:simo_learn/features/focus/focus_sheets.dart';
import 'package:simo_learn/presentation/screens/tasks/task_timer_service.dart';

import '../tasks/support/app_fonts.dart';

class _Phone implements FocusPlatform {
  Set<FocusNeed>? off = {};
  final calls = <String>[];
  DateTime? until;

  @override
  Future<Set<FocusNeed>?> missing() async => off == null ? null : {...off!};
  @override
  Future<void> open(FocusNeed need) async {
    calls.add('open ${need.name}');
    off?.remove(need);
  }

  @override
  Future<List<PhoneApp>> apps() async => const [
        PhoneApp(id: 'calc', name: 'Calculator'),
        PhoneApp(id: 'insta', name: 'Instagram', distracting: true),
        PhoneApp(id: 'tg', name: 'Telegram', distracting: true),
      ];
  @override
  Future<void> start({required bool quiet, required Set<String> apps, required DateTime until}) async {
    calls.add('start quiet=$quiet apps=${(apps.toList()..sort()).join('+')}');
    this.until = until;
  }

  @override
  Future<void> stop() async => calls.add('stop');
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final timer = TaskTimerService.instance;
  final before = FocusMode.instance;
  late _Phone phone;
  late FocusMode focus;

  Future<void> open([Map<String, Object> saved = const {}]) async {
    SharedPreferences.setMockInitialValues(saved);
    focus = FocusMode.instance = FocusMode(timer, phone);
    await focus.attach();
    await _settle();
  }

  setUp(() => phone = _Phone());
  tearDown(() {
    timer.clear();
    focus.detach();
    FocusMode.instance = before;
  });

  void run([DateTime? startedAt]) => timer.resumeRunning(
      taskId: 't1', totalSeconds: 2700, elapsedSeconds: 0, startedAt: startedAt ?? DateTime.now());

  const locked = <String, Object>{'focus_lock': true, 'focus_locked_apps': <String>['insta']};

  test('opening the app ends a session a killed app left behind', () async {
    await open();
    expect(phone.calls, ['stop']);
  });

  test('silence is on by default, for as long as the timer runs', () async {
    await open();
    phone.calls.clear();
    final start = DateTime.now();
    run(start);
    timer.dismissBanner(); // any other change: the phone is not told again
    await _settle();
    expect(phone.calls, ['start quiet=true apps=']);
    expect(phone.until, start.add(const Duration(minutes: 45)));
    await timer.pause();
    await _settle();
    expect(phone.calls.last, 'stop');
    expect(phone.calls, hasLength(2));
  });

  test('apps are locked only when turned on and allowed', () async {
    phone.off = {FocusNeed.overlay};
    await open(locked);
    phone.calls.clear();
    run();
    await _settle();
    expect(phone.calls, ['start quiet=true apps=']);
    phone.off = {};
    await focus.refresh();
    await _settle();
    expect(phone.calls.last, 'start quiet=true apps=insta');
    await focus.setLock(false);
    await _settle();
    expect(phone.calls.last, 'start quiet=true apps=');
  });

  test('nothing on: the phone is left alone', () async {
    await open({'focus_quiet': false});
    phone.calls.clear();
    run();
    await _settle();
    expect(phone.calls, isEmpty);
  });

  test('an exam counts too, and outlives the timer', () async {
    await open();
    phone.calls.clear();
    final exam = Object();
    final end = DateTime.now().add(const Duration(hours: 2));
    focus.beginExam(exam, end);
    run();
    await _settle();
    expect(phone.calls, ['start quiet=true apps=']);
    expect(phone.until, end);
    await timer.pause();
    await _settle();
    expect(phone.calls, hasLength(1));
    focus.endExam(exam);
    await _settle();
    expect(phone.calls.last, 'stop');
  });

  test('where focus mode does not exist nothing is asked or sent', () async {
    phone.off = null;
    await open();
    run();
    await _settle();
    expect(focus.available, isFalse);
    expect(focus.shouldAsk, isFalse);
    expect(phone.calls, isEmpty);
  });

  Future<void> host(WidgetTester tester, Future<void> Function(BuildContext) onTap) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.runAsync(loadAppFonts);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      builder: (_, child) => RepaintBoundary(key: const ValueKey('shot'), child: child),
      home: Builder(
        builder: (context) => Scaffold(
          backgroundColor: const Color(0xFF14162A),
          body: Center(child: TextButton(onPressed: () => onTap(context), child: const Text('go'))),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
  }

  Future<void> shot(WidgetTester tester, String name) async {
    final dir = Platform.environment['SCREENSHOT_DIR'];
    if (dir == null) return;
    final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
    await tester.runAsync(() async {
      final image = await box.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$dir/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Future<void> lockHost(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.runAsync(loadAppFonts);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      builder: (_, child) => RepaintBoundary(key: const ValueKey('shot'), child: child),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: Center(child: Padding(padding: EdgeInsets.all(16), child: FocusLockButton(day: false)))),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('no lock button where focus mode does not exist', (tester) async {
    phone.off = null;
    await tester.runAsync(open);
    await lockHost(tester);
    expect(find.byKey(const ValueKey('focus-lock-button')), findsNothing);
  });

  testWidgets('the permission is asked once, and «فعلاً نه» goes on', (tester) async {
    phone.off = {FocusNeed.quiet};
    await tester.runAsync(open);
    var started = 0;
    await host(tester, (context) async {
      await askFocusOnce(context);
      started++;
    });
    expect(started, 0);
    await shot(tester, 'focus-ask');
    await tester.tap(find.byKey(const ValueKey('focus-ask-later')));
    await tester.pumpAndSettle();
    expect(started, 1);
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(started, 2);
  });

  testWidgets('giving the permission closes the question by itself', (tester) async {
    phone.off = {FocusNeed.quiet};
    await tester.runAsync(open);
    await host(tester, askFocusOnce);
    await tester.tap(find.byKey(const ValueKey('focus-ask-open')));
    focus.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('focus-ask-open')), findsNothing);
    expect(focus.quietReady, isTrue);
  });

  testWidgets('stuck: the support chat opens over the sheet and back returns to it', (tester) async {
    final page = focusHelpPage;
    addTearDown(() => focusHelpPage = page);
    focusHelpPage = (_) => const Scaffold(body: Text('support'));
    phone.off = {FocusNeed.quiet};
    await tester.runAsync(open);
    await host(tester, askFocusOnce);
    await tester.tap(find.byKey(const ValueKey('focus-help')));
    await tester.pumpAndSettle();
    expect(find.text('support'), findsOneWidget);
    // The permission given meanwhile must not close the chat.
    phone.off = {};
    focus.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('support'), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(find.text('support'), findsNothing);
    expect(find.byKey(const ValueKey('focus-ask-open')), findsNothing);
    expect(find.text('go'), findsOneWidget);
  });

  testWidgets('turning the lock on: permissions, then apps, then it is on', (tester) async {
    phone.off = {FocusNeed.usage, FocusNeed.overlay};
    await tester.runAsync(open);
    await host(tester, showFocusSheet);
    // The bell's sheet is about silence only.
    expect(find.text('قفل برنامه‌ها'), findsNothing);
    await shot(tester, 'focus-sheet');
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    await lockHost(tester);
    expect(find.text('قفل برنامه‌ها'), findsOneWidget);
    expect(find.text('روشن کن'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('focus-lock-button')));
    await tester.pumpAndSettle();
    await shot(tester, 'focus-needs');
    for (final need in ['usage', 'overlay']) {
      await tester.tap(find.byKey(ValueKey('focus-need-$need')));
      focus.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const ValueKey('focus-needs-done')));
    await tester.pumpAndSettle();
    await shot(tester, 'focus-apps');
    await tester.tap(find.byKey(const ValueKey('focus-app-tg')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('focus-apps-save')));
    await tester.pumpAndSettle();
    expect(focus.lockReady, isTrue);
    expect(focus.lockedApps, {'insta'});
    // On, the button says so and opens the lock's own sheet.
    expect(find.text('موقع درس، ۱ تا برنامه قفله'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('focus-lock-button')));
    await tester.pumpAndSettle();
    await shot(tester, 'focus-lock-sheet');
    await tester.tap(find.byKey(const ValueKey('focus-lock')));
    await tester.pumpAndSettle();
    expect(focus.lock, isFalse);
    // The apps are remembered: one tap turns it back on.
    await tester.tap(find.byKey(const ValueKey('focus-lock')));
    await tester.pumpAndSettle();
    expect(focus.lockReady, isTrue);
  });

  testWidgets('closing the app list without a choice leaves the lock off', (tester) async {
    await tester.runAsync(open);
    await lockHost(tester);
    await tester.tap(find.byKey(const ValueKey('focus-lock-button')));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(focus.lock, isFalse);
  });
}

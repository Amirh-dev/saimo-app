import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/utils/app_theme.dart';
import 'package:simo_learn/utils/colors.dart';

/// Const widgets, a cached painter and some state: all of what a theme change
/// could leave behind in the old colors.
class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  int taps = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.gray1,
        body: Column(children: [
          GestureDetector(onTap: () => setState(() => taps++), child: Text('taps $taps')),
          const DecoratedBox(
            decoration: BoxDecoration(color: AppColors.whiteSec),
            child: SizedBox(width: 120, height: 40, child: ReText('سایمو', color: AppColors.black1)),
          ),
          const RepaintBoundary(child: CustomPaint(size: Size(80, 40), painter: _Dot())),
          const Icon(Icons.star, color: AppColors.black1),
          const TextField(decoration: InputDecoration(fillColor: AppColors.whiteSec, filled: true)),
        ]),
      );
}

class _Dot extends CustomPainter {
  const _Dot();

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.gray2);

  @override
  bool shouldRepaint(_Dot old) => false;
}

const _shot = ValueKey('shot');

Widget _app() => RepaintBoundary(
      key: _shot,
      child: AppThemeScope(
        builder: (_) => MaterialApp(
          debugShowCheckedModeBanner: false,
          themeAnimationDuration: Duration.zero,
          theme: ThemeData(brightness: ThemeColor.isDark ? Brightness.dark : Brightness.light),
          home: const _Page(),
        ),
      ),
    );

Future<Uint8List> _pixels(WidgetTester tester) async {
  final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(_shot));
  return (await tester.runAsync(() async {
    final image = await box.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return data!.buffer.asUint8List();
  }))!;
}

void main() {
  final theme = AppTheme.instance;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    theme.debugReset();
  });
  tearDown(theme.debugReset);

  testWidgets('light until the student picks something', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await theme.load();
    expect(theme.choice, AppThemeChoice.light);
    expect(theme.isDark, isFalse);
  });

  testWidgets('the choice is kept for the next start', (tester) async {
    await theme.choose(AppThemeChoice.dark);
    expect(theme.isDark, isTrue);
    theme.debugReset();
    await theme.load();
    expect(theme.choice, AppThemeChoice.dark);
    expect(theme.isDark, isTrue);
  });

  testWidgets('an unknown saved value is light', (tester) async {
    SharedPreferences.setMockInitialValues({'app_theme': 'sepia'});
    await theme.load();
    expect(theme.choice, AppThemeChoice.light);
  });

  // Tehran is 3:30 ahead of UTC, so 06:00 there is 02:30 UTC and 18:00 is 14:30.
  test('day is 06:00 to 18:00 in Tehran', () {
    expect(isDaytime(DateTime.utc(2026, 12, 27, 2, 29)), isFalse);
    expect(isDaytime(DateTime.utc(2026, 12, 27, 2, 30)), isTrue);
    expect(isDaytime(DateTime.utc(2026, 12, 27, 14, 29)), isTrue);
    expect(isDaytime(DateTime.utc(2026, 12, 27, 14, 30)), isFalse);
    expect(untilDayChange(DateTime.utc(2026, 12, 27, 14, 0)), const Duration(minutes: 30));
    expect(untilDayChange(DateTime.utc(2026, 12, 27, 14, 30)), const Duration(hours: 12));
    expect(untilDayChange(DateTime.utc(2026, 12, 27, 22, 30)), const Duration(hours: 4));
  });

  testWidgets('smart turns dark at 18:00 and light at 06:00 while the app is open', (tester) async {
    var clock = DateTime.utc(2026, 12, 27, 14, 0);
    theme.now = () => clock;
    Future<void> pass(Duration d) async {
      clock = clock.add(d);
      await tester.pump(d);
    }

    await theme.choose(AppThemeChoice.smart);
    expect(theme.isDark, isFalse);
    await pass(const Duration(minutes: 29));
    expect(theme.isDark, isFalse);
    await pass(const Duration(minutes: 2));
    expect(theme.isDark, isTrue);
    await pass(const Duration(hours: 12));
    expect(theme.isDark, isFalse);
    // A fixed choice stays put when evening comes.
    await theme.choose(AppThemeChoice.light);
    await pass(const Duration(hours: 13));
    expect(theme.isDark, isFalse);
  });

  testWidgets('smart looks at the clock again when the app comes back', (tester) async {
    var clock = DateTime.utc(2026, 12, 27, 14, 0);
    theme.now = () => clock;
    await theme.load();
    await theme.choose(AppThemeChoice.smart);
    clock = DateTime.utc(2026, 12, 27, 20);
    theme.didChangeAppLifecycleState(AppLifecycleState.resumed);
    expect(theme.isDark, isTrue);
    theme.debugReset();
  });

  testWidgets('switching while running looks the same as starting in that theme, and keeps the state',
      (tester) async {
    Future<Uint8List> fresh(bool dark) async {
      await tester.pumpWidget(const SizedBox());
      theme.debugReset();
      ThemeColor.isDark = dark;
      await tester.pumpWidget(_app());
      await tester.tap(find.text('taps 0'));
      await tester.pumpAndSettle();
      return _pixels(tester);
    }

    final dark = await fresh(true);
    final light = await fresh(false);
    expect(dark, isNot(equals(light)));

    await theme.choose(AppThemeChoice.dark);
    await tester.pumpAndSettle();
    expect(find.text('taps 1'), findsOneWidget);
    expect(await _pixels(tester), dark);

    await theme.choose(AppThemeChoice.light);
    await tester.pumpAndSettle();
    expect(find.text('taps 1'), findsOneWidget);
    expect(await _pixels(tester), light);
  });
}

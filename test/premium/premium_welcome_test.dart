import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/presentation/screens/premium/premium_welcome_screen.dart';

import '../tasks/support/app_fonts.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('after payment: the end date, then back to where the student was', (tester) async {
    tester.view.physicalSize = const Size(390, 844) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(RepaintBoundary(
      key: const Key('shot'),
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => PremiumWelcomeScreen.show(context, until: DateTime(2026, 3, 21, 12)),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('اشتراک ویژهٔ شما فعال شد'), findsOneWidget);
    // 21 March 2026 is 1 Farvardin 1405.
    expect(find.textContaining('فروردین'), findsOneWidget);
    expect(find.text('دیدن گزارش'), findsOneWidget);

    const dir = String.fromEnvironment('SHOT_DIR');
    if (dir.isNotEmpty) {
      final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const Key('shot')));
      final bytes = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      });
      File('$dir/premium_welcome.png').writeAsBytesSync(bytes!);
    }

    await tester.tap(find.byKey(const ValueKey('welcome-done')));
    await tester.pumpAndSettle();
    expect(find.byType(PremiumWelcomeScreen), findsNothing);
    expect(find.text('open'), findsOneWidget);
  });
}

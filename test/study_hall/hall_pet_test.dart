import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/study_hall/hall_mochi.dart';
import 'package:simo_learn/features/study_hall/hall_pet_moves.dart';
import 'package:simo_learn/presentation/screens/study_hall/hall_pet_view.dart';

/// Companions that move: breath, blinks, habits, and the jump of a tap.
/// SCREENSHOT_DIR=... also writes frames of all of them (pets_000.png…).
void main() {
  final pets = [for (final i in hallWardrobe[HallSlot.pet]!) if (i.id != 'none') i];

  test('every pose is gentle, joins its loop and moves without jerks', () {
    for (final id in [...pets.map((p) => p.id), 'someone_new']) {
      for (final calm in [false, true]) {
        var last = hallPetPose(id, 0, calm: calm);
        for (var i = 1; i <= 12 * 60; i++) {
          final p = hallPetPose(id, i / 60, calm: calm);
          final why = '$id at ${i / 60}';
          expect(p.dy, inInclusiveRange(-16, .01), reason: why);
          expect(p.dx.abs(), lessThan(5), reason: why);
          expect(p.angle.abs(), lessThan(.2), reason: why);
          expect(p.sx, inInclusiveRange(.85, 1.15), reason: why);
          expect(p.sy, inInclusiveRange(.8, 1.15), reason: why);
          expect((p.dy - last.dy).abs(), lessThan(4), reason: why);
          expect((p.angle - last.angle).abs(), lessThan(.05), reason: why);
          last = p;
        }
      }
    }
    for (final p in pets) {
      for (var i = 0; i < 12 * 20; i++) {
        final calm = hallPetPose(p.id, i / 20, calm: true);
        expect(calm.angle, 0, reason: 'the timer runs: no habits');
      }
    }
    expect(hallPetJoyPose(0).dy.abs() + hallPetJoyPose(1).dy.abs(), closeTo(0, .001));
  });

  test('all but the fox and the robot can shut their eyes', () {
    for (final p in pets) {
      final shut = hallPetBlink(p.top);
      if (p.id == 'fox' || p.id == 'robot') {
        expect(shut, isNull, reason: p.id);
      } else {
        expect(RegExp('stroke-width="2.6" fill="none"').allMatches(shut!).length - RegExp('stroke-width="2.6" fill="none"').allMatches(p.top).length, 2,
            reason: '${p.id} has two eyes');
      }
    }
  });

  Future<void> pump(WidgetTester tester, {bool alive = true, bool greets = false, bool reduced = false, HallItem? pet}) => tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: Center(child: HallPetView(pet: pet ?? pets.first, size: 120, alive: alive, greets: greets)),
        ),
      ));
  Finder hearts() => find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == '_HeartsPainter');

  testWidgets('a tap makes it jump with hearts, then it goes on', (tester) async {
    await pump(tester);
    expect(tester.hasRunningAnimations, isTrue);
    expect(hearts(), findsNothing);
    await tester.tap(find.byKey(const ValueKey('pet-tap')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(hearts(), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump();
    expect(hearts(), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('battery saver and reduced motion keep it still', (tester) async {
    await pump(tester, alive: false);
    await tester.pumpAndSettle();
    await pump(tester, reduced: true);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pet-tap')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(hearts(), findsNothing);
  });

  testWidgets('in the wardrobe it greets once for each pick', (tester) async {
    await pump(tester, alive: false, greets: true);
    await tester.pump(const Duration(milliseconds: 200));
    expect(hearts(), findsOneWidget);
    await tester.pumpAndSettle();
    expect(hearts(), findsNothing);
    await pump(tester, alive: false, greets: true, pet: pets[1]);
    await tester.pump(const Duration(milliseconds: 200));
    expect(hearts(), findsOneWidget);
    await tester.pumpAndSettle();
  });

  final shotDir = Platform.environment['SCREENSHOT_DIR'];
  testWidgets('frames of all companions', skip: shotDir == null, (tester) async {
    tester.view
      ..physicalSize = const Size(7 * 130, 3 * 150)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(RepaintBoundary(
      key: const ValueKey('shot'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: ColoredBox(
          color: const Color(0xFFFFE9C4),
          child: Wrap(children: [
            for (final p in pets) Padding(padding: const EdgeInsets.fromLTRB(5, 25, 5, 5), child: HallPetView(pet: p, size: 120)),
          ]),
        ),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 800)));
    await tester.pump();
    final b = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
    for (var f = 0; f < 150; f++) {
      if (f == 125) {
        for (final e in find.byKey(const ValueKey('pet-tap')).evaluate().toList()) {
          (e.widget as GestureDetector).onTap!();
        }
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 80));
      await tester.runAsync(() async {
        final image = await b.toImage(pixelRatio: 1);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$shotDir/pets_${'$f'.padLeft(3, '0')}.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
    }
    await tester.pumpWidget(const SizedBox());
  });
}

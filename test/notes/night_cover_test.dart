import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/presentation/screens/notes/night_cover.dart';
import 'package:simo_learn/presentation/screens/notes/pastel_cover.dart';
import 'package:simo_learn/utils/theme_color.dart';

import '../tasks/support/app_fonts.dart';

void main() {
  setUpAll(loadAppFonts);
  final was = ThemeColor.isDark;
  setUp(() => ThemeColor.isDark = true);
  tearDown(() => ThemeColor.isDark = was);

  test('every pastel cover has its own three scenes, and a name keeps its scene', () {
    expect(NightScene.values.length, PastelDesign.values.length * NightScene.perCover);
    final all = <NightScene>{};
    for (final d in PastelDesign.values) {
      final mine = {for (var i = 0; i < 60; i++) nightScene(d, 'درس $i')};
      expect(mine, NightScene.values.skip(d.index * 3).take(3).toSet());
      expect(nightScene(d, 'فیزیک'), nightScene(d, 'فیزیک'));
      all.addAll(mine);
    }
    expect(all, NightScene.values.toSet());
  });

  testWidgets('every scene paints', (tester) async {
    tester.view.physicalSize = const Size(1300, 1750);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: RepaintBoundary(
        child: ColoredBox(
          color: const Color(0xFF0E1222),
          child: Wrap(spacing: 36, runSpacing: 34, children: [
            for (final (i, d) in PastelDesign.values.indexed)
              for (var k = 0; k < 3; k++)
                BookCover(
                  cover: d.preset,
                  title: 'درس',
                  subject: 'دفتر',
                  width: 180,
                  seed: [for (var n = 0; n < 60; n++) '$n'].firstWhere((s) => nightScene(d, s).index == i * 3 + k),
                ),
          ]),
        ),
      ),
    ));
    expect(tester.takeException(), isNull);
    expect(find.byType(BookCover), findsNWidgets(30));
    const dir = String.fromEnvironment('SHOT_DIR');
    if (dir.isEmpty) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$dir/night-covers.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
  });
}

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

  test('every cover design has its own five scenes, and a name keeps its scene', () {
    expect(NightScene.values.length, PastelDesign.values.length * NightScene.perCover);
    expect(NightScene.values.length, 50);
    final all = <NightScene>{};
    for (final d in PastelDesign.values) {
      final mine = {for (var i = 0; i < 200; i++) nightScene(d, 'درس $i')};
      expect(mine, NightScene.family(d.index).toSet());
      expect(nightScene(d, 'فیزیک'), nightScene(d, 'فیزیک'));
      all.addAll(mine);
    }
    expect(all, NightScene.values.toSet());
  });

  for (final dark in [false, true]) {
    testWidgets('every scene paints, ${dark ? 'night' : 'day'}', (tester) async {
      ThemeColor.isDark = dark;
      tester.view.physicalSize = const Size(2124, 1370);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            child: ColoredBox(
              color: dark ? const Color(0xFF0E1222) : const Color(0xFFF6F5F2),
              child: Wrap(
                spacing: 36,
                runSpacing: 34,
                children: [
                  for (final d in PastelDesign.values)
                    for (final scene in NightScene.family(d.index))
                      BookCover(
                        cover: d.preset,
                        title: 'درس',
                        subject: 'دفتر',
                        width: 180,
                        seed: [for (var n = 0; n < 200; n++) '$n'].firstWhere((s) => nightScene(d, s) == scene),
                      ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(BookCover), findsNWidgets(50));
      expect(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is NightCoverPainter), findsNWidgets(50));
      const dir = String.fromEnvironment('SHOT_DIR');
      if (dir.isEmpty) return;
      final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$dir/covers-${dark ? 'night' : 'day'}.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
    });
  }
}

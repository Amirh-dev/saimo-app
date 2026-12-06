import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:simo_learn/features/study_hall/hall_avatar.dart';
import 'package:simo_learn/features/study_hall/hall_mochi.dart';
import 'package:simo_learn/presentation/screens/study_hall/hall_item_picture.dart';

import '../tasks/support/app_fonts.dart';

/// Every wardrobe item on a plain Mochi, one sheet per tab, for checking the
/// drawings by eye: SCREENSHOT_DIR=... flutter test test/study_hall/wardrobe_gallery_test.dart
void main() {
  final shotDir = Platform.environment['SCREENSHOT_DIR'];
  testWidgets('wardrobe gallery', skip: shotDir == null, (tester) async {
    await tester.runAsync(loadAppFonts);
    const base = HallMochi(color: 1, hair: 'quiff', outfit: 'tee', acc: 'none');
    final sheets = <String, List<(String, String)>>{
      for (final s in HallSlot.values)
        s.name: [
          for (final i in hallWardrobe[s]!)
            ('${i.name} ${i.hours}', hallMochiSvg(base.wear(s, i.id), viewBox: switch (s) { HallSlot.wrist => '-72 -86 144 84', HallSlot.skin => '-92 -204 184 202', _ => '-84 -198 168 196' })),
        ],
      'haircolor': [
        for (var c = 0; c < hallMochiHairColors.length; c++)
          for (final h in const ['quiff', 'wavy'])
            ('$c $h', hallMochiSvg(base.copyWith(hair: h, hairColor: c, face: {'moustache'}), viewBox: '-84 -198 168 196')),
      ],
      'face': [
        for (final g in hallFaceGroups)
          for (final s in g.styles) ('${g.name} ${s.name}', hallMochiSvg(base.copyWith(hair: 'none', face: {s.id}), viewBox: '-56 -126 112 108')),
        for (final (mood, face) in const [
          ('normal', {'handlebar', 'longbeard', 'thickbrows'}),
          ('focus', {'walrus', 'serious', 'goatee'}),
          ('happy', {'wing', 'archbrows'}),
          ('normal', {'fulllashes', 'archbrows'}),
          ('normal', {'pencil', 'chinstrap', 'serious'}),
          ('normal', {'stubble', 'brows'}),
        ])
          (mood, hallMochiSvg(base.copyWith(hairColor: 2, face: face), mood: mood, viewBox: '-84 -198 168 196')),
      ],
    };
    for (final MapEntry(key: name, value: tiles) in sheets.entries) {
      final rows = (tiles.length / 5).ceil();
      tester.view
        ..physicalSize = Size(5 * 150, rows * 170.0)
        ..devicePixelRatio = 1;
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(
          key: const ValueKey('shot'),
          child: ColoredBox(
            color: const Color(0xFFFFE7B0),
            child: Wrap(children: [
              for (final (label, svg) in tiles)
                SizedBox(
                  width: 150,
                  height: 170,
                  child: Column(children: [
                    Expanded(child: SvgPicture.string(svg)),
                    Text(label, style: const TextStyle(fontSize: 12)),
                  ]),
                ),
            ]),
          ),
        ),
      ));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
      await tester.pump();
      final b = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
      final png = await tester.runAsync(() async {
        final image = await b.toImage(pixelRatio: 1);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        return data!.buffer.asUint8List();
      });
      File('$shotDir/gallery_$name.png').writeAsBytesSync(png!);
    }
    // Each item alone, zoomed to fit (as the unlock moment shows it).
    final all = [
      for (final s in HallSlot.values)
        for (final i in hallWardrobe[s]!)
          if (i.id != 'none') (s, i),
    ];
    final rows = (all.length / 10).ceil();
    tester.view
      ..physicalSize = Size(10 * 110, rows * 126.0)
      ..devicePixelRatio = 1;
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(
        key: const ValueKey('shot'),
        child: ColoredBox(
          color: const Color(0xFF10111F),
          child: Wrap(children: [
            for (final (s, i) in all)
              Container(
                width: 104,
                height: 120,
                margin: const EdgeInsets.all(3),
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFFFD98A)),
                child: HallItemPicture(slot: s, item: i),
              ),
          ]),
        ),
      ),
    ));
    for (var k = 0; k < 6; k++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
      await tester.pump();
    }
    final b = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
    final png = await tester.runAsync(() async {
      final image = await b.toImage(pixelRatio: 1);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    File('$shotDir/gallery_alone.png').writeAsBytesSync(png!);
    tester.view.reset();
  });
}

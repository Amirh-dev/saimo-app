import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/study_hall/hall_avatar.dart';
import 'package:simo_learn/features/study_hall/hall_feeling.dart';
import 'package:simo_learn/features/study_hall/hall_feelings.dart';
import 'package:simo_learn/features/study_hall/hall_mochi.dart';

import '../tasks/support/app_fonts.dart';

void main() {
  final noon = DateTime.utc(2026, 12, 28, 8, 30);

  test('the hall day turns at 05:00 Tehran', () {
    expect(hallDayKey(DateTime.utc(2026, 12, 28, 1, 29)), '2026-12-27');
    expect(hallDayKey(DateTime.utc(2026, 12, 28, 1, 30)), '2026-12-28');
  });

  test('a mood lasts its own day, survives saving, and an unknown one is not drawn', () {
    const m = HallMochi(feeling: 'sad', feelingDay: '2026-12-28');
    expect(m.feelingAt(noon)?.name, 'غمگین');
    expect(m.feelingAt(noon.add(const Duration(days: 1))), isNull);
    expect(m.copyWith(feeling: 'later').feelingAt(noon), isNull);
    final back = HallMochi.fromJson(jsonDecode(jsonEncode(m.toJson())) as Map<String, dynamic>);
    expect(back, m);
    // Changing clothes keeps it.
    expect(m.wear(HallSlot.hair, 'none').feelingAt(noon)?.id, 'sad');
    expect(const HallMochi().toJson().containsKey('feeling'), isFalse);
  });

  test('everybody sees it: the face of the whole character, not of far silhouettes', () {
    const a = HallAvatar(mochi: HallMochi(feeling: 'love', feelingDay: '2026-12-28'));
    final heart = hallFeeling('love')!.eyes;
    expect(hallAvatarSvg(a, now: noon), contains(heart));
    expect(hallAvatarSvg(a, now: noon, mood: 'happy'), contains(heart));
    expect(hallAvatarSvg(a, now: noon.add(const Duration(days: 1))), isNot(contains(heart)));
    expect(hallAvatarSvg(a, now: noon, silhouette: '#8A6432'), isNot(contains('#F03E63')));
  });

  final shotDir = Platform.environment['SCREENSHOT_DIR'];
  testWidgets('moods with premium skins and face add-ons', skip: shotDir == null, (tester) async {
    await tester.runAsync(loadAppFonts);
    final skins = [for (final i in hallWardrobe[HallSlot.skin]!) if (i.id != 'none') i.id];
    final looks = <HallMochi>[
      const HallMochi(acc: 'glasses', face: {'beard', 'moustache', 'thickbrows'}),
      const HallMochi(hair: 'long', face: {'lashes', 'brows'}),
      for (final s in skins) HallMochi(skin: s),
    ];
    const cols = 14;
    final tiles = [
      for (final f in hallFeelings) hallAvatarSvg(HallAvatar(mochi: looks[0].copyWith(feeling: f.id, feelingDay: '2026-12-28')), now: noon),
      for (final f in hallFeelings) hallAvatarSvg(HallAvatar(mochi: looks[1].copyWith(feeling: f.id, feelingDay: '2026-12-28')), now: noon),
      for (final (i, l) in looks.skip(2).indexed)
        for (final f in [hallFeelings[i % 12], hallFeelings[(i + 5) % 12]])
          hallAvatarSvg(HallAvatar(mochi: l.copyWith(feeling: f.id, feelingDay: '2026-12-28')), now: noon),
    ];
    tester.view
      ..physicalSize = Size(cols * 110, (tiles.length / cols).ceil() * 110)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: RepaintBoundary(
        key: const ValueKey('shot'),
        child: ColoredBox(
          color: const Color(0xFFFFE7B0),
          child: Wrap(children: [for (final t in tiles) SizedBox(width: 110, height: 110, child: SvgPicture.string(t))]),
        ),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 2)));
    await tester.pump();
    await tester.runAsync(() async {
      final b = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
      final bytes = await (await b.toImage(pixelRatio: 1.2)).toByteData(format: ui.ImageByteFormat.png);
      File('$shotDir/mood_skins.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  });
}

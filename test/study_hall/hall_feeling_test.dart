import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/study_hall/hall_avatar.dart';
import 'package:simo_learn/features/study_hall/hall_feeling.dart';
import 'package:simo_learn/features/study_hall/hall_feelings.dart';
import 'package:simo_learn/features/study_hall/hall_mochi.dart';
import 'package:simo_learn/features/study_hall/hall_mood_face.dart';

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

  test('every mood has its own sentence, for others and for you', () {
    for (final f in hallFeelings) {
      expect(f.sentence(), isNot('امروز ${f.name}'), reason: f.id);
      expect(f.sentence(me: true), isNot(f.sentence()), reason: f.id);
    }
  });

  test('everybody sees it: the face of the whole character, not of far silhouettes', () {
    const a = HallAvatar(mochi: HallMochi(feeling: 'love', feelingDay: '2026-12-28'));
    final heart = hallFeeling('love')!.eyes;
    expect(hallAvatarSvg(a, now: noon), contains(heart));
    expect(hallAvatarSvg(a, now: noon, mood: 'happy'), contains(heart));
    expect(hallAvatarSvg(a, now: noon.add(const Duration(days: 1))), isNot(contains(heart)));
    expect(hallAvatarSvg(a, now: noon, silhouette: '#8A6432'), isNot(contains('#F03E63')));
  });

  // Changed pixels between the plain face and each mood, on 120×172.
  testWidgets('every character shows every mood', (tester) async {
    await tester.runAsync(() async {
      Future<Uint8List> pixels(HallMochi m, HallFeeling? f) async {
        final info = await vg.loadPicture(SvgStringLoader(hallMochiSvg(m, feeling: f)), null);
        final image = await info.picture.toImage(120, 172);
        return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
      }

      // Eyes above, mouth below; the signs beside the face do not count.
      Future<(int, int)> changed(HallMochi m, HallFeeling f) async {
        final a = await pixels(m, null), b = await pixels(m, f);
        var eyes = 0, mouth = 0;
        for (var y = 80; y < 130; y++) {
          for (var x = 28; x < 92; x++) {
            final i = (y * 120 + x) * 4;
            if ((a[i] - b[i]).abs() + (a[i + 1] - b[i + 1]).abs() + (a[i + 2] - b[i + 2]).abs() < 90) continue;
            y < 109 ? eyes++ : mouth++;
          }
        }
        return (eyes, mouth);
      }

      final looks = [
        for (final i in hallWardrobe[HallSlot.skin]!) if (i.id != 'none') const HallMochi().wear(HallSlot.skin, i.id),
        for (final id in const ['shades', 'heartglasses', 'holo']) const HallMochi().wear(HallSlot.acc, id),
      ];
      final weak = <String>[];
      for (final m in looks) {
        for (final id in const ['love', 'excited', 'sad', 'angry', 'surprised']) {
          final (eyes, mouth) = await changed(m, hallFeeling(id)!);
          if (eyes < 25 || (id != 'love' && mouth < 12)) weak.add('${m.skin}/${m.acc} $id: $eyes, $mouth');
        }
      }
      expect(weak, isEmpty);
    });
  });

  test('the parts a covered face leaves out are still in the drawings', () {
    final covered = {
      for (final i in hallWardrobe[HallSlot.skin]!) if (hallMoodFace(i, hallFeeling('love')!) != null) i.id: i
    };
    expect(covered.length, 33);
    for (final i in covered.values) {
      expect(hallMoodFace(i, hallFeeling('sad')!)!.top, isNot(contains(i.top)), reason: i.id);
    }
    // No mood: drawn as before.
    expect(hallMochiElements(const HallMochi().wear(HallSlot.skin, 'king')), contains(hallItem(HallSlot.skin, 'king')!.top.substring(0, 60)));
  });

  final shotDir = Platform.environment['SCREENSHOT_DIR'];
  testWidgets('sheet of the covered characters', skip: shotDir == null, (tester) async {
    await tester.runAsync(() async {
      final looks = [
        for (final i in hallWardrobe[HallSlot.skin]!) if (hallMoodFace(i, hallFeelings.first) != null) const HallMochi().wear(HallSlot.skin, i.id),
        for (final id in const ['shades', 'heartglasses', 'holo']) const HallMochi().wear(HallSlot.acc, id),
      ];
      const cell = 110.0;
      final rec = ui.PictureRecorder();
      final c = Canvas(rec)..drawColor(Colors.white, BlendMode.src);
      for (var r = 0; r < looks.length; r++) {
        final moods = [null, ...hallFeelings];
        for (var k = 0; k < moods.length; k++) {
          final info = await vg.loadPicture(SvgStringLoader(hallMochiSvg(looks[r], viewBox: '-90 -170 180 172', feeling: moods[k])), null);
          c.save();
          c.translate((r ~/ 18) * (13 * cell + 20) + k * cell, (r % 18) * cell);
          c.scale(cell / 180);
          c.drawPicture(info.picture);
          c.restore();
        }
      }
      final image = await rec.endRecording().toImage((26 * cell + 20).round(), (18 * cell).round());
      File('$shotDir/skin_moods.png').writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  });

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

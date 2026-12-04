import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/presentation/screens/notes/own/box_draw_screen.dart';

import '../tasks/support/app_fonts.dart';

/// «روی عکس بپوشون»: the first-time tutorial, sticking, selecting, moving,
/// resizing and deleting برچسب‌ها with undo, the card-type toggle, preview.

const _m = ReviewMask(x: 5, y: 6, w: 26, h: 11, target: false, label: 'هسته');
const _m2 = ReviewMask(x: 59, y: 8, w: 36, h: 11, target: false);

void main() {
  setUpAll(loadAppFonts);
  setUpAll(() => BoxDrawScreen.still = true);

  Future<void> shoot(WidgetTester tester, String name) async {
    const dir = String.fromEnvironment('SHOT_DIR');
    if (dir.isEmpty) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    File('$dir/box-$name.png').writeAsBytesSync(bytes!);
  }

  /// Opens the screen from a host page; the pushed result lands in [out].
  Future<List<BoxDrawResult?>> open(WidgetTester tester, {bool seen = true, List<ReviewMask> initial = const [], bool askMode = true}) async {
    SharedPreferences.setMockInitialValues({if (seen) BoxDrawScreen.tutorialKey: true});
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final out = <BoxDrawResult?>[];
    await tester.pumpWidget(MaterialApp(
      builder: (_, child) => RepaintBoundary(child: Directionality(textDirection: TextDirection.rtl, child: child!)),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async => out.add(await Navigator.of(context).push<BoxDrawResult>(MaterialPageRoute(
                builder: (_) => BoxDrawScreen(imageUrl: '', initial: initial, askMode: askMode, picture: demoCellPicture()),
              ))),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return out;
  }

  /// The picture's rect on screen.
  Rect picture(WidgetTester tester) => tester.getRect(find.byKey(BoxDrawScreen.canvasKey));

  Offset at(WidgetTester tester, double xPct, double yPct) {
    final r = picture(tester);
    return Offset(r.left + r.width * xPct / 100, r.top + r.height * yPct / 100);
  }

  test('one card per place, or one card asking them all', () {
    final per = occlusionCards([_m, _m2], together: false);
    expect(per.length, 2);
    expect(per[0].map((m) => m.target), [true, false]);
    expect(per[1].map((m) => m.target), [false, true]);
    expect(per[0][0].label, 'هسته');
    final all = occlusionCards([_m, _m2], together: true);
    expect(all.single.every((m) => m.target), isTrue);
    expect(occlusionCards(const [], together: true), isEmpty);
    final json = CardDraft.occlusion(image: 'own/x.webp', masks: per[1]).toJson();
    expect((json['masks'] as List).map((m) => m['target']), [false, true]);
  });

  testWidgets('the first visit shows the tutorial once; «؟» brings it back', (tester) async {
    await open(tester, seen: false);
    expect(find.text('جاهایی که باید یادت بمونه رو بپوشون'), findsOneWidget);
    await shoot(tester, 'tutorial-1');
    await tester.tap(find.text('بعدی'));
    await tester.pumpAndSettle();
    expect(find.text('برچسب رو درست کن'), findsOneWidget);
    await shoot(tester, 'tutorial-2');
    await tester.tap(find.text('بعدی'));
    await tester.pumpAndSettle();
    expect(find.text('موقع مرور این‌طوری می‌پرسه'), findsOneWidget);
    expect(find.text('رد کن'), findsNothing);
    await shoot(tester, 'tutorial-3');
    await tester.tap(find.text('بزن بریم'));
    await tester.pumpAndSettle();
    expect(find.text('موقع مرور این‌طوری می‌پرسه'), findsNothing);
    expect((await SharedPreferences.getInstance()).getBool(BoxDrawScreen.tutorialKey), isTrue);

    await tester.tap(find.bySemanticsLabel('راهنما'));
    await tester.pumpAndSettle();
    expect(find.text('جاهایی که باید یادت بمونه رو بپوشون'), findsOneWidget);
    await tester.tap(find.text('رد کن'));
    await tester.pumpAndSettle();
    expect(find.text('جاهایی که باید یادت بمونه رو بپوشون'), findsNothing);
  });

  testWidgets('draw, tap selects (no delete), move, resize, delete and undo', (tester) async {
    final out = await open(tester);
    expect(find.text('یه جا رو بپوشون'), findsOneWidget);
    await tester.dragFrom(at(tester, 5, 6), at(tester, 31, 17) - at(tester, 5, 6));
    await tester.pumpAndSettle();
    expect(find.text('۱ کارت بساز'), findsOneWidget);
    // A new برچسب comes selected, with its bar.
    expect(find.text('پاک'), findsOneWidget);
    expect(find.text('اسمش'), findsOneWidget);

    // Tapping empty space deselects; tapping the برچسب selects, not deletes.
    await tester.tapAt(at(tester, 50, 50));
    await tester.pumpAndSettle();
    expect(find.text('پاک'), findsNothing);
    await tester.tapAt(at(tester, 15, 11));
    await tester.pumpAndSettle();
    expect(find.text('پاک'), findsOneWidget);
    expect(find.text('۱ کارت بساز'), findsOneWidget);

    // Move it down-left by about a tenth of the picture.
    final r = picture(tester);
    await tester.dragFrom(at(tester, 15, 11), Offset(r.width * 0.1, r.height * 0.1));
    await tester.pumpAndSettle();
    // Resize from its bottom-right corner (now near 41%, 27%).
    await tester.dragFrom(at(tester, 41, 27), Offset(r.width * 0.1, 0));
    await tester.pumpAndSettle();

    // A second one, then name the first.
    await tester.dragFrom(at(tester, 59, 8), at(tester, 95, 19) - at(tester, 59, 8));
    await tester.pumpAndSettle();
    expect(find.text('۲ کارت بساز'), findsOneWidget);
    await tester.tapAt(at(tester, 25, 22));
    await tester.pumpAndSettle();
    await tester.tap(find.text('اسمش'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'هسته');
    await tester.tap(find.text('ثبت'));
    await tester.pumpAndSettle();
    expect(find.text('هسته'), findsWidgets); // on the bar now
    await shoot(tester, 'selected');

    // Delete the second; undo brings it back.
    await tester.tapAt(at(tester, 77, 13));
    await tester.pumpAndSettle();
    await tester.tap(find.text('پاک'));
    await tester.pumpAndSettle();
    expect(find.text('برچسب ۲ پاک شد'), findsOneWidget);
    expect(find.text('۱ کارت بساز'), findsOneWidget);
    await shoot(tester, 'undo');
    await tester.tap(find.text('برگردون'));
    await tester.pumpAndSettle();
    expect(find.text('۲ کارت بساز'), findsOneWidget);
    expect(find.text('برچسب ۲ پاک شد'), findsNothing);

    await tester.tap(find.text('۲ کارت بساز'));
    await tester.pumpAndSettle();
    final res = out.single!;
    expect(res.together, isFalse);
    expect(res.masks.length, 2);
    final first = res.masks[0];
    expect(first.label, 'هسته');
    expect(first.x, closeTo(15, 1.5)); // moved right... in LTR picture space: +10%
    expect(first.y, closeTo(16, 1.5));
    expect(first.w, closeTo(36, 2)); // resized: +10%
    expect(first.h, closeTo(11, 1.5));
    expect(res.masks.every((m) => !m.target), isTrue);
  });

  testWidgets('the «همه در یک کارت» switch makes one card; preview pages and «خوبه، بساز» finishes', (tester) async {
    final out = await open(tester, initial: const [_m, _m2]);
    expect(find.text('خاموش: هر برچسب یک کارت جدا (۲ کارت)'), findsOneWidget);
    expect(find.text('۲ کارت بساز'), findsOneWidget);
    await shoot(tester, 'editor');
    await tester.tap(find.text('همه در یک کارت'));
    await tester.pumpAndSettle();
    expect(find.text('۱ کارت بساز'), findsOneWidget);
    expect(find.text('یک کارت؛ همه رو با هم می‌پرسه'), findsOneWidget);
    await shoot(tester, 'editor-together');
    await tester.tap(find.text('همه در یک کارت'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('پیش‌نمایش'));
    await tester.pumpAndSettle();
    expect(find.text('پیش‌نمایش مرور'), findsOneWidget);
    expect(find.text('کارت ۱ از ۲'), findsOneWidget);
    await tester.tap(find.text('زیر «؟» چی نوشته؟'));
    await tester.pumpAndSettle();
    expect(find.text('جوابش این بود'), findsOneWidget);
    expect(find.text('هسته'), findsNWidgets(2)); // the picture's own label, and the name on the answer
    await shoot(tester, 'preview');
    await tester.fling(find.byType(PageView), const Offset(400, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('کارت ۲ از ۲'), findsOneWidget);

    await tester.tap(find.text('خوبه، بساز'));
    await tester.pumpAndSettle();
    expect(out.single!.masks.length, 2);
    expect(out.single!.together, isFalse);
  });

  testWidgets('own notes: no card-type toggle', (tester) async {
    await open(tester, initial: const [_m], askMode: false);
    expect(find.text('همه در یک کارت'), findsNothing);
    expect(find.text('۱ کارت بساز'), findsOneWidget);
  });

  testWidgets('two fingers zoom instead of drawing', (tester) async {
    await open(tester);
    final c = picture(tester).center;
    final a = await tester.startGesture(c - const Offset(20, 0), pointer: 1);
    final b = await tester.startGesture(c + const Offset(20, 0), pointer: 2);
    for (var i = 1; i <= 5; i++) {
      await a.moveTo(c - Offset(20.0 + i * 16, 0));
      await b.moveTo(c + Offset(20.0 + i * 16, 0));
      await tester.pump();
    }
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
    expect(find.text('یه جا رو بپوشون'), findsOneWidget); // nothing drawn
    final t = tester.widget<Transform>(find.byKey(BoxDrawScreen.canvasKey)).transform;
    expect(t.getMaxScaleOnAxis(), greaterThan(1.5));
  });
}

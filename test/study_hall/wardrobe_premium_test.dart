import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/premium/premium_repository.dart';
import 'package:simo_learn/features/study_hall/hall_avatar.dart';
import 'package:simo_learn/features/study_hall/hall_avatar_store.dart';
import 'package:simo_learn/features/study_hall/hall_mochi.dart';
import 'package:simo_learn/presentation/screens/study_hall/wardrobe_screen.dart';

import '../tasks/support/app_fonts.dart';

PremiumStatus _status({bool enabled = true, bool active = false}) =>
    PremiumStatus(enabled: enabled, active: active, plans: const []);

Future<void> _shot(WidgetTester tester, String name) async {
  const dir = String.fromEnvironment('SHOT_DIR');
  if (dir.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const Key('shot')));
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  File('$dir/$name.png').writeAsBytesSync(bytes!);
}

void main() {
  setUpAll(loadAppFonts);

  Future<List<WardrobeResult?>> pump(WidgetTester tester, PremiumStatus? status, {HallMochi initial = const HallMochi()}) async {
    tester.view.physicalSize = const Size(390, 844) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final results = <WardrobeResult?>[];
    await tester.pumpWidget(RepaintBoundary(
      key: const Key('shot'),
      child: MaterialApp(
        key: UniqueKey(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async => results.add(await Navigator.of(context).push<WardrobeResult>(MaterialPageRoute(
                  builder: (_) => WardrobeScreen(initial: initial, totalSeconds: 3 * 3600, loadPremium: () async => status),
                ))),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return results;
  }

  testWidgets('no skin tab while premium is not on sale', (tester) async {
    await pump(tester, _status(enabled: false));
    expect(find.byKey(const ValueKey('wardrobe-tab-skin')), findsNothing);
    await pump(tester, null);
    expect(find.byKey(const ValueKey('wardrobe-tab-skin')), findsNothing);
  });

  testWidgets('the «ویژه» tab comes first while premium is on sale', (tester) async {
    await pump(tester, _status());
    final skin = tester.getCenter(find.byKey(const ValueKey('wardrobe-tab-skin')));
    final hair = tester.getCenter(find.byKey(const ValueKey('wardrobe-tab-hair')));
    // Right to left: first is rightmost.
    expect(skin.dx, greaterThan(hair.dx));
  });

  testWidgets('a skin is tried on free, and saving it needs premium', (tester) async {
    await pump(tester, _status());
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-tab-skin')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('wardrobe-tab-skin')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-item-skin-wizard')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('wardrobe-item-skin-wizard')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('wardrobe-premium')), findsOneWidget);
    expect(find.byKey(const ValueKey('wardrobe-save')), findsNothing);
    expect(find.text('دیدن اشتراک ویژه'), findsOneWidget);
    await _shot(tester, 'wardrobe_skin_gate');
    // «برگرد» takes it off again.
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-undo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('wardrobe-undo')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('wardrobe-premium')), findsNothing);
  });

  testWidgets('with premium a skin is saved', (tester) async {
    final results = await pump(tester, _status(active: true));
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-tab-skin')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('wardrobe-tab-skin')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-item-skin-samurai')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('wardrobe-item-skin-samurai')));
    await tester.pumpAndSettle();
    await _shot(tester, 'wardrobe_skin_premium');
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('wardrobe-save')));
    await tester.pumpAndSettle();
    expect(results.single!.look!.skin, 'samurai');
    // A legendary one still needs its hours.
    await pump(tester, _status(active: true));
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-tab-skin')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('wardrobe-tab-skin')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('wardrobe-item-skin-legend_wizard')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('wardrobe-item-skin-legend_wizard')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('wardrobe-locked')), findsOneWidget);
  });

  test('the phone drops a premium skin the server no longer serves', () async {
    SharedPreferences.setMockInitialValues({});
    final store = HallAvatarStore.instance..reset();
    final mine = HallAvatar.fallback.copyWith(mochi: const HallMochi().wear(HallSlot.skin, 'wizard'));
    await store.save(mine);
    await store.syncWith(HallAvatar.fallback.copyWith(mochi: const HallMochi()), (_) async {});
    expect(store.avatar.look.skin, 'none');

    // Renewed: the server serves the skin again and the phone wears it.
    await store.syncWith(HallAvatar.fallback.copyWith(mochi: const HallMochi().wear(HallSlot.skin, 'wizard')), (_) async {});
    expect(store.avatar.look.skin, 'wizard');

    // A free look that differs is the phone's own business, not the server's.
    await store.save(HallAvatar.fallback.copyWith(mochi: const HallMochi(hair: 'quiff')));
    await store.syncWith(HallAvatar.fallback.copyWith(mochi: const HallMochi()), (_) async {});
    expect(store.avatar.look.hair, 'quiff');
    store.reset();
  });
}

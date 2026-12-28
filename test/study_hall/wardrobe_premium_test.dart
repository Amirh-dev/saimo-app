import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart' show GraphQLRawException;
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

  Future<List<WardrobeResult?>> pump(WidgetTester tester, PremiumStatus? status, {HallMochi initial = const HallMochi(), int hours = 3}) async {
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
                  builder: (_) => WardrobeScreen(initial: initial, totalSeconds: hours * 3600, loadPremium: () async => status),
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

  /// Item ids of [slot] in the order the grid shows them.
  List<String> order(WidgetTester tester, String slot) => [
        for (final w in tester.widgetList(find.byWidgetPredicate(
            (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('wardrobe-item-$slot-'))))
          (w.key! as ValueKey<String>).value.substring('wardrobe-item-$slot-'.length),
      ];

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
  }

  testWidgets('famous people have their own tab, right after «ویژه»', (tester) async {
    final results = await pump(tester, _status(active: true));
    expect(find.text('مشاهیر'), findsOneWidget);
    double x(String tab) => tester.getCenter(find.byKey(ValueKey('wardrobe-tab-$tab'))).dx;
    expect(x('skin'), greaterThan(x('famous')));
    expect(x('famous'), greaterThan(x('hair')));

    await tapKey(tester, 'wardrobe-tab-skin');
    expect(order(tester, 'skin').where((id) => id.startsWith('famous_')), isEmpty);
    expect(order(tester, 'skin').length, 56);
    await tapKey(tester, 'wardrobe-tab-famous');
    final famous = order(tester, 'skin');
    expect(famous.length, 28);
    expect(famous.first, 'none');
    expect(famous.skip(1).every((id) => id.startsWith('famous_')), isTrue);

    await tapKey(tester, 'wardrobe-item-skin-famous_avicenna');
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, 900));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pumpAndSettle();
    await _shot(tester, 'wardrobe_famous');
    await tapKey(tester, 'wardrobe-save');
    expect(results.single!.look!.skin, 'famous_avicenna');
  });

  testWidgets('a famous person is tried on free, and saving needs premium', (tester) async {
    await pump(tester, _status());
    await tapKey(tester, 'wardrobe-tab-famous');
    await tapKey(tester, 'wardrobe-item-skin-famous_curie');
    expect(find.byKey(const ValueKey('wardrobe-premium')), findsOneWidget);
    expect(find.byKey(const ValueKey('wardrobe-save')), findsNothing);
    await tapKey(tester, 'wardrobe-undo');
    expect(find.byKey(const ValueKey('wardrobe-premium')), findsNothing);
  });

  testWidgets('famous people say their hours, with and without premium, and are not legendary', (tester) async {
    Finder on(String id, String text) =>
        find.descendant(of: find.byKey(ValueKey('wardrobe-item-skin-famous_$id')), matching: find.textContaining(text));
    await pump(tester, _status());
    await tapKey(tester, 'wardrobe-tab-famous');
    final shown = order(tester, 'skin').skip(1).map((id) => hallItem(HallSlot.skin, id)!.hours).toList();
    expect(shown, [...shown]..sort());
    expect(on('einstein', '۱۰۰۰'), findsOneWidget);
    await tapKey(tester, 'wardrobe-item-skin-famous_einstein');
    expect(find.textContaining('این آیتم با اشتراک ویژه و ۱۰۰۰ ساعت مطالعه باز می‌شود'), findsOneWidget);
    expect(find.textContaining('افسانه‌ای'), findsNothing);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pumpAndSettle();
    await _shot(tester, 'wardrobe_famous_hours');

    await tester.pumpWidget(const SizedBox());
    await pump(tester, _status(active: true));
    await tapKey(tester, 'wardrobe-tab-famous');
    expect(on('einstein', '۱۰۰۰'), findsOneWidget);
    await tapKey(tester, 'wardrobe-item-skin-famous_einstein');
    expect(find.byKey(const ValueKey('wardrobe-save')), findsNothing);
  });

  testWidgets('one free item, one premium, in turn', (tester) async {
    await pump(tester, _status());
    final hair = order(tester, 'hair');
    expect(hair.first, 'none');
    bool paid(String id) => hallItem(HallSlot.hair, id)!.premium;
    for (var k = 1; k <= 24; k++) {
      expect(paid(hair[k]), k.isEven, reason: hair[k]);
    }
    expect(hair.length, 30);
    expect(hair.toSet().length, 30);
    for (final s in ['hair', 'outfit', 'hat', 'acc', 'pet', 'wrist', 'tattoo']) {
      await tapKey(tester, 'wardrobe-tab-$s');
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pumpAndSettle();
      await _shot(tester, 'wardrobe_mix_$s');
    }
  });

  testWidgets('off sale there are no premium items, no companions', (tester) async {
    await pump(tester, _status(enabled: false));
    expect(order(tester, 'hair').length, 18);
    expect(find.byKey(const ValueKey('wardrobe-tab-pet')), findsNothing);
  });

  testWidgets('premium hair is tried on, asks for premium, and gives the hat back', (tester) async {
    await pump(tester, _status(), initial: const HallMochi(hat: 'cap'));
    await tapKey(tester, 'wardrobe-item-hair-fire');
    expect(find.byKey(const ValueKey('wardrobe-premium')), findsOneWidget);
    expect(find.text('آیتم ویژه'), findsOneWidget);
    expect(find.textContaining('۸۰۰ ساعت مطالعه'), findsOneWidget);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
    await _shot(tester, 'wardrobe_item_gate');
    await tapKey(tester, 'wardrobe-undo');
    expect(find.byKey(const ValueKey('wardrobe-premium')), findsNothing);
    // Back to the saved look: nothing to save.
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('wardrobe-save'))).onPressed, isNull);
  });

  testWidgets('with premium a companion and a bracelet are saved, and covered arms are explained', (tester) async {
    final results = await pump(tester, _status(active: true), initial: const HallMochi(outfit: 'teacup'), hours: 400);
    await tapKey(tester, 'wardrobe-tab-pet');
    await tapKey(tester, 'wardrobe-item-pet-fox');
    await tapKey(tester, 'wardrobe-tab-wrist');
    expect(find.byKey(const ValueKey('wardrobe-arms-covered')), findsOneWidget);
    await tapKey(tester, 'wardrobe-item-wrist-rune');
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
    await _shot(tester, 'wardrobe_pet_saved');
    await tapKey(tester, 'wardrobe-save');
    expect(results.single!.look!.pet, 'fox');
    expect(results.single!.look!.wrist, 'rune');
  });

  testWidgets('with premium the hours still lock an item, and its tile shows both', (tester) async {
    await pump(tester, _status(active: true), hours: 320);
    for (final s in ['hair', 'pet', 'hat']) {
      await tapKey(tester, 'wardrobe-tab-$s');
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pumpAndSettle();
      await _shot(tester, 'wardrobe_hours_$s');
    }
    await tapKey(tester, 'wardrobe-item-hat-dragon');
    expect(find.byKey(const ValueKey('wardrobe-locked')), findsOneWidget);
    expect(find.byKey(const ValueKey('wardrobe-premium')), findsNothing);
    expect(find.text('۶۸۰ ساعت دیگه باز می‌شه'), findsOneWidget);
    final tile = find.byKey(const ValueKey('wardrobe-item-hat-dragon'));
    final gold = tester.getRect(find.descendant(of: tile, matching: find.text('ویژه')));
    final time = tester.getRect(find.descendant(of: tile, matching: find.text('۱۰۰۰ ساعت')));
    expect(gold.overlaps(time), isFalse);
    await _shot(tester, 'wardrobe_hours_locked');
  });

  test('the phone drops a premium skin the server no longer serves', () async {
    SharedPreferences.setMockInitialValues({});
    final store = HallAvatarStore.instance..reset();
    final mine = HallAvatar.fallback.copyWith(mochi: const HallMochi().wear(HallSlot.skin, 'wizard'));
    await store.save(mine);
    await store.markSent(); // Worn while premium lasted.
    await store.syncWith(HallAvatar.fallback.copyWith(mochi: const HallMochi()), (_) async {});
    expect(store.avatar.look.skin, 'none');

    // Renewed: the server serves the skin again and the phone wears it.
    await store.syncWith(HallAvatar.fallback.copyWith(mochi: const HallMochi().wear(HallSlot.skin, 'wizard')), (_) async {});
    expect(store.avatar.look.skin, 'wizard');

    store.reset();
  });

  group('one character on every phone', () {
    final server = HallAvatar.fallback.copyWith(mochi: const HallMochi(hair: 'curly', color: 3));
    final mine = HallAvatar.fallback.copyWith(mochi: const HallMochi(hair: 'bun', color: 5));

    test('a copy kept on this phone gives way to the server, which another phone changed', () async {
      // Saved by a build before the unsent mark existed.
      SharedPreferences.setMockInitialValues({'hall_avatar_v1': jsonEncode(mine.toJson())});
      final store = HallAvatarStore.instance..reset();
      var uploads = 0;
      await store.syncWith(server, (_) async => uploads++);
      expect(store.avatar.look.hair, 'curly');
      expect(uploads, 0);
      store.reset();
    });

    test('a change not yet sent goes up instead of being overwritten', () async {
      SharedPreferences.setMockInitialValues({});
      final store = HallAvatarStore.instance..reset();
      await store.save(mine);
      final sent = <HallAvatar>[];
      await store.syncWith(server, (a) async => sent.add(a));
      expect(sent.single.look.hair, 'bun');
      expect(store.avatar.look.hair, 'bun');
      expect(store.hasUnsent, isFalse);
      store.reset();
    });

    test('offline, the unsent change waits; refused, the server wins', () async {
      SharedPreferences.setMockInitialValues({});
      final store = HallAvatarStore.instance..reset();
      await store.save(mine);
      await store.syncWith(server, (_) async => throw const SocketException('offline'));
      expect(store.avatar.look.hair, 'bun');
      expect(store.hasUnsent, isTrue);
      await store.syncWith(server, (_) async => throw const GraphQLRawException('locked'));
      expect(store.avatar.look.hair, 'curly');
      expect(store.hasUnsent, isFalse);
      store.reset();
    });

    test('the home asks the server once; signing out forgets the character', () async {
      SharedPreferences.setMockInitialValues({});
      final store = HallAvatarStore.instance..reset();
      var asked = 0;
      Future<HallAvatar?> fetch() async {
        asked++;
        return server;
      }

      await store.syncOnce(fetch, (_) async {});
      await store.syncOnce(fetch, (_) async {});
      expect(asked, 1);
      expect(store.avatar.look.hair, 'curly');
      expect(store.isCustom, isTrue);

      await store.signedOut();
      expect(store.isCustom, isFalse);
      expect((await SharedPreferences.getInstance()).getString('hall_avatar_v1'), isNull);
      await store.syncOnce(fetch, (_) async {});
      expect(asked, 2);
      store.reset();
    });
  });
}

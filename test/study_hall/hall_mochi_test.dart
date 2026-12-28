import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/study_hall/hall_avatar.dart';
import 'package:simo_learn/features/study_hall/hall_mochi.dart';
import 'package:simo_learn/features/study_hall/study_hall_api.dart';

void main() {
  tearDown(StudyHallRepository.resetWardrobe);

  test('a Mochi survives the server JSON next to the old fields', () {
    const look = HallMochi(color: 3, hair: 'curly', outfit: 'lawyer', acc: 'goldphones', tattoo: 'moon', face: {'beard', 'lashes'});
    final a = HallAvatarFromOld.old.copyWith(mochi: look);
    final back = hallAvatarFromString(jsonEncode(a.toJson()))!;
    expect(back.look, look);
    // Builds before Mochi keep their character.
    expect((back.hair, back.boy, back.reward), ('long', false, 'scarf'));
  });

  test('unknown items from a newer app fall back', () {
    final m = HallMochi.fromJson({'color': 99, 'hair': 'robot', 'outfit': 'cape', 'hat': 'tiara', 'hairColor': 99, 'face': ['beard', 'horns']});
    expect((m.color, m.hair, m.outfit, m.acc), (hallMochiColors.length - 1, 'quiff', 'hoodie', 'phones'));
    expect((m.hat, m.wrist, m.hairColor), ('none', 'none', hallMochiHairColors.length - 1));
    expect(m.face, {'beard'});
  });

  test('an old character becomes a Mochi that looks like it', () {
    final m = HallAvatarFromOld.old.look;
    expect((m.hair, m.acc), ('long', 'scarf'));
    expect(m.face, {'lashes'});
    const bearded = HallAvatar(beard: 'mustache', accessories: {'headphones'}, top: 'tee');
    expect((bearded.look.acc, bearded.look.outfit), ('phones', 'tee'));
    expect(bearded.look.face, {'moustache'});
  });

  test('locked items depend on total study hours', () {
    const m = HallMochi(outfit: 'doctor', acc: 'beanie', hair: 'long');
    expect(m.lockedItems(4 * 3600).map((i) => i.id), ['long', 'doctor', 'beanie']);
    expect(m.lockedItems(40 * 3600).map((i) => i.id), ['doctor']);
    expect(m.lockedItems(70 * 3600), isEmpty);
    for (final id in ['doctor', 'engineer', 'lawyer', 'poet']) {
      expect(hallItem(HallSlot.outfit, id)!.hours, 70);
    }
  });

  test('people without a character get a steady look of their own', () {
    expect(HallAvatar.seeded('u1').look, HallAvatar.seeded('u1').look);
    final looks = {for (var i = 0; i < 40; i++) HallAvatar.seeded('user-$i').look};
    expect(looks.length, greaterThan(10));
  });

  test('every item draws, and a silhouette is one colour', () {
    for (final e in hallWardrobe.entries) {
      for (final i in e.value) {
        expect(hallMochiSvg(const HallMochi().wear(e.key, i.id)), startsWith('<svg'));
      }
    }
    final sil = hallMochiSvg(const HallMochi(outfit: 'poet', face: {'beard'}), silhouette: '#8A6432');
    expect(RegExp(r'#[0-9A-Fa-f]{6}').allMatches(sil).map((m) => m[0]).toSet(), {'#8A6432'});
  });

  test('skin pairs are «۱» and «۲», never named by gender', () {
    final names = [for (final i in hallWardrobe[HallSlot.skin]!) i.name];
    for (final n in names) {
      expect(n, isNot(matches(RegExp(r'دختر|پسر|\(زن\)|\(مرد\)|بانو|ملکه'))));
    }
    expect(names, containsAll(['جادوگر ۱', 'جادوگر ۲', 'ریش‌سفید ۱', 'ریش‌سفید ۲', 'پادشاه ۱', 'پادشاه ۲', 'گارد جاویدان ۱', 'گارد جاویدان ۲', 'استاد اعظم', 'امپراتور']));
  });

  test('famous people are premium skins: four open, the rest 50 to 1000 hours', () {
    final famous = [for (final i in hallWardrobe[HallSlot.skin]!) if (i.famous) i];
    expect(famous.length, 27);
    expect(famous.every((i) => i.premium && i.color != null && !i.legendary), isTrue);
    final hours = [for (final i in famous) i.hours]..sort();
    expect(hours.take(5), [0, 0, 0, 0, 50]);
    expect(hours.last, 1000);
    expect(hours.toSet().length, 24);
    expect([for (final i in hallWardrobe[HallSlot.skin]!) if (i.legendary) i].length, 6);
    for (final i in famous) {
      final sil = hallMochiSvg(const HallMochi().wear(HallSlot.skin, i.id), silhouette: '#8A6432');
      // Gradients stay in the drawing, but nothing is painted with them.
      expect(RegExp(r'(?:fill|stroke)="(#[^"]*|url[^"]*)"').allMatches(sil).map((m) => m[1]).toSet(), {'#8A6432'}, reason: i.id);
    }
  });

  test('the first batch is the backend copy and keeps the 70-hour jobs', () {
    expect(hallCatalog.version, 'bundled');
    expect([for (final s in HallSlot.values) hallWardrobe[s]!.length], [30, 33, 32, 27, 20, 23, 26, 83]);
    expect(hallItem(HallSlot.acc, 'goldphones')!.phones, isTrue);
  });

  group('premium items', () {
    test('all 90 need no hours (a few of each tab) or 50 to 1000, and are there with their backs', () {
      final paid = [
        for (final s in HallSlot.values)
          if (s != HallSlot.skin)
            for (final i in hallWardrobe[s]!)
              if (i.premium) i,
      ];
      expect(paid.length, 90);
      for (final s in HallSlot.values) {
        if (s == HallSlot.skin) continue;
        final hours = [for (final i in hallWardrobe[s]!) if (i.premium && i.hours > 0) i.hours];
        expect(hallWardrobe[s]!.where((i) => i.premium && i.hours == 0).length, s == HallSlot.pet ? 4 : 3, reason: s.name);
        expect(hours.where((h) => h == 1000).length, 1, reason: s.name);
        expect(hours.reduce((a, b) => a < b ? a : b), 50, reason: s.name);
        expect(hours.toSet().length, hours.length, reason: s.name);
      }
      final cape = hallItem(HallSlot.outfit, 'cosmos')!;
      expect(cape.back, isNotEmpty);
      expect(hallMochiElements(const HallMochi(outfit: 'cosmos')), startsWith(cape.back.substring(0, 20)));
    });

    test('the bodies under sleeves take the body colour', () {
      final svg = hallMochiSvg(const HallMochi(color: 2, outfit: 'velvet'));
      expect(svg, isNot(contains('#FEDCBA')));
    });

    test('a hat hides big hair and gives it back; big hair takes the hat off', () {
      final fire = hallItem(HallSlot.hair, 'fire')!;
      expect(fire.big, isTrue);
      final hatted = const HallMochi().wear(HallSlot.hair, 'fire').wear(HallSlot.hat, 'crown');
      expect(hatted.hair, 'fire');
      expect(hallMochiElements(hatted), isNot(contains(fire.top)));
      expect(hallMochiElements(hatted.wear(HallSlot.hat, 'none')), contains(fire.top));
      expect(hatted.wear(HallSlot.hair, 'octopus').hat, 'none');
      // Hair that fits keeps the hat.
      expect(hatted.wear(HallSlot.hair, 'gold').hat, 'crown');
      expect(hatted.wear(HallSlot.hair, 'bun').hat, 'crown');
    });

    test('an outfit over the arms hides the bracelet, a skin does not', () {
      final rune = hallItem(HallSlot.wrist, 'rune')!.top;
      expect(hallMochiElements(const HallMochi(wrist: 'rune')), contains(rune));
      expect(hallMochiElements(const HallMochi(wrist: 'rune', outfit: 'teacup')), isNot(contains(rune)));
      expect(const HallMochi(outfit: 'teacup', skin: 'wizard').armsCovered, isFalse);
    });

    test('a companion is drawn only where there is room, and a skin leaves it', () {
      final fox = hallItem(HallSlot.pet, 'fox')!.top;
      final m = const HallMochi().wear(HallSlot.pet, 'fox').wear(HallSlot.skin, 'wizard');
      expect(m.pet, 'fox');
      expect(hallMochiSvg(m), isNot(contains(fox)));
      expect(hallMochiSvg(m, pet: true), contains(fox));
      expect(HallMochi.fromJson(jsonDecode(jsonEncode(m.toJson())) as Map<String, dynamic>), m);
    });

    test('without premium they are locked, and come off to a free look', () {
      const m = HallMochi(hair: 'fire', outfit: 'termeh', hat: 'crown', acc: 'diamond', wrist: 'beads', tattoo: 'kitsune', pet: 'owl');
      expect(m.lockedItems(200 * 3600).length, 5);
      // With premium the hours still count.
      expect(m.lockedItems(49 * 3600, premium: true).map((i) => i.id), containsAll(['fire', 'termeh', 'diamond', 'kitsune', 'owl']));
      expect(m.lockedItems(1000 * 3600, premium: true), isEmpty);
      expect(const HallMochi(pet: 'chick').lockedItems(0, premium: true), isEmpty);
      expect(const HallMochi(pet: 'chick').lockedItems(0).single.id, 'chick');
      expect(m.withoutPremium, const HallMochi(hair: 'quiff', outfit: 'hoodie', hat: 'crown', acc: 'none', wrist: 'beads'));
    });
  });

  group('a wardrobe from the server', () {
    Map<String, dynamic> server(String version, List<Map<String, dynamic>> extra) => {
          'hallWardrobe': {
            'version': version,
            'items': [...hallCatalog.toJson(), ...extra],
          },
        };
    const cape = {'slot': 'outfit', 'id': 'cape', 'name': 'شنل', 'hours': 90, 'wear': '<rect width="200" height="200" fill="#123456"/>', 'top': null, 'face': null, 'phones': false};

    test('adds items the app has never seen and they draw', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = StudyHallRepository.withRequest(({required query, variables = const {}, requiresAuth = true}) async => server('v2', [
            cape,
            {'slot': 'shoes', 'id': 'boots', 'name': 'چکمه', 'hours': 0},
          ]));
      await repo.refreshWardrobe();
      expect(hallCatalog.version, 'v2');
      expect(hallItem(HallSlot.outfit, 'cape')!.hours, 90);
      expect(hallMochiSvg(const HallMochi(outfit: 'cape')), contains('#123456'));
      expect(HallMochi.fromJson({'outfit': 'cape'}).outfit, 'cape');
      expect(const HallMochi(outfit: 'cape').lockedItems(89 * 3600).single.name, 'شنل');
    });

    test('is kept for the next run, and an old backend leaves it', () async {
      SharedPreferences.setMockInitialValues({});
      await StudyHallRepository.withRequest(({required query, variables = const {}, requiresAuth = true}) async => server('v2', [cape])).refreshWardrobe();
      StudyHallRepository.resetWardrobe();
      expect(hallItem(HallSlot.outfit, 'cape'), isNull);
      // Next run, the backend does not know the query.
      await StudyHallRepository.withRequest(({required query, variables = const {}, requiresAuth = true}) async => throw Exception('Cannot query field "hallWardrobe"')).refreshWardrobe();
      expect(hallCatalog.version, 'v2');
      expect(hallItem(HallSlot.outfit, 'cape'), isNotNull);
    });

    test('a copy saved by a build that did not know a slot is not kept after the update', () async {
      // An old build fetched the list when the server already had skins: it
      // skipped the slot it did not know and saved the list without them,
      // under the server's own version.
      final withoutSkins = [
        for (final i in hallCatalog.toJson())
          if (i['slot'] != 'skin') i,
      ];
      SharedPreferences.setMockInitialValues({
        'hall_wardrobe': jsonEncode({'version': 'v9', 'items': withoutSkins}),
      });
      await StudyHallRepository.withRequest(({required query, variables = const {}, requiresAuth = true}) async => server('v9', [])).refreshWardrobe();
      expect(hallCatalog.version, 'v9');
      expect(hallWardrobe[HallSlot.skin]!.length, 83);

      // And what it saves now keeps items of slots it does not know yet.
      StudyHallRepository.resetWardrobe();
      SharedPreferences.setMockInitialValues({});
      await StudyHallRepository.withRequest(({required query, variables = const {}, requiresAuth = true}) async => server('v10', [
            {'slot': 'shoes', 'id': 'boots', 'name': 'چکمه', 'hours': 0},
          ])).refreshWardrobe();
      final kept = jsonDecode((await SharedPreferences.getInstance()).getString('hall_wardrobe')!) as Map<String, dynamic>;
      expect([for (final i in kept['items'] as List) i['id']], contains('boots'));
    });

    test('the whole list is asked for only when its version changed', () async {
      SharedPreferences.setMockInitialValues({});
      final asked = <String>[];
      Future<Map<String, dynamic>> answer({required String query, Map<String, dynamic> variables = const {}, bool requiresAuth = true}) async {
        asked.add(query);
        return server('v5', [cape]);
      }

      await StudyHallRepository.withRequest(answer).refreshWardrobe();
      expect(asked.length, 2);
      expect(asked.last, contains('premiumItems: true'));
      StudyHallRepository.resetWardrobe();
      asked.clear();
      await StudyHallRepository.withRequest(answer).refreshWardrobe();
      expect(asked.length, 1);
      expect(asked.single, isNot(contains('items {')));
      expect(hallItem(HallSlot.outfit, 'cape'), isNotNull);
    });

    test('a broken list leaves the first batch', () async {
      SharedPreferences.setMockInitialValues({});
      await StudyHallRepository.withRequest(({required query, variables = const {}, requiresAuth = true}) async => {
            'hallWardrobe': {'version': 'x', 'items': [cape]},
          }).refreshWardrobe();
      expect(hallCatalog.version, 'bundled');
    });

    test('headphones from the server count as headphones', () async {
      SharedPreferences.setMockInitialValues({});
      await StudyHallRepository.withRequest(({required query, variables = const {}, requiresAuth = true}) async => server('v3', [
            {'slot': 'acc', 'id': 'newphones', 'name': 'هدفون تازه', 'hours': 3, 'top': '<circle r="3" fill="#FFAA00"/>', 'phones': true},
          ])).refreshWardrobe();
      const m = HallMochi(acc: 'newphones');
      expect(hallMochiHasPhones(m), isTrue);
      // A playing sound adds no second pair.
      expect(hallMochiSvg(m, phones: true), isNot(contains('#F14922')));
      expect(hallMochiSvg(const HallMochi(acc: 'beanie'), phones: true), contains('#F14922'));
    });
  });

  test('hair colour paints hair, moustache and beard, not the rest', () {
    const look = HallMochi(hair: 'afro', hat: 'crown', face: {'moustache'}, hairColor: 5);
    final svg = hallMochiSvg(look);
    expect(svg, contains(hallMochiHairColors[5]));
    expect(svg, isNot(contains(hallMochiHairColors[0])));
    // The default colour leaves the drawing as it is in the list.
    expect(hallMochiSvg(look.copyWith(hairColor: 0)), contains(hallMochiHairColors[0]));
  });

  group('face styles', () {
    // Clip ids change on every draw.
    String draw(HallMochi m, {String mood = 'normal'}) => hallMochiElements(m, mood: mood).replaceAll(RegExp(r'mb\d+'), 'mb');
    test('one style per group, and every style draws something of its own', () {
      var m = const HallMochi(face: {'beard', 'lashes'});
      m = m.withFace(hallFaceGroups[1], 'goatee');
      expect(m.face, {'goatee', 'lashes'});
      expect(m.withFace(hallFaceGroups[1], null).face, {'lashes'});
      final bare = draw(const HallMochi());
      final seen = <String>{};
      for (final s in hallFaceAddons) {
        final svg = draw(HallMochi(face: {s.id}));
        expect(svg, isNot(bare), reason: s.id);
        expect(seen.add(svg), isTrue, reason: '${s.id} looks like another style');
      }
    });

    test('a style also sends its plain id for older builds, and comes back as itself', () {
      const look = HallMochi(face: {'handlebar', 'longbeard', 'wing', 'serious'}, hairColor: 2);
      final json = jsonDecode(jsonEncode(look.toJson())) as Map<String, dynamic>;
      expect(json['face'], containsAll(['moustache', 'handlebar', 'beard', 'longbeard', 'lashes', 'wing', 'brows', 'serious']));
      expect(HallMochi.fromJson(json), look);
      // What an older build saves back: the plain ids only.
      expect(HallMochi.fromJson({'face': ['moustache', 'beard', 'horns']}).face, {'moustache', 'beard'});
    });

    test('brows and lashes follow the mood', () {
      const m = HallMochi(face: {'thickbrows', 'longlashes'});
      expect(draw(m, mood: 'focus'), draw(const HallMochi(face: {'longlashes'}), mood: 'focus'));
      expect(draw(m, mood: 'happy'), draw(const HallMochi(face: {'thickbrows'}), mood: 'happy'));
    });

    test('an old goatee stays a goatee', () {
      expect(const HallAvatar(beard: 'goatee').look.face, {'goatee'});
    });
  });

  test('new parts survive a round trip and draw over the old ones', () {
    const look = HallMochi(hat: 'wizard', wrist: 'evileye', hairColor: 3);
    expect(HallMochi.fromJson(jsonDecode(jsonEncode(look.toJson())) as Map<String, dynamic>), look);
    final svg = hallMochiElements(look);
    final hat = hallItem(HallSlot.hat, 'wizard')!.top, wrist = hallItem(HallSlot.wrist, 'evileye')!.top;
    expect(svg.indexOf(wrist), greaterThan(svg.indexOf(hat)));
  });

  test('a server from before hats and wrists still parses', () {
    final old = [
      for (final s in const ['hair', 'outfit', 'acc', 'tattoo']) {'slot': s, 'id': 'none', 'name': 'x'},
    ];
    final c = HallCatalog.parse('old', old);
    expect([for (final s in const [HallSlot.hat, HallSlot.wrist]) c.slots[s]!.single.id], ['none', 'none']);
  });
  group('premium skins', () {
    test('a skin covers hair, outfit, hat and acc, and hair takes it off', () {
      const look = HallMochi(hair: 'quiff', outfit: 'hoodie', acc: 'phones', tattoo: 'heart');
      final wizard = look.wear(HallSlot.skin, 'wizard');
      expect(wizard.skinItem!.premium, isTrue);
      final drawn = hallMochiElements(wizard);
      expect(drawn, contains(hallItem(HallSlot.skin, 'wizard')!.top));
      expect(drawn, isNot(contains(hallItem(HallSlot.hair, 'quiff')!.top)));
      expect(drawn, contains(hallItem(HallSlot.tattoo, 'heart')!.top));
      // A sound playing puts no headphones on a skin.
      expect(hallMochiElements(wizard, phones: true), isNot(contains('#3A3550')));
      expect(wizard.wear(HallSlot.hair, 'curly').skin, 'none');
      expect(wizard.wear(HallSlot.tattoo, 'none').skin, 'wizard');
    });

    test('a skin may set the body colour', () {
      final ogre = hallItem(HallSlot.skin, 'ogre')!;
      expect(ogre.color, isNotNull);
      expect(hallMochiElements(const HallMochi().wear(HallSlot.skin, 'ogre')), contains('fill="${ogre.color}"'));
    });

    test('premium skins are locked without premium, legendary ones need hours too', () {
      final wizard = const HallMochi().wear(HallSlot.skin, 'wizard');
      expect(wizard.lockedItems(0).map((i) => i.id), ['wizard']);
      expect(wizard.lockedItems(0, premium: true), isEmpty);
      final legend = const HallMochi().wear(HallSlot.skin, 'legend_wizard');
      expect(legend.lockedItems(0, premium: true).single.hours, 100);
      expect(legend.lockedItems(100 * 3600, premium: true), isEmpty);
      expect(legend.withoutPremium.skin, 'none');
    });

    test('the skin survives the JSON and old looks have none', () {
      final look = const HallMochi(hair: 'curly').wear(HallSlot.skin, 'samurai_f');
      expect(HallMochi.fromJson(jsonDecode(jsonEncode(look.toJson())) as Map<String, dynamic>), look);
      // Sent even when none, so taking a skin off reaches the server.
      expect(const HallMochi().toJson()['skin'], 'none');
      expect(HallMochi.fromJson({'hair': 'curly'}).skin, 'none');
      expect(HallMochi.fromJson({'skin': 'no-such-skin'}).skin, 'none');
    });

    test('a far-away skin is one colour, gradients too', () {
      for (final id in ['king', 'legend_king', 'legend_vampire']) {
        final sil = hallMochiSvg(const HallMochi().wear(HallSlot.skin, id), silhouette: '#8A6432');
        expect(RegExp(r'(fill|stroke)="([^"n][^"]*)"').allMatches(sil).map((m) => m[2]).toSet(), {'#8A6432'}, reason: id);
      }
    });
  });
}

extension HallAvatarFromOld on HallAvatar {
  static const old = HallAvatar(boy: false, hair: 'long', reward: 'scarf', accessories: {'headphones'});
}

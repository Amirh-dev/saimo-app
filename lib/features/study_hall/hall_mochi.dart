/// Mochi, the study hall character: a soft bean with a face, no gender of its
/// own. Hair (in any colour), outfit, a hat, one accessory, something on the
/// wrist, a cheek tattoo and face add-ons (moustache,
/// beard, lashes) go on top. The body and face are drawn here
/// (port of docs/design/study-hall/remote-items/mochi.js); wardrobe items are
/// SVG from the server ([hallCatalog]).
///
/// Drawn in a 200×200 box with the bottom centre at (100, 200).
library;

import 'dart:convert';

import 'package:simo_learn/features/study_hall/hall_avatar.dart';
import 'package:simo_learn/features/study_hall/hall_feeling.dart';
import 'package:simo_learn/features/study_hall/hall_mood_face.dart';
import 'package:simo_learn/features/study_hall/hall_wardrobe_first.dart';

/// Body colours. All free.
const hallMochiColors = ['#F6D7E6', '#D6E8F7', '#D8F0D2', '#FFE3A3', '#E6DDF7', '#FFE3C8', '#F7D6CF', '#D9F1EE'];

/// Hair colours. All free; 0 is the colour hair items are drawn in.
const hallMochiHairColors = ['#3A2A2E', '#6B4330', '#A8693E', '#E3B65C', '#C1532E', '#F08DB5', '#5A8FE0', '#8A63D2', '#4FB38C', '#E4E1EA'];

/// The wardrobe tabs. hat and wrist came later (Dec 2026): builds before
/// them skip those items, and the server keeps them when such a build saves.
enum HallSlot {
  hair('مو'),
  outfit('لباس'),
  hat('کلاه'),
  acc('اکسسوری'),

  /// A companion beside Mochi (Dec 2026); on the desk it stands on the books.
  pet('همراه'),
  wrist('دستبند'),
  tattoo('تتو'),

  /// Whole premium costumes (Dec 2026): cover hair, outfit, hat and acc.
  skin('ویژه');

  const HallSlot(this.label);
  final String label;
}

/// One wardrobe item; [hours] of total study unlock it (0 = open from the
/// start). Its drawing comes in up to three SVG layers (see [hallMochiElements]).
class HallItem {
  const HallItem(this.id, this.name,
      {this.hours = 0, this.wear = '', this.face = '', this.top = '', this.phones = false, this.premium = false, this.back = '', this.color, this.big = false, this.coversArms = false});
  final String id;
  final String name;
  final int hours;

  /// Clipped to the body, under the arms and face (clothes).
  final String wear;

  /// Over the eyes, under beard and mouth (glasses).
  final String face;

  /// Over everything, in slot order hair, outfit, tattoo, acc, hat, wrist.
  final String top;

  /// Headphones: a playing sound adds no second pair.
  final bool phones;

  /// Needs اشتراک ویژه, and [hours] too if there are any.
  final bool premium;

  /// Behind the body (capes, wings, long hair).
  final String back;

  /// The body colour a skin sets, #RRGGBB.
  final String? color;

  /// Big hair: any hat hides it.
  final bool big;

  /// An outfit that hides what is on the wrist.
  final bool coversArms;

  /// A skin of a famous person (Dec 2026). They are skins like the others,
  /// so older builds draw them too, but sit in a wardrobe tab of their own.
  /// Most need study hours, like the items of the other tabs.
  bool get famous => id.startsWith('famous_');

  /// A skin that is the prize of study hours, with a gold name.
  bool get legendary => id.startsWith('legend_');

  static HallItem fromJson(Map<String, dynamic> j) => HallItem(
        j['id'] as String,
        j['name'] as String,
        hours: (j['hours'] as num?)?.toInt() ?? 0,
        wear: j['wear'] as String? ?? '',
        face: j['face'] as String? ?? '',
        top: j['top'] as String? ?? '',
        phones: j['phones'] == true,
        premium: j['premium'] == true,
        back: j['back'] as String? ?? '',
        color: j['color'] is String ? j['color'] as String : null,
        big: j['big'] == true,
        coversArms: j['coversArms'] == true,
      );

  Map<String, dynamic> toJson(HallSlot slot) => {
        'slot': slot.name, 'id': id, 'name': name, 'hours': hours,
        if (wear.isNotEmpty) 'wear': wear, if (face.isNotEmpty) 'face': face, if (top.isNotEmpty) 'top': top,
        if (phones) 'phones': true,
        if (premium) 'premium': true,
        if (back.isNotEmpty) 'back': back,
        if (color != null) 'color': color,
        if (big) 'big': true,
        if (coversArms) 'coversArms': true,
      };
}

/// Everything Mochi can wear. Lives on the server (hallWardrobe); the app
/// starts from [hallWardrobeFirstBatch] until the server's list arrives.
class HallCatalog {
  HallCatalog(this.version, this.slots);
  final String version;
  final Map<HallSlot, List<HallItem>> slots;

  /// Items of slots this app does not know are skipped. The first four
  /// slots need at least one item, or the list is refused; the later ones
  /// (a server from before them) get just «هیچی».
  static HallCatalog parse(String version, List<dynamic> items) {
    final slots = {for (final s in HallSlot.values) s: <HallItem>[]};
    for (final raw in items) {
      final j = raw as Map<String, dynamic>;
      final slot = HallSlot.values.where((s) => s.name == j['slot']).firstOrNull;
      if (slot == null || j['id'] is! String || j['name'] is! String) continue;
      slots[slot]!.add(HallItem.fromJson(j));
    }
    for (final s in const [HallSlot.hat, HallSlot.pet, HallSlot.wrist, HallSlot.skin]) {
      if (slots[s]!.isEmpty) slots[s]!.add(const HallItem('none', 'هیچی'));
    }
    if (slots.values.any((l) => l.isEmpty)) throw const FormatException('a wardrobe slot is empty');
    return HallCatalog(version, slots);
  }

  List<Map<String, dynamic>> toJson() => [
        for (final e in slots.entries)
          for (final i in e.value) i.toJson(e.key),
      ];
}

HallCatalog? _catalog;

/// The wardrobe in use now.
HallCatalog get hallCatalog => _catalog ??= HallCatalog.parse('bundled', jsonDecode(hallWardrobeFirstBatch) as List);

/// Puts the server's list in use (null goes back to the first batch).
set hallCatalog(HallCatalog? c) => _catalog = c;

Map<HallSlot, List<HallItem>> get hallWardrobe => hallCatalog.slots;

/// One kind of face add-on (moustache, beard…) and its styles; Mochi wears
/// at most one style of each. The first style's id is the group's id, the
/// only one builds before styles (Dec 2026) know.
class HallFaceGroup {
  const HallFaceGroup(this.name, this.styles);
  final String name;
  final List<HallItem> styles;
  String get id => styles.first.id;
}

/// Face add-ons: always free, so nobody studies to look like a boy or a girl.
/// Drawn by the app (they follow the eyes, hair colour and mood).
const hallFaceGroups = [
  HallFaceGroup('سبیل', [
    HallItem('moustache', 'ساده'),
    HallItem('handlebar', 'چنگالی'),
    HallItem('pencil', 'باریک'),
    HallItem('walrus', 'پرپشت'),
  ]),
  HallFaceGroup('ریش', [
    HallItem('beard', 'کامل'),
    HallItem('stubble', 'ته‌ریش'),
    HallItem('goatee', 'بزی'),
    HallItem('chinstrap', 'خط ریش'),
    HallItem('longbeard', 'بلند'),
  ]),
  HallFaceGroup('مژه', [
    HallItem('lashes', 'ساده'),
    HallItem('longlashes', 'بلند'),
    HallItem('fulllashes', 'بالا و پایین'),
    HallItem('wing', 'خط چشم'),
  ]),
  HallFaceGroup('ابرو', [
    HallItem('brows', 'نرم'),
    HallItem('thickbrows', 'پرپشت'),
    HallItem('archbrows', 'کمونی'),
    HallItem('serious', 'جدی'),
  ]),
];

/// Every face style, all groups.
final hallFaceAddons = [for (final g in hallFaceGroups) ...g.styles];

/// The group [styleId] belongs to.
HallFaceGroup? hallFaceGroupOf(String styleId) {
  for (final g in hallFaceGroups) {
    if (g.styles.any((s) => s.id == styleId)) return g;
  }
  return null;
}

/// The style of [group] in [face], or null.
String? _styleIn(Set<String> face, HallFaceGroup group) {
  for (final s in group.styles) {
    if (face.contains(s.id)) return s.id;
  }
  return null;
}

HallItem? hallItem(HallSlot slot, String id) {
  for (final i in hallWardrobe[slot]!) {
    if (i.id == id) return i;
  }
  return null;
}

/// [id] if the wardrobe has it, else [preferred], else the slot's first item.
String _known(HallSlot slot, String? id, String preferred) {
  if (id != null && hallItem(slot, id) != null) return id;
  if (hallItem(slot, preferred) != null) return preferred;
  return hallWardrobe[slot]!.first.id;
}

class HallMochi {
  const HallMochi({
    this.color = 1,
    this.hair = 'quiff',
    this.outfit = 'hoodie',
    this.acc = 'phones',
    this.tattoo = 'none',
    this.face = const {},
    this.hat = 'none',
    this.wrist = 'none',
    this.hairColor = 0,
    this.skin = 'none',
    this.pet = 'none',
    this.feeling = '',
    this.feelingDay = '',
  });

  final int color;
  final String hair;
  final String outfit;
  final String acc;
  final String tattoo;
  final String hat;
  final String wrist;

  /// Index into [hallMochiHairColors]; also colours moustache and beard.
  final int hairColor;

  /// A premium costume, or none. It covers hair, outfit, hat and acc.
  final String skin;

  /// A companion beside Mochi, or none; a skin does not cover it.
  final String pet;

  /// The mood picked on the hall day [feelingDay] (see [HallFeeling]), or ''.
  final String feeling;
  final String feelingDay;

  /// The mood to show at [now]; null without one picked today.
  HallFeeling? feelingAt(DateTime now) => feelingDay == hallDayKey(now) ? hallFeeling(feeling) : null;

  /// Ids from [hallFaceAddons], at most one per [hallFaceGroups] group.
  final Set<String> face;

  /// With [styleId] on instead of any other style of its group (null style
  /// with [group] takes the group off).
  HallMochi withFace(HallFaceGroup group, String? styleId) => copyWith(face: {
        for (final f in face)
          if (!group.styles.any((s) => s.id == f)) f,
        if (styleId != null) styleId,
      });

  String of(HallSlot slot) => switch (slot) {
        HallSlot.hair => hair,
        HallSlot.outfit => outfit,
        HallSlot.acc => acc,
        HallSlot.tattoo => tattoo,
        HallSlot.hat => hat,
        HallSlot.wrist => wrist,
        HallSlot.skin => skin,
        HallSlot.pet => pet,
      };

  HallMochi copyWith({
    int? color,
    String? hair,
    String? outfit,
    String? acc,
    String? tattoo,
    Set<String>? face,
    String? hat,
    String? wrist,
    int? hairColor,
    String? skin,
    String? pet,
    String? feeling,
    String? feelingDay,
  }) =>
      HallMochi(
        color: color ?? this.color,
        hair: hair ?? this.hair,
        outfit: outfit ?? this.outfit,
        acc: acc ?? this.acc,
        tattoo: tattoo ?? this.tattoo,
        face: face ?? this.face,
        hat: hat ?? this.hat,
        wrist: wrist ?? this.wrist,
        hairColor: hairColor ?? this.hairColor,
        skin: skin ?? this.skin,
        pet: pet ?? this.pet,
        feeling: feeling ?? this.feeling,
        feelingDay: feelingDay ?? this.feelingDay,
      );

  /// Putting on hair, an outfit, a hat or an accessory takes a skin off
  /// (it covers them). Big hair takes the hat off, or it would not show.
  HallMochi wear(HallSlot slot, String id) => switch (slot) {
        HallSlot.hair => copyWith(hair: id, skin: 'none', hat: hallItem(HallSlot.hair, id)?.big == true ? 'none' : null),
        HallSlot.outfit => copyWith(outfit: id, skin: 'none'),
        HallSlot.acc => copyWith(acc: id, skin: 'none'),
        HallSlot.tattoo => copyWith(tattoo: id),
        HallSlot.hat => copyWith(hat: id, skin: 'none'),
        HallSlot.wrist => copyWith(wrist: id),
        HallSlot.skin => copyWith(skin: id),
        HallSlot.pet => copyWith(pet: id),
      };

  /// The premium costume worn, if any.
  HallItem? get skinItem => skin == 'none' ? null : hallItem(HallSlot.skin, skin);

  /// The companion, if any.
  HallItem? get petItem => pet == 'none' ? null : hallItem(HallSlot.pet, pet);

  /// The outfit seen now hides the wrist.
  bool get armsCovered => skin == 'none' && hallItem(HallSlot.outfit, outfit)?.coversArms == true;

  /// Wears a premium item that may reach past the usual frame (tall hair,
  /// big hats, wings).
  bool get needsRoom =>
      skin == 'none' &&
      [HallSlot.hair, HallSlot.outfit, HallSlot.hat, HallSlot.acc].any((s) => hallItem(s, of(s))?.premium == true);

  /// Items worn now that [totalSeconds] of study has not unlocked yet, or
  /// that need premium the user has not got.
  List<HallItem> lockedItems(int totalSeconds, {bool premium = false}) => [
        for (final s in HallSlot.values)
          if (hallItem(s, of(s)) case final i? when i.hours * 3600 > totalSeconds || (i.premium && !premium)) i,
      ];

  /// Without premium items (premium ended): a free look takes their place.
  HallMochi get withoutPremium {
    bool paid(HallSlot s) => hallItem(s, of(s))?.premium == true;
    String? off(HallSlot s, [String free = 'none']) => paid(s) ? free : null;
    return copyWith(
      hair: off(HallSlot.hair, 'quiff'),
      outfit: off(HallSlot.outfit, 'hoodie'),
      hat: off(HallSlot.hat),
      acc: off(HallSlot.acc),
      wrist: off(HallSlot.wrist),
      tattoo: off(HallSlot.tattoo),
      pet: off(HallSlot.pet),
      skin: off(HallSlot.skin),
    );
  }

  Map<String, dynamic> toJson() => {
        'color': color, 'hair': hair, 'outfit': outfit, 'acc': acc, 'tattoo': tattoo,
        // A style also sends its group's id, so builds without styles draw
        // the plain moustache, beard or lashes.
        'face': {
          for (final f in face) ...[if (hallFaceGroupOf(f) case final g?) g.id, f],
        }.toList(),
        'hat': hat, 'wrist': wrist, 'hairColor': hairColor,
        // Always sent, so taking a skin off reaches the server (which keeps
        // keys a build leaves out); servers before skins ignore it.
        'skin': skin, 'pet': pet,
        if (feeling.isNotEmpty) ...{'feeling': feeling, 'feelingDay': feelingDay},
      };

  /// Unknown items (from a newer app) fall back to the defaults.
  static HallMochi fromJson(Map<String, dynamic> j) {
    String pick(HallSlot s, String key, String d) => _known(s, j[key] is String ? j[key] as String : null, d);
    return HallMochi(
      color: ((j['color'] as num?)?.toInt() ?? 1).clamp(0, hallMochiColors.length - 1),
      hair: pick(HallSlot.hair, 'hair', 'quiff'),
      outfit: pick(HallSlot.outfit, 'outfit', 'hoodie'),
      acc: pick(HallSlot.acc, 'acc', 'phones'),
      tattoo: pick(HallSlot.tattoo, 'tattoo', 'none'),
      hat: pick(HallSlot.hat, 'hat', 'none'),
      wrist: pick(HallSlot.wrist, 'wrist', 'none'),
      hairColor: ((j['hairColor'] as num?)?.toInt() ?? 0).clamp(0, hallMochiHairColors.length - 1),
      face: _faceFrom(j['face']),
      skin: pick(HallSlot.skin, 'skin', 'none'),
      pet: pick(HallSlot.pet, 'pet', 'none'),
      feeling: j['feeling'] is String ? j['feeling'] as String : '',
      feelingDay: j['feelingDay'] is String ? j['feelingDay'] as String : '',
    );
  }

  /// Known styles, one per group: a style beats its group's plain id (which
  /// [toJson] sends next to it).
  static Set<String> _faceFrom(Object? raw) {
    final ids = {for (final f in (raw is List ? raw : const [])) if (f is String) f};
    return {
      for (final g in hallFaceGroups)
        if ((g.styles.skip(1).where((s) => ids.contains(s.id)).firstOrNull ?? g.styles.where((s) => ids.contains(s.id)).firstOrNull) case final s?) s.id,
    };
  }

  /// A Mochi close to a character saved before Mochi (hair, beard,
  /// headphones, top), so people keep looking like themselves.
  static HallMochi fromLegacy(HallAvatar a) => HallMochi(
        color: (a.skin + a.hairColor + a.topColor) % hallMochiColors.length,
        hair: switch (a.hair) {
          'long' || 'wavy' => 'long',
          'bun' => 'bun',
          'curly' => 'curly',
          'bob' || 'twin' || 'pony' => 'bangs',
          'ahoge' => 'tuft',
          'buzz' => 'none',
          _ => 'quiff',
        },
        outfit: switch (a.top) {
          'tee' => 'tee',
          'sweater' => 'sweater',
          _ => 'hoodie',
        },
        acc: a.reward == 'beanie' || a.reward == 'scarf'
            ? a.reward
            : a.accessories.contains('headphones') || a.reward == 'goldphones'
                ? 'phones'
                : a.accessories.contains('glasses')
                    ? 'glasses'
                    : a.accessories.contains('bow')
                        ? 'bow'
                        : 'none',
        face: {
          if (a.beard == 'mustache') 'moustache',
          if (a.beard == 'stubble' || a.beard == 'goatee' || a.beard == 'beard') a.beard,
          if (!a.boy) 'lashes',
        },
      );

  @override
  bool operator ==(Object other) =>
      other is HallMochi &&
      other.color == color &&
      other.hair == hair &&
      other.outfit == outfit &&
      other.acc == acc &&
      other.tattoo == tattoo &&
      other.hat == hat &&
      other.wrist == wrist &&
      other.hairColor == hairColor &&
      other.skin == skin &&
      other.pet == pet &&
      other.feeling == feeling &&
      other.feelingDay == feelingDay &&
      other.face.length == face.length &&
      other.face.containsAll(face);

  @override
  int get hashCode => Object.hash(color, hair, outfit, acc, tattoo, hat, wrist, hairColor, skin, pet, feeling, feelingDay, Object.hashAllUnordered(face));
}

// ---------------------------------------------------------------- drawing

const _ink = '#2A2230';
const _bodyPath = 'M38 200 C30 128 60 66 100 66 C140 66 170 128 162 200Z';
int _clipIds = 0;

int _ch(String hex, int i) => int.parse(hex.substring(1 + i * 2, 3 + i * 2), radix: 16);
String _mix(String a, String b, double t) => '#${[
      for (var i = 0; i < 3; i++) (_ch(a, i) + (_ch(b, i) - _ch(a, i)) * t).round().clamp(0, 255).toRadixString(16).padLeft(2, '0'),
    ].join()}';

const _phones = '<path d="M42 118 Q42 62 100 62 Q158 62 158 118" stroke="#3A3550" stroke-width="7" fill="none" stroke-linecap="round"/>'
    '<rect x="34" y="104" width="16" height="32" rx="7.5" fill="#3A3550"/><rect x="150" y="104" width="16" height="32" rx="7.5" fill="#3A3550"/>'
    '<rect x="37" y="110" width="6" height="20" rx="3" fill="#F14922"/><rect x="157" y="110" width="6" height="20" rx="3" fill="#F14922"/>';

/// Hair items are drawn in [hallMochiHairColors] first with this shine; these
/// swap both for the chosen colour.
const _hairShine = '#5A4448';

String _hairPainted(String svg, int colorIndex) {
  if (colorIndex == 0 || svg.isEmpty) return svg;
  final c = hallMochiHairColors[colorIndex.clamp(0, hallMochiHairColors.length - 1)];
  // Light hair gets a darker shine line, dark hair a lighter one.
  final light = (_ch(c, 0) * .3 + _ch(c, 1) * .59 + _ch(c, 2) * .11) > 150;
  final shine = light ? _mix(c, '#000000', .18) : _mix(c, '#FFFFFF', .22);
  return svg.replaceAll(hallMochiHairColors[0], c).replaceAll(_hairShine, shine);
}

/// Stands for the body colour in items (hands out of sleeves).
const _bodyInk = '#FEDCBA';

/// Where each kind of item sits in the body's 200×200 box, for drawing it
/// on its own.
const hallItemViewBoxes = {
  HallSlot.hair: '22 6 156 132',
  HallSlot.outfit: '30 96 140 110',
  HallSlot.hat: '14 -6 172 136',
  HallSlot.acc: '22 30 156 170',
  HallSlot.wrist: '26 132 148 60',
  HallSlot.tattoo: '50 104 100 56',
  HallSlot.pet: '40 90 120 116',
  HallSlot.skin: '0 -10 200 210',
};

/// [item] alone, without Mochi: its layers in the body's box, the parts worn
/// on the body cut to its shape; hair in hair colour [hairColor].
String hallItemSvg(HallSlot slot, HallItem item, {int hairColor = 0, String? viewBox}) {
  String paint(String svg) => (slot == HallSlot.hair ? _hairPainted(svg, hairColor) : svg).replaceAll(_bodyInk, hallMochiColors[5]);
  final b = StringBuffer(item.premium && slot != HallSlot.skin ? paint(item.back) : '');
  if (item.wear.isNotEmpty) {
    final id = 'ib${_clipIds++ % 100000}';
    b.write('<clipPath id="$id"><path d="$_bodyPath"/></clipPath><g clip-path="url(#$id)">${paint(item.wear)}</g>');
  }
  b
    ..write(paint(item.face))
    ..write(paint(item.top));
  return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="${viewBox ?? hallItemViewBoxes[slot]}">$b</svg>';
}

/// How far left of Mochi's middle a companion stands, in the 200 box.
const hallPetBeside = -124;

/// Whether [m] has headphones on (its own or gold ones); a skin has its own
/// head, so no headphones go on it.
bool hallMochiHasPhones(HallMochi m) => m.skinItem != null || (hallItem(HallSlot.acc, m.acc)?.phones ?? false);

/// The SVG elements for [m] in its 200×200 box. [mood] is normal, focus or
/// happy; [phones] puts headphones on (a sound is playing).
///
/// Layers, bottom up: items' back (hat, acc, hair, outfit, or a skin's),
/// body, items' wear (clipped to the body, a tattoo under the clothes), arms,
/// eyes, cheeks, items' face, beard, mouth, moustache, items' top
/// (hair, outfit, tattoo, acc, hat, wrist). A skin stands in for hair,
/// outfit, hat and acc, and may set the body colour. A hat hides big hair,
/// and some outfits hide the wrist. [pet] draws the companion beside Mochi
/// (the desk puts it on the books itself). A [feeling] stands in for the eyes,
/// cheeks and mouth of [mood].
String hallMochiElements(HallMochi m, {String mood = 'normal', bool phones = false, bool pet = false, HallFeeling? feeling}) {
  final skin = m.skinItem;
  if (skin != null) phones = false;
  final color = skin?.color ?? hallMochiColors[m.color.clamp(0, hallMochiColors.length - 1)];
  final shade = _mix(color, '#000000', .07), rim = _mix(color, '#7A4A5A', .18);
  final face = m.face;
  var hairItem = hallItem(HallSlot.hair, m.hair);
  if (m.hat != 'none' && hairItem?.big == true) hairItem = null;
  final tattoo = hallItem(HallSlot.tattoo, m.tattoo);
  final worn = [
    if (skin != null) ...[skin, tattoo, hallItem(HallSlot.wrist, m.wrist)]
    else ...[
      hairItem,
      hallItem(HallSlot.outfit, m.outfit),
      tattoo,
      hallItem(HallSlot.acc, m.acc),
      hallItem(HallSlot.hat, m.hat),
      if (!m.armsCovered) hallItem(HallSlot.wrist, m.wrist),
    ],
  ].nonNulls.toList();
  final back = skin != null
      ? skin.back
      : [hallItem(HallSlot.hat, m.hat), hallItem(HallSlot.acc, m.acc), hairItem, hallItem(HallSlot.outfit, m.outfit)].nonNulls.map((i) => i.back).join();
  final hairColor = hallMochiHairColors[m.hairColor.clamp(0, hallMochiHairColors.length - 1)];
  final wear = [tattoo, ...worn.where((i) => !identical(i, tattoo))].nonNulls.map((i) => i.wear).join();
  final b = StringBuffer()
    ..write(back)
    ..write('<path d="$_bodyPath" fill="$color"/>')
    ..write('<path d="M162 200 C170 128 140 66 100 66 C132 80 150 130 146 200Z" fill="$shade"/>')
    ..write('<ellipse cx="78" cy="90" rx="13" ry="6.5" fill="#FFFFFF" opacity=".55" transform="rotate(-28 78 90)"/>');
  if (wear.isNotEmpty) {
    final id = 'mb${_clipIds++ % 100000}';
    b.write('<clipPath id="$id"><path d="$_bodyPath"/></clipPath><g clip-path="url(#$id)">$wear</g>');
  }
  for (final arm in const ['M50 178 Q38 170 44 156', 'M150 178 Q162 170 156 156']) {
    b
      ..write('<path d="$arm" stroke="$rim" stroke-width="13" stroke-linecap="round" fill="none"/>')
      ..write('<path d="$arm" stroke="$color" stroke-width="10" stroke-linecap="round" fill="none"/>');
  }
  const ey = 122, gap = 19;
  // Skins that cover the face draw the mood their own way.
  final moodFace = feeling == null || skin == null ? null : hallMoodFace(skin, feeling);
  if (feeling != null) {
    if (moodFace == null) b.write(feeling.eyes);
    // Brow add-ons still go on; lashes would not fit these eyes.
    mood = 'normal';
  }
  for (final s in const [-1, 1]) {
    final x = 100 + s * gap;
    if (feeling == null) {
      switch (mood) {
        case 'happy':
          b.write('<path d="M${x - 7} ${ey + 2} Q$x ${ey - 7} ${x + 7} ${ey + 2}" stroke="$_ink" stroke-width="3.6" fill="none" stroke-linecap="round"/>');
        case 'focus':
          b
            ..write('<ellipse cx="$x" cy="${ey + 1}" rx="6.4" ry="4.6" fill="$_ink"/>')
            ..write('<path d="M${x - 9} ${ey - 9} L${x + 8} ${ey - 9 - s * 2}" stroke="$_ink" stroke-width="3" stroke-linecap="round"/>');
        default:
          b.write('<circle cx="$x" cy="$ey" r="6.6" fill="$_ink"/><circle cx="${x - 2.2}" cy="${ey - 2.4}" r="2.2" fill="#FFFFFF"/>');
      }
    }
    const lash = 'stroke="$_ink" stroke-width="2.2" stroke-linecap="round" fill="none"';
    if (mood != 'happy' && feeling == null) {
      b.write(switch (_styleIn(face, hallFaceGroups[2])) {
        'lashes' => '<path d="M${x + s * 5} ${ey - 5} l${s * 4} -4 M${x + s * 7} ${ey - 2} l${s * 5} -2" $lash/>',
        'longlashes' => '<path d="M${x + s * 3} ${ey - 6.5} l${s * 3} -6 M${x + s * 5.5} ${ey - 4.5} l${s * 5} -5 M${x + s * 7} ${ey - 1.5} l${s * 6} -2.5" $lash/>',
        'fulllashes' => '<path d="M${x + s * 5} ${ey - 5} l${s * 4} -4 M${x + s * 7} ${ey - 2} l${s * 5} -2 M${x + s * 3} ${ey + 6} l${s * 2} 3 M${x + s * 5.5} ${ey + 4} l${s * 3.5} 2.5" $lash/>',
        'wing' => '<path d="M${x - s * 5} ${ey - 6} Q$x ${ey - 9} ${x + s * 7} ${ey - 3} L${x + s * 12} ${ey - 7}" stroke="$_ink" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round" fill="none"/>',
        _ => '',
      });
    }
    // Focus draws its own brows.
    if (mood != 'focus' && feeling?.ownBrows != true) {
      final hc = hallMochiHairColors[m.hairColor.clamp(0, hallMochiHairColors.length - 1)];
      final brow = 'stroke="$hc" stroke-linecap="round" fill="none"';
      // s: −1 the left eye, so its inner end is at x + 7.
      b.write(switch (_styleIn(face, hallFaceGroups[3])) {
        'brows' => '<path d="M${x - 6} ${ey - 13} Q$x ${ey - 16.5} ${x + 6} ${ey - 13}" stroke-width="2.8" $brow/>',
        'thickbrows' => '<path d="M${x - 7} ${ey - 13.5} Q$x ${ey - 16} ${x + 7} ${ey - 13.5}" stroke-width="5" $brow/>',
        'archbrows' => '<path d="M${x - s * 7} ${ey - 12} Q${x + s * 1} ${ey - 20} ${x + s * 8} ${ey - 12}" stroke-width="2.6" $brow/>',
        'serious' => '<path d="M${x - s * 8} ${ey - 11} L${x + s * 7} ${ey - 15}" stroke-width="3.8" $brow/>',
        _ => '',
      });
    }
  }
  b.write(moodFace?.cheeks ??
      feeling?.cheeks ??
      '<ellipse cx="${100 - gap - 12}" cy="${ey + 13}" rx="8" ry="4.8" fill="#FF8E8E" opacity=".45"/>'
      '<ellipse cx="${100 + gap + 12}" cy="${ey + 13}" rx="8" ry="4.8" fill="#FF8E8E" opacity=".45"/>');
  for (final i in worn) {
    b.write(identical(i, skin) ? moodFace?.face ?? i.face : i.face);
  }
  final beardStyle = _styleIn(face, hallFaceGroups[1]);
  if (beardStyle != null) {
    final beard = m.hairColor == 0 ? '#4A3328' : hairColor;
    const full = 'M62 128 Q62 172 100 174 Q138 172 138 128 Q130 146 114 144 Q100 149 86 144 Q70 146 62 128Z';
    final line = '<path d="M90 146 Q100 151 110 146" stroke="${_mix(beard, '#000000', .25)}" stroke-width="2" fill="none" opacity=".6"/>';
    b.write(switch (beardStyle) {
      'stubble' => '<path d="$full" fill="$beard" opacity=".28"/>',
      'goatee' => '<path d="M91 145 Q100 150 109 145 Q111 157 100 163 Q89 157 91 145Z" fill="$beard"/>',
      'chinstrap' => '<path d="M63 124 Q64 170 100 172 Q136 170 137 124" stroke="$beard" stroke-width="7" stroke-linecap="round" fill="none"/>',
      'longbeard' => '<path d="M62 128 Q60 162 80 180 Q100 198 120 180 Q140 162 138 128 Q130 146 114 144 Q100 149 86 144 Q70 146 62 128Z" fill="$beard"/>'
          '$line<path d="M92 168 Q100 176 108 168" stroke="${_mix(beard, '#000000', .25)}" stroke-width="2" fill="none" opacity=".5"/>',
      _ => '<path d="$full" fill="$beard"/>$line',
    });
  }
  if (moodFace == null) {
    b.write(feeling?.mouth ?? switch (mood) {
    'focus' => '<path d="M95 138 L105 138" stroke="$_ink" stroke-width="3.2" stroke-linecap="round"/>',
    'happy' => '<path d="M90 134 Q100 134 110 134 Q108 146 100 146 Q92 146 90 134Z" fill="$_ink"/><path d="M94 142 Q100 139 106 142 Q100 146 94 142Z" fill="#FF8E8E"/>',
    _ => '<path d="M93 136 Q100 143 107 136" stroke="$_ink" stroke-width="3.2" fill="none" stroke-linecap="round"/>',
    });
  }
  b.write(switch (_styleIn(face, hallFaceGroups[0])) {
    'moustache' => '<path d="M100 134 Q92 128 84 131 Q80 133 82 137 Q90 134 100 137 Q110 134 118 137 Q120 133 116 131 Q108 128 100 134Z" fill="$hairColor"/>',
    'handlebar' => '<path d="M100 134 Q93 129 84 132 Q77 135 73 130 Q71 127 73 125 M100 134 Q107 129 116 132 Q123 135 127 130 Q129 127 127 125" '
        'stroke="$hairColor" stroke-width="4.6" stroke-linecap="round" stroke-linejoin="round" fill="none"/>',
    'pencil' => '<path d="M88 133.5 Q100 130.5 112 133.5" stroke="$hairColor" stroke-width="2.6" stroke-linecap="round" fill="none"/>',
    'walrus' => '<path d="M100 131 Q88 126 79 131 Q74 139 79 146 Q85 140 92 141 Q100 138 108 141 Q115 140 121 146 Q126 139 121 131 Q112 126 100 131Z" fill="$hairColor"/>',
    _ => '',
  });
  final acc = skin != null ? null : hallItem(HallSlot.acc, m.acc);
  for (final i in worn) {
    // A playing sound puts the ordinary headphones on, under any hat.
    if (identical(i, acc) && phones && !i.phones) b.write(_phones);
    b.write(identical(i, hairItem)
        ? _hairPainted(i.top, m.hairColor)
        : identical(i, skin)
            ? moodFace?.top ?? i.top
            : i.top);
    if (feeling != null && identical(i, acc)) b.write(hallMoodOnGlasses(acc, feeling));
  }
  if (phones && acc == null && skin == null) b.write(_phones);
  if (pet) {
    if (m.petItem case final p?) b.write('<g transform="translate($hallPetBeside 0)">${p.top}</g>');
  }
  return b.toString().replaceAll(_bodyInk, color);
}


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
  wrist('دستبند'),
  tattoo('تتو');

  const HallSlot(this.label);
  final String label;
}

/// One wardrobe item; [hours] of total study unlock it (0 = open from the
/// start). Its drawing comes in up to three SVG layers (see [hallMochiElements]).
class HallItem {
  const HallItem(this.id, this.name, {this.hours = 0, this.wear = '', this.face = '', this.top = '', this.phones = false});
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

  static HallItem fromJson(Map<String, dynamic> j) => HallItem(
        j['id'] as String,
        j['name'] as String,
        hours: (j['hours'] as num?)?.toInt() ?? 0,
        wear: j['wear'] as String? ?? '',
        face: j['face'] as String? ?? '',
        top: j['top'] as String? ?? '',
        phones: j['phones'] == true,
      );

  Map<String, dynamic> toJson(HallSlot slot) => {
        'slot': slot.name, 'id': id, 'name': name, 'hours': hours,
        if (wear.isNotEmpty) 'wear': wear, if (face.isNotEmpty) 'face': face, if (top.isNotEmpty) 'top': top,
        if (phones) 'phones': true,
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
    for (final s in const [HallSlot.hat, HallSlot.wrist]) {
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

/// Face add-ons: always free, so nobody studies to look like a boy or a girl.
/// Drawn by the app (they follow the eyes and mood).
const hallFaceAddons = [
  HallItem('moustache', 'سبیل'),
  HallItem('beard', 'ریش'),
  HallItem('lashes', 'مژه'),
];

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

  /// Subset of [hallFaceAddons] ids.
  final Set<String> face;

  String of(HallSlot slot) => switch (slot) {
        HallSlot.hair => hair,
        HallSlot.outfit => outfit,
        HallSlot.acc => acc,
        HallSlot.tattoo => tattoo,
        HallSlot.hat => hat,
        HallSlot.wrist => wrist,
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
      );

  HallMochi wear(HallSlot slot, String id) => switch (slot) {
        HallSlot.hair => copyWith(hair: id),
        HallSlot.outfit => copyWith(outfit: id),
        HallSlot.acc => copyWith(acc: id),
        HallSlot.tattoo => copyWith(tattoo: id),
        HallSlot.hat => copyWith(hat: id),
        HallSlot.wrist => copyWith(wrist: id),
      };

  /// Items worn now that [totalSeconds] of study has not unlocked yet.
  List<HallItem> lockedItems(int totalSeconds) => [
        for (final s in HallSlot.values)
          if (hallItem(s, of(s)) case final i? when i.hours * 3600 > totalSeconds) i,
      ];

  Map<String, dynamic> toJson() => {
        'color': color, 'hair': hair, 'outfit': outfit, 'acc': acc, 'tattoo': tattoo, 'face': face.toList(),
        'hat': hat, 'wrist': wrist, 'hairColor': hairColor,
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
      face: {
        for (final f in (j['face'] as List? ?? const []))
          if (hallFaceAddons.any((a) => a.id == f)) f as String,
      },
    );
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
          if (a.beard == 'stubble' || a.beard == 'goatee' || a.beard == 'beard') 'beard',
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
      other.face.length == face.length &&
      other.face.containsAll(face);

  @override
  int get hashCode => Object.hash(color, hair, outfit, acc, tattoo, hat, wrist, hairColor, Object.hashAllUnordered(face));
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

/// Whether [m] has headphones on (its own or gold ones).
bool hallMochiHasPhones(HallMochi m) => hallItem(HallSlot.acc, m.acc)?.phones ?? false;

/// The SVG elements for [m] in its 200×200 box. [mood] is normal, focus or
/// happy; [phones] puts headphones on (a sound is playing).
///
/// Layers, bottom up: body, items' wear (clipped to the body), arms, eyes,
/// cheeks, items' face, beard, mouth, moustache, items' top (hair, outfit,
/// tattoo, acc, hat, wrist).
String hallMochiElements(HallMochi m, {String mood = 'normal', bool phones = false}) {
  final color = hallMochiColors[m.color.clamp(0, hallMochiColors.length - 1)];
  final shade = _mix(color, '#000000', .07), rim = _mix(color, '#7A4A5A', .18);
  final face = m.face;
  final hairItem = hallItem(HallSlot.hair, m.hair);
  final worn = [
    for (final slot in const [HallSlot.hair, HallSlot.outfit, HallSlot.tattoo, HallSlot.acc, HallSlot.hat, HallSlot.wrist])
      hallItem(slot, m.of(slot)),
  ].nonNulls.toList();
  final hairColor = hallMochiHairColors[m.hairColor.clamp(0, hallMochiHairColors.length - 1)];
  final wear = worn.map((i) => i.wear).join();
  final b = StringBuffer()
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
  for (final s in const [-1, 1]) {
    final x = 100 + s * gap;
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
    if (face.contains('lashes') && mood != 'happy') {
      b.write('<path d="M${x + s * 5} ${ey - 5} l${s * 4} -4 M${x + s * 7} ${ey - 2} l${s * 5} -2" stroke="$_ink" stroke-width="2.2" stroke-linecap="round"/>');
    }
  }
  b.write('<ellipse cx="${100 - gap - 12}" cy="${ey + 13}" rx="8" ry="4.8" fill="#FF8E8E" opacity=".45"/>'
      '<ellipse cx="${100 + gap + 12}" cy="${ey + 13}" rx="8" ry="4.8" fill="#FF8E8E" opacity=".45"/>');
  for (final i in worn) {
    b.write(i.face);
  }
  if (face.contains('beard')) {
    final beard = m.hairColor == 0 ? '#4A3328' : hairColor;
    b.write('<path d="M62 128 Q62 172 100 174 Q138 172 138 128 Q130 146 114 144 Q100 149 86 144 Q70 146 62 128Z" fill="$beard"/>'
        '<path d="M90 146 Q100 151 110 146" stroke="${_mix(beard, '#000000', .25)}" stroke-width="2" fill="none" opacity=".6"/>');
  }
  b.write(switch (mood) {
    'focus' => '<path d="M95 138 L105 138" stroke="$_ink" stroke-width="3.2" stroke-linecap="round"/>',
    'happy' => '<path d="M90 134 Q100 134 110 134 Q108 146 100 146 Q92 146 90 134Z" fill="$_ink"/><path d="M94 142 Q100 139 106 142 Q100 146 94 142Z" fill="#FF8E8E"/>',
    _ => '<path d="M93 136 Q100 143 107 136" stroke="$_ink" stroke-width="3.2" fill="none" stroke-linecap="round"/>',
  });
  if (face.contains('moustache')) {
    b.write('<path d="M100 134 Q92 128 84 131 Q80 133 82 137 Q90 134 100 137 Q110 134 118 137 Q120 133 116 131 Q108 128 100 134Z" fill="$hairColor"/>');
  }
  final acc = hallItem(HallSlot.acc, m.acc);
  for (final i in worn) {
    // A playing sound puts the ordinary headphones on, under any hat.
    if (identical(i, acc) && phones && !i.phones) b.write(_phones);
    b.write(identical(i, hairItem) ? _hairPainted(i.top, m.hairColor) : i.top);
  }
  if (phones && acc == null) b.write(_phones);
  return b.toString();
}


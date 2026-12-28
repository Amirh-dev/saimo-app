/// The study hall character as saved on the server. Since Mochi (Dec 2026)
/// the app draws [HallAvatar.mochi]; the anime fields stay only because
/// installed builds before Mochi still read and draw them, so they are kept
/// as they were and round-trip unchanged.
library;

import 'dart:math' as math;

import 'package:simo_learn/features/study_hall/hall_feeling.dart';
import 'package:simo_learn/features/study_hall/hall_mochi.dart';

const hallSkins = ['#FFE8DA', '#F8D9C4', '#EBC2A2', '#C99A76', '#8F6449'];
const hallHairColors = ['#2B2433', '#4A3328', '#7A4B33', '#C58B5A', '#EBCB8B', '#E79AAF', '#8FA6D8', '#B9B6C9'];
const hallEyeColors = ['#6B4130', '#C27A2C', '#3D6FB6', '#3E8A63', '#7E58B5', '#B8354A'];
const hallTopColors = ['#6F7C8F', '#2E3A59', '#B4A89A', '#3F5B4F', '#C98B7A', '#E8E1D6', '#8E7CA8', '#23232B'];

/// Items of the old anime character (by best day); kept for old builds.
const _legacyRewards = {'beanie', 'scarf', 'goldphones', 'star', 'gradcap'};

const hallHairs = ['long', 'wavy', 'twin', 'pony', 'bob', 'bun', 'wolf', 'spiky', 'ahoge', 'short', 'side', 'curly', 'buzz'];

class HallAvatar {
  const HallAvatar({
    this.skin = 1,
    this.hair = 'short',
    this.hairColor = 0,
    this.eyes = 'sharp',
    this.eyeColor = 0,
    this.blush = false,
    this.brows = 'thick',
    this.mouth = 'smile',
    this.face = 'strong',
    this.beard = 'none',
    this.top = 'hoodie',
    this.topColor = 1,
    this.accessories = const {'headphones'},
    this.boy = true,
    this.reward = '',
    this.mochi,
  });

  /// The Mochi look; null for characters saved before Mochi.
  final HallMochi? mochi;

  /// What to draw: the saved Mochi, or one made from the old character.
  HallMochi get look => mochi ?? HallMochi.fromLegacy(this);

  /// Old builds' reward item, or ''.
  final String reward;

  final int skin;
  final String hair;
  final int hairColor;
  final String eyes;
  final int eyeColor;
  final bool blush;
  final String brows;
  final String mouth;
  final String face;
  final String beard;
  final String top;
  final int topColor;
  final Set<String> accessories;

  /// Boys get their own build: broader shoulders, a thicker neck, a squarer
  /// jaw, smaller sharp eyes without lashes, low straight brows, no blush.
  final bool boy;

  HallAvatar copyWith({
    int? skin, String? hair, int? hairColor, String? eyes, int? eyeColor, bool? blush, String? brows,
    String? mouth, String? face, String? beard, String? top, int? topColor, Set<String>? accessories, bool? boy, String? reward, HallMochi? mochi,
  }) =>
      HallAvatar(
        skin: skin ?? this.skin, hair: hair ?? this.hair, hairColor: hairColor ?? this.hairColor, eyes: eyes ?? this.eyes,
        eyeColor: eyeColor ?? this.eyeColor, blush: blush ?? this.blush, brows: brows ?? this.brows, mouth: mouth ?? this.mouth,
        face: face ?? this.face, beard: beard ?? this.beard, top: top ?? this.top, topColor: topColor ?? this.topColor,
        accessories: accessories ?? this.accessories, boy: boy ?? this.boy, reward: reward ?? this.reward, mochi: mochi ?? this.mochi,
      );

  Map<String, dynamic> toJson() => {
        'skin': skin, 'hair': hair, 'hairColor': hairColor, 'eyes': eyes, 'eyeColor': eyeColor, 'blush': blush,
        'brows': brows, 'mouth': mouth, 'face': face, 'beard': beard, 'top': top, 'topColor': topColor,
        'accessories': accessories.toList(), 'boy': boy, if (reward.isNotEmpty) 'reward': reward,
        if (mochi != null) 'mochi': mochi!.toJson(),
      };

  static HallAvatar fromJson(Map<String, dynamic> j) {
    int idx(String k, int max, int d) => ((j[k] as num?)?.toInt() ?? d).clamp(0, max - 1);
    // Missing parts take the defaults of the character's side.
    final boy = j['boy'] != false;
    return HallAvatar(
      skin: idx('skin', hallSkins.length, 1),
      hair: hallHairs.contains(j['hair']) ? j['hair'] as String : 'short',
      hairColor: idx('hairColor', hallHairColors.length, 0),
      eyes: (j['eyes'] as String?) ?? (boy ? 'sharp' : 'sparkle'),
      eyeColor: idx('eyeColor', hallEyeColors.length, 0),
      blush: (j['blush'] as bool?) ?? !boy,
      brows: (j['brows'] as String?) ?? (boy ? 'thick' : 'thin'),
      mouth: (j['mouth'] as String?) ?? 'smile',
      face: (j['face'] as String?) ?? (boy ? 'strong' : 'soft'),
      beard: (j['beard'] as String?) ?? 'none',
      top: (j['top'] as String?) ?? 'hoodie',
      topColor: idx('topColor', hallTopColors.length, 1),
      accessories: {for (final a in (j['accessories'] as List? ?? const [])) a as String},
      boy: boy,
      reward: _legacyRewards.contains(j['reward']) ? j['reward'] as String : '',
      mochi: j['mochi'] is Map ? HallMochi.fromJson((j['mochi'] as Map).cast<String, dynamic>()) : null,
    );
  }

  /// Everybody who has not saved a character yet.
  static const fallback = HallAvatar(mochi: HallMochi());

  /// Somebody without a saved character: a look of their own, picked from
  /// their id so it stays the same.
  static HallAvatar seeded(String id) {
    var h = 0;
    for (final c in id.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    const hairs = ['quiff', 'bangs', 'tuft', 'none'], outfits = ['hoodie', 'tee', 'sweater'], accs = ['phones', 'none', 'glasses'];
    return HallAvatar(
      mochi: HallMochi(
        color: h % hallMochiColors.length,
        hair: hairs[h ~/ 8 % hairs.length],
        outfit: outfits[h ~/ 32 % outfits.length],
        acc: accs[h ~/ 96 % accs.length],
      ),
    );
  }
}

/// A whole `<svg>` for [a], in the coordinates the screens were laid out in:
/// origin at the bottom centre, about 172 high. With [silhouette] set, every
/// part is that one colour (the far-away figures in other windows). [phones]
/// puts headphones on (a sound is playing); [mood] is normal, focus or happy.
/// Premium hair, hats and wings reach higher and wider: [viewBox] then grows
/// in its own proportions, so nothing is cut off and frames stay as they are.
/// The mood picked today («مود روز») is the face everywhere, for everybody.
String hallAvatarSvg(HallAvatar a, {String? silhouette, String viewBox = '-60 -176 120 172', bool phones = false, String mood = 'normal', DateTime? now}) {
  final feeling = silhouette == null ? a.look.feelingAt(now ?? DateTime.now()) : null;
  return hallMochiSvg(a.look,
      silhouette: silhouette,
      viewBox: a.look.needsRoom ? _roomier(viewBox) : feeling != null ? _wider(viewBox) : viewBox,
      phones: phones,
      mood: mood,
      feeling: feeling);
}

/// Room at the sides for a mood's little signs (Zzz, hearts), as far as the
/// frame's height allows without making Mochi smaller.
String _wider(String viewBox) {
  final [x, y, w, h] = [for (final v in viewBox.split(' ')) double.parse(v)];
  final wide = math.max(w, math.min(148.0, h));
  return '${x + w / 2 - wide / 2} $y $wide $h';
}

String _roomier(String viewBox) {
  final [x, y, w, h] = [for (final v in viewBox.split(' ')) double.parse(v)];
  final top = math.min(y, -198.0), tall = y + h - top, wide = w * tall / h;
  return '${(x + w / 2 - wide / 2).toStringAsFixed(1)} $top ${wide.toStringAsFixed(1)} $tall';
}

/// [hallAvatarSvg] for a bare look (the wardrobe's previews).
String hallMochiSvg(HallMochi m, {String? silhouette, String viewBox = '-60 -176 120 172', bool phones = false, String mood = 'normal', bool pet = false, HallFeeling? feeling}) {
  var g = hallMochiElements(m, phones: phones, mood: mood, pet: pet, feeling: feeling);
  if (silhouette != null) {
    g = g
        .replaceAllMapped(RegExp(r'(fill|stroke)="(#[0-9A-Fa-f]{6}|url\(#[^)]*\))"'), (m) => '${m[1]}="$silhouette"')
        .replaceAll(RegExp(r' opacity="[.0-9]+"'), '');
  }
  return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="$viewBox"><g transform="translate(0 -2) scale(.9) translate(-100 -200)">$g</g></svg>';
}



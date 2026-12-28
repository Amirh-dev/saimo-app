import 'package:simo_learn/features/study_hall/hall_feeling.dart';
import 'package:simo_learn/features/study_hall/hall_mochi.dart';

/// Moods on characters whose own drawing covers the face (Dec 2026, mockup:
/// design-previews/skin-moods). Such a skin leaves out its own eyes and mouth
/// and draws the mood's its own way: in light on the robot's screen, in the
/// holes of the hero's mask, between beard and moustache. The parts to leave
/// out are found by the start of their path; the wardrobe comes from the
/// server, so a redrawn skin simply keeps the part that is not found.
class HallMoodFace {
  const HallMoodFace({required this.cheeks, required this.face, required this.top});

  /// In place of the mood's cheeks and the skin's own [HallItem.face] and
  /// [HallItem.top]. The mood's eyes and mouth are in [top].
  final String cheeks, face, top;
}

const _ink = '#2A2230', _body = '#FEDCBA';
final _tag = RegExp('<[^>]+>');
final _firstX = RegExp(r'(?:translate\(|cx="|x="|M)(-?[\d.]+)');
final _firstY = RegExp(r'(?:translate\([\d.]+ |cy="| y="|M[\d.]+ )(-?[\d.]+)');

/// The top-level elements of an SVG fragment.
List<String> _elements(String svg) {
  final out = <String>[], part = StringBuffer();
  var depth = 0;
  for (final m in _tag.allMatches(svg)) {
    final e = m[0]!;
    part.write(e);
    if (e.startsWith('</')) {
      depth--;
    } else if (!e.endsWith('/>')) {
      depth++;
    }
    if (depth == 0) {
      out.add(part.toString());
      part.clear();
    }
  }
  return out;
}

double _first(RegExp r, String e) => double.tryParse(r.firstMatch(e)?[1] ?? '') ?? 0;

/// The mouth itself, and the signs around the face (hearts, Zzz, a tear).
(String, String) _splitMouth(String mouth) {
  final own = StringBuffer(), signs = StringBuffer();
  for (final e in _elements(mouth)) {
    final x = _first(_firstX, e), y = _first(_firstY, e);
    (x >= 84 && x <= 114 && y >= 130 && y <= 152 ? own : signs).write(e);
  }
  return (own.toString(), signs.toString());
}

/// One eye with its brow.
String _eye(String eyes, {required bool right}) => [
  for (final e in _elements(eyes))
    if ((_first(_firstX, e) > 100) == right) e,
].join();

String _scaled(String svg, double scale, double cx, double cy, {double dx = 0, double dy = 0}) =>
    '<g transform="translate(${cx + dx} ${cy + dy}) scale($scale) translate(${-cx} ${-cy})">$svg</g>';

/// Ink drawn as light [on] a dark ground.
String _lit(String svg, String light, String on) => svg.replaceAll('#FFFFFF', on).replaceAll(_ink, light);

List<String> _without(List<String> parts, List<String> marks) => [
  for (final p in parts)
    if (!marks.any(p.contains)) p,
];

/// [insert] right before the part with [mark], or at the end without it.
String _before(List<String> parts, String mark, String insert) {
  final i = parts.indexWhere((p) => p.contains(mark));
  return i < 0 ? parts.join() + insert : (parts.sublist(0, i) + [insert] + parts.sublist(i)).join();
}

String _after(List<String> parts, String mark, String insert) {
  final i = parts.lastIndexWhere((p) => p.contains(mark));
  return i < 0 ? parts.join() + insert : (parts.sublist(0, i + 1) + [insert] + parts.sublist(i + 1)).join();
}

/// Brows the skins draw themselves; a mood with brows of its own replaces them.
const _brows = [
  'M71 109 Q80 103 90 108', // the bearded
  'M69 107 L91 113', // Beethoven
  'M74 110 L92 115', // vampires
  'M72 106 L92 110', // ogres
  'M110 108 Q120 101', 'M72 112 L90 114', // kings
  'M65 100 Q76 94', // the mad scientist
];
const _beardMouth = 'M94 143 Q100 148 106 143', _lipstick = 'M94 139 Q100 136';

final _cache = <(HallItem, String), HallMoodFace?>{};

/// How [skin] shows [f], or null when its face is free and the mood is drawn
/// as on plain Mochi.
HallMoodFace? hallMoodFace(HallItem skin, HallFeeling f) => _cache.putIfAbsent((skin, f.id), () => _draw(skin, f));

HallMoodFace? _draw(HallItem skin, HallFeeling f) {
  final (mouth, signs) = _splitMouth(f.mouth);
  final eyes = f.eyes;
  // These scowl all the time, so their brows go for every mood.
  final scowls = const {'ogre', 'ogre_f', 'vampire', 'vampire_f', 'legend_vampire', 'famous_beethoven'}.contains(skin.id);
  final top = _without(_elements(skin.top), f.ownBrows || scowls ? _brows : const []);
  HallMoodFace made(String top, {String face = '', String? cheeks}) => HallMoodFace(cheeks: cheeks ?? f.cheeks, face: face, top: top);

  switch (skin.id) {
    case 'robot' || 'robot_f':
      final light = skin.id == 'robot' ? '#5AF0D0' : '#F07AB8';
      final parts = _without(top, const ['M74 124 Q81 116', 'M90 140 h20', 'M70 117 l-6']);
      return made(
        _after(
              parts,
              '<rect x="57" y="107"',
              '<rect x="57" y="107" width="86" height="43" rx="14" fill="$light" opacity=".10"/>'
                  '${_scaled(_lit(eyes + mouth, light, '#2A3040'), .8, 100, 130, dy: 1.5)}',
            ) +
            signs,
        face: skin.face,
        cheeks: '',
      );
    case 'scientist':
      final parts = _without(top, const [
        'r="4" fill="$_ink"', 'r="1.4" fill="#FFFFFF"', 'r="8.4"', 'cx="118" cy="117.5"', // pupils
        'M80 143 Q100 150', 'M82 144.500', 'M92 147 V152', 'cx="102" cy="157"', // the grin
      ]);
      // On the lenses, one bigger than the other, and under the white hair.
      return made(
        _before(
              parts,
              'M58.3 94.4',
              _scaled(_eye(eyes, right: false), 1, 81, 121, dx: -1) +
                  _scaled(_eye(eyes, right: true), 1.3, 119, 121, dx: 2) +
                  _scaled(mouth, 1.15, 100, 142, dy: 5),
            ) +
            signs,
        face: skin.face,
      );
    case 'tired':
      // The bags under the eyes stay.
      return made(
        _after(_without(top, const ['M91 141 Q95 137']), 'cx="100" cy="140" rx="12.5"', eyes + mouth) + signs,
        face: '<path d="M73 133 Q81 140 89 133 Q82 145 73 133Z M111 133 Q119 140 127 133 Q118 145 111 133Z" fill="#A48FBD" opacity=".6"/>',
      );
    case 'hippie':
      final parts = [
        for (final p in _without(top, const ['M73 122 Q80 128', 'M88 143 Q100 153'])) p.replaceAll('opacity="0.55"', 'opacity="0.28"'),
      ];
      return made(_after(parts, 'M95 120 Q100 116', eyes + mouth) + signs, face: skin.face);
    case 'dj' || 'dj_f':
      const visor = 'M60 112 Q100 104 140 112 L138 130 Q120 136 104 128 L96 128 Q80 136 62 130Z';
      final parts = _without(top, const ['M70 116 L84', 'M110 116 L124', _lipstick]);
      return made(
        _after(parts, visor, _onLens(eyes, '<path d="$visor"/>', skin.id == 'dj' ? '#5AD0F0' : '#F78CC6', '#1A1A22', .84)) + mouth + signs,
        face: skin.face,
      );
    case 'hero' || 'hero_f':
      // Wider holes in the mask.
      final parts = [
        for (final p in _without(top, const ['M74 122 Q81 115', _lipstick])) p.replaceAll('rx="8" ry="6.4"', 'rx="11.5" ry="9.6"'),
      ];
      return made(
        _after(
              parts,
              'rx="11.5" ry="9.6"',
              _scaled(_eye(eyes, right: false), .86, 81, 121) + _scaled(_eye(eyes, right: true), .86, 119, 121),
            ) +
            mouth +
            signs,
        face: skin.face,
      );
    case 'ogre' || 'ogre_f':
      final parts = _without(top, const ['M90 135 Q100 145', 'M82 136 Q100 139', 'M84 137 Q100 140', 'M92 150 Q100 144', _lipstick]);
      return made(
        '$eyes${parts.join()}${_scaled(mouth, 1.2, 100, 142, dy: 2)}'
        '<path d="M83 146 L86 137 L90 146Z M110 146 L114 137 L117 146Z" fill="#FFF8E8"/>$signs',
        face: skin.face,
      );
    case 'vampire' || 'vampire_f' || 'legend_vampire':
      final parts = _without(top, const [
        'M95 139 L97', 'M90 135 Q100 145', 'M86 134 Q100 140', 'M94 146 Q100 142', 'M87 135 Q100 139', 'M89 136 L92 148', //
        'cx="78" cy="122" r="1.6"', 'cx="114" cy="122" r="1.6"', _lipstick,
      ]);
      // Fangs only under a mouth that smiles; they would hide the others.
      final fangs = const {'happy', 'excited', 'love'}.contains(f.id)
          ? '<path d="M91 141 L93.5 149 L96 141.6Z M104 141.6 L106.5 149 L109 141Z" fill="#FFFFFF" stroke="#D9CFE2" stroke-width=".8"/>'
          : '';
      return made('${parts.join()}$eyes$mouth$fangs$signs', face: skin.face);
    case 'king' || 'legend_king':
      // The wink goes; the mouth sits under the moustache.
      final parts = _without(top, const ['r="9.4"', 'M73 123 Q81 117', 'M92 137 Q100 144', 'M92 141 Q102 146']);
      return made('${parts.join()}$eyes${_scaled(mouth, .95, 100, 142, dy: 6)}$signs', face: skin.face);
    case 'famous_beethoven':
      return made('${_without(top, const ['M92 142 Q100 138']).join()}$eyes$mouth$signs', face: skin.face);
  }
  if (skin.top.contains(_beardMouth)) {
    return made(
      _before(
            _without(top, const [_beardMouth]),
            'M100 134 Q90 127',
            '<ellipse cx="100" cy="148" rx="17" ry="10" fill="$_body"/>${_scaled(mouth, .92, 100, 142, dy: 6)}',
          ) +
          eyes +
          signs,
      face: skin.face,
    );
  }
  return null;
}

String _onLens(String eyes, String lens, String light, String dark, double scale) =>
    '<clipPath id="moodlens">$lens</clipPath><g clip-path="url(#moodlens)">${_scaled(_lit(eyes, light, dark), scale, 100, 121, dy: -.5)}</g>';

/// The mood's eyes on glasses that hide them, or '' for every other item.
String hallMoodOnGlasses(HallItem? acc, HallFeeling f) => switch (acc?.id) {
  'shades' => _onLens(
    f.eyes,
    '<path d="M70 114 h22 q2 0 2 3 q-2 13 -13 13 q-11 0 -13 -13 q0 -3 2 -3Z M108 114 h22 q2 0 2 3 q-2 13 -13 13 q-11 0 -13 -13 q0 -3 2 -3Z"/>',
    '#FFFFFF',
    '#23232B',
    .8,
  ),
  // Red hearts would vanish on the pink ones.
  'heartglasses' => _onLens(
    f.eyes.replaceAll('#F03E63', _ink),
    '<path transform="translate(81 123) scale(2.1)" d="$_heart"/><path transform="translate(119 123) scale(2.1)" d="$_heart"/>',
    '#FFFFFF',
    '#F0607A',
    .8,
  ),
  'holo' => _onLens(
    f.eyes,
    '<path d="M54 108 Q100 98 146 108 L143 130 Q124 142 108 133 Q100 128 92 133 Q76 142 57 130Z"/>',
    '#FFFFFF',
    '#5B3FA0',
    .95,
  ),
  _ => '',
};
const _heart = 'M0 5 C-8 -1 -6 -7 -2.5 -7 C-1 -7 0 -6 0 -5 C0 -6 1 -7 2.5 -7 C6 -7 8 -1 0 5Z';

/// How a companion moves: always a breath, now and then a blink, and a habit
/// of its own (a chick hops, a penguin waddles, a ghost floats).
///
/// Moves are plain functions of time, so a still frame is just t = 0 and
/// tests can look at any moment. The drawing itself comes from the server and
/// is moved as a whole; only the closed eyes are drawn here ([hallPetBlink]).
library;

import 'dart:math' as math;

/// One moment of a companion. Shifts are in the 200 box, [angle] in radians;
/// all of it is around the middle of its feet.
class HallPetPose {
  const HallPetPose({this.dx = 0, this.dy = 0, this.angle = 0, this.sx = 1, this.sy = 1});
  final double dx, dy, angle, sx, sy;

  HallPetPose operator +(HallPetPose o) => HallPetPose(dx: dx + o.dx, dy: dy + o.dy, angle: angle + o.angle, sx: sx * o.sx, sy: sy * o.sy);
}

enum HallPetHabit { hop, waddle, sway, dance, float, stretch, curious }

/// Companions this app does not know yet (new ones come from the server)
/// are curious.
HallPetHabit hallPetHabit(String id) => switch (id) {
      'chick' || 'sparrow' || 'hamster' => HallPetHabit.hop,
      'penguin' || 'hedgehog' => HallPetHabit.waddle,
      'panda' || 'moonbunny' || 'owl' => HallPetHabit.sway,
      'cactus' => HallPetHabit.dance,
      'ghost' || 'robot' || 'axolotl' || 'simurgh' => HallPetHabit.float,
      'snail' || 'turtle' => HallPetHabit.stretch,
      _ => HallPetHabit.curious,
    };

/// The moves repeat after this many seconds, without a jump.
const hallPetLoop = 12.0;

/// How long a tapped companion jumps, in seconds.
const hallPetJoy = 1.1;

double _wave(double t, double period) => math.sin(t / period * 2 * math.pi);

/// 0 outside [from]..[from]+[length], 0 to 1 inside.
double _part(double t, double from, double length) => t < from || t > from + length ? 0 : (t - from) / length;

/// Rises and falls softly over 0..1.
double _swell(double p) => math.sin(p * math.pi) * math.sin(p * math.pi);

/// One jump over 0..1: crouch, fly, land.
HallPetPose _jump(double p, double high) {
  if (p <= 0 || p >= 1) return const HallPetPose();
  if (p < .2) {
    final k = math.sin(p / .2 * math.pi / 2);
    return HallPetPose(sx: 1 + .09 * k, sy: 1 - .12 * k);
  }
  if (p < .75) {
    final q = (p - .2) / .55, up = 4 * q * (1 - q);
    // Stretched on the way, and still a little crouched at both ends.
    final k = 1 - up;
    return HallPetPose(dy: -high * up, sx: 1 + .09 * k - .05 * up, sy: 1 - .12 * k + .07 * up);
  }
  final k = 1 - (p - .75) / .25;
  return HallPetPose(sx: 1 + .09 * k, sy: 1 - .12 * k);
}

/// The pose at [seconds]. [calm] (the timer runs) keeps only the breath, so
/// nothing pulls the eye away from studying.
HallPetPose hallPetPose(String id, double seconds, {bool calm = false}) {
  final t = seconds % hallPetLoop;
  final breath = HallPetPose(sx: 1 - .010 * _wave(t, 3), sy: 1 + .020 * _wave(t, 3));
  final habit = hallPetHabit(id);
  if (calm) return habit == HallPetHabit.float ? breath + HallPetPose(dy: -2 - 1.5 * _wave(t, 4)) : breath;
  return breath +
      switch (habit) {
        // Two quick hops, later one more.
        HallPetHabit.hop => _jump(_part(t, 2, .55), 13) + _jump(_part(t, 2.6, .55), 9) + _jump(_part(t, 8, .6), 14),
        // Rocks from foot to foot, twice a loop.
        HallPetHabit.waddle => () {
            final a = _part(t, 1.5, 3), b = _part(t, 7.5, 3);
            final p = a + b, on = _swell(p), step = math.sin(p * 6 * math.pi);
            return HallPetPose(angle: .13 * on * step, dx: 3 * on * step, dy: -2.5 * on * step.abs());
          }(),
        HallPetHabit.sway => HallPetPose(angle: .055 * _wave(t, 4)) + _jump(_part(t, 6.6, .6), 7),
        // Small beats all the time, then a little spin of the hips.
        HallPetHabit.dance => () {
            final on = _swell(_part(t, 1, 5)) + _swell(_part(t, 7, 4));
            final beat = _wave(t, 1);
            return HallPetPose(angle: .12 * on * beat, dy: -3 * on * beat.abs(), sy: 1 + .03 * on * _wave(t, .5));
          }(),
        HallPetHabit.float => HallPetPose(dy: -5 - 4 * _wave(t, 3), dx: 2.5 * _wave(t, 6), angle: .045 * _wave(t, 6)),
        // Reaches out slowly and comes back.
        HallPetHabit.stretch => () {
            final on = _swell(_part(t, 1.5, 4)) + _swell(_part(t, 7, 4));
            return HallPetPose(sx: 1 + .08 * on, sy: 1 - .05 * on, dx: -3 * on);
          }(),
        // Tilts its head, looks, tilts the other way, and a small hop.
        HallPetHabit.curious => HallPetPose(angle: .11 * _swell(_part(t, 1.5, 2.2)) - .11 * _swell(_part(t, 5, 2.2))) + _jump(_part(t, 9, .6), 10),
      };
}

/// The jump of a tapped companion, [p] from 0 to 1: up with a wiggle, and
/// once more, smaller.
HallPetPose hallPetJoyPose(double p) =>
    _jump((p / .6).clamp(0, 1), 24) + _jump(((p - .6) / .4).clamp(0, 1), 10) + HallPetPose(angle: .12 * math.sin(p * 4 * math.pi) * (1 - p));

/// Its eyes are shut now: three short blinks a loop, two of them in a row.
bool hallPetBlinks(double seconds) {
  final t = seconds % hallPetLoop;
  return const [3.6, 7.2, 7.45].any((from) => t >= from && t < from + .14);
}

const _ink = '#2A2230';
String _tag(String shape, String fill) => '<$shape [^>]*fill="$fill"[^>]*/>';
final _eye = RegExp('(?:${_tag('ellipse', '#FFD34D')})?${_tag('(?:circle|ellipse)', _ink)}${_tag('circle', '#FFFFFF')}');
final _pandaEye = RegExp('${_tag('circle', '#FFFFFF')}${_tag('circle', _ink)}');
final _owlEyes = RegExp('(${_tag('circle', _ink)})(${_tag('circle', _ink)})${_tag('circle', '#FFFFFF')}${_tag('circle', '#FFFFFF')}');

double _num(String tag, String name) => double.parse(RegExp(' $name="(-?[0-9.]+)"').firstMatch(tag)!.group(1)!);

/// A happy shut eye: it suits the jump, and a blink is too short to tell.
String _lid(double x, double y, double r, [String color = _ink]) =>
    '<path d="M${(x - r).toStringAsFixed(1)} ${(y + r * .4).toStringAsFixed(1)} q${r.toStringAsFixed(1)} ${(-r * 1.4).toStringAsFixed(1)} ${(2 * r).toStringAsFixed(1)} 0" '
    'stroke="$color" stroke-width="2.6" fill="none" stroke-linecap="round"/>';

/// [svg] with the eyes shut, or null when it has no open eyes this app knows
/// (the fox and the robot always smile with them).
String? hallPetBlink(String svg) {
  if (_owlEyes.hasMatch(svg)) {
    return svg.replaceAllMapped(_owlEyes, (m) => [for (final e in [m[1]!, m[2]!]) _lid(_num(e, 'cx'), _num(e, 'cy'), 6.5)].join());
  }
  if (_eye.hasMatch(svg)) {
    final found = [for (final m in _eye.allMatches(svg)) m[0]!];
    // Mirrored halves repeat the same eye; a shiny nose stands alone.
    final twice = {for (final f in found) if (found.where((o) => o == f).length > 1) f};
    return svg.replaceAllMapped(_eye, (m) {
      final eye = m[0]!;
      if (twice.isNotEmpty && !twice.contains(eye)) return eye;
      final dark = RegExp(_tag('(?:circle|ellipse)', _ink)).firstMatch(eye)![0]!;
      return _lid(_num(dark, 'cx'), _num(dark, 'cy'), 5.5);
    });
  }
  if (_pandaEye.hasMatch(svg)) {
    return svg.replaceAllMapped(_pandaEye, (m) => _lid(_num(m[0]!, 'cx'), _num(m[0]!, 'cy'), 4.4, '#FFFFFF'));
  }
  return null;
}

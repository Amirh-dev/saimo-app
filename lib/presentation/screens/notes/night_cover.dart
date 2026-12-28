import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The drawn covers, the same by day and by night: each cover design has five
/// small night scenes in its own colour family, so a shelf stays varied. Drawn on a 300×400 sheet by [NightCoverPainter].
enum NightScene {
  // pink
  lights(0xFF3A1147, 0xFF8E2560, 0xFFE2557F, 0xFFB3255F, 0xFFFF8FB4),
  blossom(0xFF2B1145, 0xFF7A2A6A, 0xFFE87A9B, 0xFFB3255F, 0xFFFF9DBB),
  bulbs(0xFF351038, 0xFF7D1F52, 0xFFC9426C, 0xFFA62257, 0xFFFFA3BD),
  // blue
  graph(0xFF0C1F66, 0xFF1B46B8, 0xFF3D7BF2, 0xFF2456CF, 0xFF7FB0FF),
  orbits(0xFF0A1547, 0xFF1C3A9E, 0xFF3C6FE0, 0xFF2456CF, 0xFF8DB6FF),
  jellyfish(0xFF08205A, 0xFF0F4C9C, 0xFF2C8BDB, 0xFF1C5DB0, 0xFF86C4FF),
  // yellow
  sunset(0xFF43194F, 0xFFC4452F, 0xFFFFB443, 0xFFB4561A, 0xFFFFC65C),
  desert(0xFF2E1B4D, 0xFF8F4A3A, 0xFFF0A04A, 0xFFA85A14, 0xFFFFCB73),
  balloons(0xFF3A2458, 0xFFB4583F, 0xFFFFC765, 0xFFA8560F, 0xFFFFD27F),
  // mint
  moonSea(0xFF062A3F, 0xFF0A5F66, 0xFF12A37E, 0xFF0B7A5E, 0xFF5FE8B6),
  aurora(0xFF04182E, 0xFF07425A, 0xFF0D7A6E, 0xFF0B7A5E, 0xFF6DF0C0),
  pond(0xFF05302F, 0xFF0B6156, 0xFF1C9A7C, 0xFF0B7A5E, 0xFF7DEBC2),
  // lilac
  constellation(0xFF1B1150, 0xFF4628A6, 0xFF8A5CF0, 0xFF5F3CC4, 0xFFBBA0FF),
  ringed(0xFF1A0F45, 0xFF43229A, 0xFF7A4BDD, 0xFF5F3CC4, 0xFFC4ABFF),
  galaxy(0xFF120B38, 0xFF351C82, 0xFF6A3CC8, 0xFF5F3CC4, 0xFFB79BFF),
  // peach
  bubbles(0xFF4B1534, 0xFFB23A2C, 0xFFFF8A4C, 0xFFB8481C, 0xFFFFA870),
  lanterns(0xFF2A1038, 0xFF7A2A3A, 0xFFD9653A, 0xFFB0431A, 0xFFFFB27A),
  campfire(0xFF1F1638, 0xFF5A2A40, 0xFFB8503A, 0xFFB0431A, 0xFFFFA468),
  // pink, slanted
  meteors(0xFF2A1158, 0xFF8B2A86, 0xFFF0609A, 0xFFA42A78, 0xFFFF9DC6),
  retroSun(0xFF1D0E4A, 0xFF7A2390, 0xFFFF5F9E, 0xFFA42A78, 0xFFFF8FCB),
  fireworks(0xFF1E0F40, 0xFF5E1F70, 0xFFB03A86, 0xFF97266E, 0xFFFFA0D2),
  // blue, ruled
  paperPlane(0xFF0A2350, 0xFF0F5C96, 0xFF27A9D6, 0xFF10649B, 0xFF74D4F7),
  whale(0xFF061B42, 0xFF0B4A80, 0xFF1C8DBE, 0xFF10649B, 0xFF7FD6F5),
  snowPeak(0xFF0B1E4A, 0xFF245E9E, 0xFF7CC0E8, 0xFF1D6299, 0xFFA3DDF7),
  // mint, checked
  city(0xFF07303A, 0xFF0C6A5E, 0xFF38BE8C, 0xFF0C7358, 0xFF7FEBBB),
  forest(0xFF052A2C, 0xFF0B5A4C, 0xFF3FA97E, 0xFF0C7358, 0xFF8CEBBE),
  leaves(0xFF04261F, 0xFF0A4F3C, 0xFF17805A, 0xFF0C7358, 0xFF76E3A8),
  // lilac, moon
  moonClouds(0xFF10164A, 0xFF2F3BA6, 0xFF7C83F5, 0xFF3B45B5, 0xFFA6B0FF),
  rocket(0xFF0E1140, 0xFF2A2F8E, 0xFF5F63DB, 0xFF3B45B5, 0xFFABB3FF),
  observatory(0xFF0B1038, 0xFF26307F, 0xFF6A6FD2, 0xFF3B45B5, 0xFFB3BAFF),
  // two more of each colour, in the same order
  flamingo(0xFF341045, 0xFF8A2A62, 0xFFE8688F, 0xFFB3255F, 0xFFFF9DBB),
  hearts(0xFF3A0F3C, 0xFF8C2156, 0xFFD94A74, 0xFFA62257, 0xFFFFA3BD),
  sailboat(0xFF0B1B58, 0xFF1F4AB4, 0xFF5B95F5, 0xFF2456CF, 0xFF8DB6FF),
  satellite(0xFF081238, 0xFF16307F, 0xFF2D5FCB, 0xFF2456CF, 0xFF7FB0FF),
  sunflowers(0xFF33204F, 0xFF9A4A3C, 0xFFF2A94C, 0xFFA85A14, 0xFFFFD27F),
  lighthouse(0xFF2C1A4E, 0xFF94433F, 0xFFF5A74E, 0xFFB4561A, 0xFFFFC65C),
  turtle(0xFF0A5560, 0xFF0B6E68, 0xFF0A4A50, 0xFF0B7A5E, 0xFF5FE8B6),
  bamboo(0xFF042A30, 0xFF0A5750, 0xFF17866A, 0xFF0B7A5E, 0xFF7DEBC2),
  crystals(0xFF180E48, 0xFF3D2196, 0xFF6F45D6, 0xFF5F3CC4, 0xFFC4ABFF),
  butterflies(0xFF20134F, 0xFF4F2EAA, 0xFF9266EE, 0xFF5F3CC4, 0xFFBBA0FF),
  autumn(0xFF3D1438, 0xFF973528, 0xFFEE7A42, 0xFFB8481C, 0xFFFFB27A),
  fox(0xFF27153E, 0xFF6E2C44, 0xFFCF6242, 0xFFB0431A, 0xFFFFA870),
  kite(0xFF2C1460, 0xFF8A3096, 0xFFF277A8, 0xFFA42A78, 0xFFFF9DC6),
  tulips(0xFF22104A, 0xFF6F2580, 0xFFD6558F, 0xFF97266E, 0xFFFFA0D2),
  umbrella(0xFF0C2C5C, 0xFF14649E, 0xFF35A6CF, 0xFF10649B, 0xFF74D4F7),
  penguin(0xFF081E4C, 0xFF155C98, 0xFF45ABD8, 0xFF10649B, 0xFFA3DDF7),
  mushrooms(0xFF042630, 0xFF0A544C, 0xFF1E8C6A, 0xFF0C7358, 0xFF7FEBBB),
  cabin(0xFF062C38, 0xFF0D6660, 0xFF44B690, 0xFF0C7358, 0xFF8CEBBE),
  owl(0xFF0F1446, 0xFF2C3698, 0xFF666DE0, 0xFF3B45B5, 0xFFA6B0FF),
  ufo(0xFF0C0F3A, 0xFF272C86, 0xFF5459CC, 0xFF3B45B5, 0xFFABB3FF);

  const NightScene(this._top, this._mid, this._bottom, this._ink, this._tab);

  final int _top, _mid, _bottom, _ink, _tab;

  List<Color> get sky => [Color(_top), Color(_mid), Color(_bottom)];

  /// «دفتر» on the paper label.
  Color get ink => Color(_ink);

  /// The chapter tabs.
  Color get tab => Color(_tab);

  /// How many scenes each cover design has.
  static const perCover = _first + _added;

  /// The first scenes come three per design, the later ones two per design.
  static const _first = 3, _added = 2, _designs = 10;

  /// The scenes of cover design number [cover].
  static List<NightScene> family(int cover) => [
        for (var i = 0; i < _first; i++) values[cover * _first + i],
        for (var i = 0; i < _added; i++) values[_designs * _first + cover * _added + i],
      ];

  /// The scene of cover design number [cover] for [seed].
  static NightScene of(int cover, String seed) {
    var h = 7;
    for (final c in seed.codeUnits) {
      h = (h * 33 + c) & 0x3fffffff;
    }
    // Two names in five get an added scene; the rest keep the one they had.
    final slot = ((h >> 5) ^ (h >> 13) ^ (h * 7)) % 1000003 % perCover;
    return family(cover)[slot < _first ? (h ^ (h >> 7)) % _first : slot];
  }
}

class NightCoverPainter extends CustomPainter {
  const NightCoverPainter(this.scene);

  final NightScene scene;

  static const _white = Color(0xFFFFFFFF);

  @override
  bool shouldRepaint(NightCoverPainter old) => old.scene != scene;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / 300, size.height / 400);
    const sheet = Rect.fromLTWH(0, 0, 300, 400);
    canvas.drawRect(
        sheet,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: const Alignment(0.3, 1), colors: scene.sky, stops: const [0, 0.55, 1]).createShader(sheet));
    _draw(canvas);
    canvas.restore();
  }

  // --- small tools ---------------------------------------------------------

  static Paint _fill(int argb) => Paint()..color = Color(argb);

  static Paint _line(int argb, double w) => Paint()
    ..color = Color(argb)
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static void _glow(Canvas c, double x, double y, double r, int rgb, [double a = 0.75]) {
    final o = Offset(x, y);
    final color = Color(0xFF000000 | rgb);
    c.drawCircle(o, r, Paint()..shader = RadialGradient(colors: [color.withValues(alpha: a), color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: o, radius: r)));
  }

  static void _dot(Canvas c, double x, double y, double r, int argb) => c.drawCircle(Offset(x, y), r, _fill(argb));

  static void _stars(Canvas c, int n, int seed, {int rgb = 0xFFFFFF, double bottom = 400}) {
    final r = math.Random(seed);
    for (var i = 0; i < n; i++) {
      c.drawCircle(Offset(r.nextDouble() * 300, r.nextDouble() * bottom), 0.9 + r.nextDouble() * 1.7,
          Paint()..color = Color(0xFF000000 | rgb).withValues(alpha: 0.35 + r.nextDouble() * 0.6));
    }
  }

  static void _spark(Canvas c, double x, double y, double r, [int argb = 0xFFFFFFFF]) {
    final k = r * 0.13;
    c.drawPath(
        Path()
          ..moveTo(x, y - r)
          ..quadraticBezierTo(x + k, y - k, x + r, y)
          ..quadraticBezierTo(x + k, y + k, x, y + r)
          ..quadraticBezierTo(x - k, y + k, x - r, y)
          ..quadraticBezierTo(x - k, y - k, x, y - r)
          ..close(),
        _fill(argb));
  }

  static void _moon(Canvas c, double x, double y, double r, {int body = 0xFFFFF1C2, int crater = 0xFFEFD892, int glow = 0xFFF2C4}) {
    _glow(c, x, y, r * 2.3, glow);
    _dot(c, x, y, r, body);
    _dot(c, x - r * 0.32, y - r * 0.28, r * 0.2, crater);
    _dot(c, x + r * 0.36, y + r * 0.2, r * 0.26, crater);
    _dot(c, x - r * 0.12, y + r * 0.52, r * 0.12, crater);
  }

  static Path _poly(List<double> p, {bool close = true}) {
    final path = Path()..moveTo(p[0], p[1]);
    for (var i = 2; i < p.length; i += 2) {
      path.lineTo(p[i], p[i + 1]);
    }
    if (close) path.close();
    return path;
  }

  /// Ground: a soft curve from the left edge to the right, filled down.
  static Path _hill(double left, double mid, double right) => Path()
    ..moveTo(0, left)
    ..cubicTo(80, mid, 190, mid, 300, right)
    ..lineTo(300, 400)
    ..lineTo(0, 400)
    ..close();

  static Path _wave(double y, double shift, {double len = 50, double h = 12, bool filled = true}) {
    final p = Path()..moveTo(shift, y);
    for (var x = shift; x < 340; x += len * 2) {
      p
        ..relativeQuadraticBezierTo(len / 2, -h * 2, len, 0)
        ..relativeQuadraticBezierTo(len / 2, h * 2, len, 0);
    }
    if (filled) {
      p
        ..lineTo(420, 420)
        ..lineTo(shift, 420)
        ..close();
    }
    return p;
  }

  static void _pine(Canvas c, double x, double base, double h, int argb) {
    final p = _fill(argb);
    for (var i = 0; i < 3; i++) {
      final top = base - h + i * h * 0.24, w = h * (0.17 + i * 0.08);
      c.drawPath(_poly([x, top, x + w, top + h * 0.42, x - w, top + h * 0.42]), p);
    }
    c.drawRect(Rect.fromLTWH(x - h * 0.03, base - h * 0.12, h * 0.06, h * 0.14), p);
  }

  // --- the scenes ----------------------------------------------------------

  void _draw(Canvas c) {
    switch (scene) {
      case NightScene.lights:
        const lit = {1, 8, 15, 24, 27, 33};
        for (var i = 0; i < 35; i++) {
          final x = 30 + i % 5 * 60.0, y = 20 + i ~/ 5 * 60.0;
          if (lit.contains(i)) {
            _glow(c, x, y, 24, 0xFFB3CE);
            _dot(c, x, y, 7.5, 0xFFFFE3EC);
          } else {
            _dot(c, x, y, 5, 0x59FFA9C6);
          }
        }
      case NightScene.blossom:
        _stars(c, 12, 3, rgb: 0xFFE1EF, bottom: 260);
        _moon(c, 82, 78, 40, body: 0xFFFFE9EE, crater: 0xFFF6C9D6, glow: 0xFFC6DA);
        c.drawPath(
            Path()
              ..moveTo(310, 70)
              ..cubicTo(260, 84, 236, 60, 178, 86)
              ..moveTo(310, 262)
              ..cubicTo(270, 286, 262, 326, 176, 340)
              ..cubicTo(140, 346, 110, 340, 84, 356),
            _line(0xFF43183F, 7));
        void flower(double x, double y, double s) {
          for (var i = 0; i < 5; i++) {
            final a = i * math.pi * 0.4 - math.pi / 2;
            _dot(c, x + math.cos(a) * s * 0.62, y + math.sin(a) * s * 0.62, s * 0.52, i.isEven ? 0xFFFFC4D6 : 0xFFFFD6E2);
          }
          _dot(c, x, y, s * 0.28, 0xFFE4567F);
        }
        for (final f in const [
          [178.0, 86.0, 17.0], [256.0, 76.0, 19.0], [272.0, 298.0, 18.0], [196.0, 337.0, 20.0], [84.0, 356.0, 17.0]
        ]) {
          flower(f[0], f[1], f[2]);
        }
        for (final p in const [[28.0, 300.0], [150.0, 118.0], [140.0, 384.0]]) {
          c.save();
          c.translate(p[0], p[1]);
          c.rotate(p[0]);
          c.drawOval(const Rect.fromLTWH(-7, -4, 14, 8), _fill(0xFFFFC4D6));
          c.restore();
        }
      case NightScene.bulbs:
        _stars(c, 12, 8, rgb: 0xFFE1EF);
        for (final (i, y) in const [42.0, 312.0].indexed) {
          final sag = i.isEven ? 62.0 : 46.0;
          c.drawPath(
              Path()
                ..moveTo(-10, y - 20)
                ..quadraticBezierTo(150, y - 20 + sag * 2, 310, y - 30),
              _line(0xFF5E1A45, 3.5));
          const colors = [0xFFFFD27F, 0xFFFF9DBB, 0xFFA9E8FF, 0xFFFFF0C2];
          for (var k = 0; k < 5; k++) {
            final t = (k + 0.5) / 5;
            final x = (1 - t) * (1 - t) * -10 + 2 * t * (1 - t) * 150 + t * t * 310;
            final yy = (1 - t) * (1 - t) * (y - 20) + 2 * t * (1 - t) * (y - 20 + sag * 2) + t * t * (y - 30);
            final col = colors[(k + i) % 4];
            _glow(c, x, yy + 13, 27, col & 0xFFFFFF, 0.6);
            c.drawRect(Rect.fromLTWH(x - 3.5, yy, 7, 6), _fill(0xFF5E1A45));
            c.drawOval(Rect.fromCenter(center: Offset(x, yy + 14), width: 15, height: 19), _fill(col));
          }
        }
      case NightScene.graph:
        for (var i = 0; i < 12; i++) {
          final p = i * 38 + 8.0;
          c.drawLine(Offset(0, p), Offset(300, p), _line(0x42A9C8FF, 1.6));
          c.drawLine(Offset(p, 0), Offset(p, 400), _line(0x42A9C8FF, 1.6));
        }
        final curve = Path()
          ..moveTo(-10, 60)
          ..cubicTo(60, 60, 80, 330, 160, 330)
          ..cubicTo(240, 330, 250, 90, 310, 70);
        c.drawPath(curve, _line(0x338FD0FF, 16));
        c.drawPath(curve, _line(0xFFD5ECFF, 4.5));
        for (final p in const [[38.0, 92.0], [160.0, 330.0], [274.0, 97.0]]) {
          _glow(c, p[0], p[1], 24, 0xA9CBFF);
          _dot(c, p[0], p[1], 7.5, 0xFFFFFFFF);
        }
      case NightScene.orbits:
        _stars(c, 40, 12, rgb: 0xDCE9FF);
        for (final r in const [90.0, 145.0, 200.0, 262.0]) {
          c.drawCircle(const Offset(150, 392), r + 34, _line(0x668DB6FF, 2));
        }
        _glow(c, 150, 392, 150, 0xFFD98A);
        _dot(c, 150, 392, 62, 0xFFFFD27F);
        void planet(double deg, double r, double s, int col, int shade) {
          final a = deg * math.pi / 180;
          final o = Offset(150 + math.cos(a) * (r + 34), 392 - math.sin(a) * (r + 34));
          c.drawCircle(o, s, _fill(col));
          c.save();
          c.clipPath(Path()..addOval(Rect.fromCircle(center: o, radius: s)));
          c.drawCircle(o.translate(s * 0.5, s * 0.45), s, _fill(shade));
          c.restore();
        }
        planet(152, 90, 12, 0xFFFF9C7A, 0xFFD96A55);
        planet(38, 145, 17, 0xFF7FE3E0, 0xFF45B5C4);
        planet(122, 262, 24, 0xFFC9B2FF, 0xFF957BE0);
        planet(62, 262, 14, 0xFFFFE3A1, 0xFFE3B261);
      case NightScene.jellyfish:
        final r = math.Random(4);
        for (var i = 0; i < 9; i++) {
          c.drawCircle(Offset(r.nextDouble() * 300, r.nextDouble() * 400), 2 + r.nextDouble() * 5, _line(0x66CBEBFF, 1.6));
        }
        void jelly(double x, double y, double s, int col, int light) {
          _glow(c, x, y, s * 2, light & 0xFFFFFF, 0.5);
          for (var i = -2; i <= 2; i++) {
            final tx = x + i * s * 0.34;
            final p = Path()..moveTo(tx, y);
            for (var k = 0; k < 3; k++) {
              final d = (k + i).isEven ? 1 : -1;
              p.relativeQuadraticBezierTo(d * s * 0.2, s * 0.24, 0, s * 0.48);
            }
            c.drawPath(p, _line(light, s * 0.07)..color = Color(light).withValues(alpha: 0.75));
          }
          c.drawPath(
              Path()
                ..moveTo(x - s, y + s * 0.1)
                ..cubicTo(x - s, y - s * 1.25, x + s, y - s * 1.25, x + s, y + s * 0.1)
                ..quadraticBezierTo(x + s * 0.75, y + s * 0.3, x + s * 0.5, y + s * 0.1)
                ..quadraticBezierTo(x + s * 0.25, y + s * 0.3, x, y + s * 0.1)
                ..quadraticBezierTo(x - s * 0.25, y + s * 0.3, x - s * 0.5, y + s * 0.1)
                ..quadraticBezierTo(x - s * 0.75, y + s * 0.3, x - s, y + s * 0.1)
                ..close(),
              _fill(col));
          c.drawOval(Rect.fromCenter(center: Offset(x - s * 0.35, y - s * 0.45), width: s * 0.5, height: s * 0.26), _fill(0x88FFFFFF));
        }
        jelly(210, 66, 44, 0xFFFF9FC6, 0xFFFFC9DF);
        jelly(76, 306, 38, 0xFF9FD8FF, 0xFFD3EEFF);
      case NightScene.sunset:
        for (var i = 0; i < 30; i += 2) {
          final a = i * math.pi / 15, b = a + math.pi / 15;
          c.drawPath(_poly([150, 345, 150 + 600 * math.cos(a), 345 + 600 * math.sin(a), 150 + 600 * math.cos(b), 345 + 600 * math.sin(b)]), _fill(0x2BFFD98A));
        }
        _stars(c, 16, 5, rgb: 0xFFE9C4, bottom: 120);
        _glow(c, 150, 345, 150, 0xFFE7A0);
        _dot(c, 150, 345, 72, 0xFFFFE08A);
        c.drawPath(_hill(352, 324, 336), _fill(0xFF8A2A35));
        c.drawPath(_hill(372, 356, 368), _fill(0xFF571B3F));
      case NightScene.desert:
        _stars(c, 34, 19, rgb: 0xFFEFD6, bottom: 230);
        _moon(c, 214, 74, 44);
        c.drawPath(_hill(300, 250, 320), _fill(0xFFB0593C));
        c.drawPath(_hill(350, 380, 300), _fill(0xFF87392F));
        c.drawPath(_hill(372, 340, 384), _fill(0xFF5B2432));
        void cactus(double x, double y, double s) {
          final p = _line(0xFF2F1A35, s * 0.26);
          c.drawPath(
              Path()
                ..moveTo(x, y)
                ..lineTo(x, y - s * 1.5)
                ..moveTo(x, y - s * 0.55)
                ..lineTo(x - s * 0.5, y - s * 0.55)
                ..lineTo(x - s * 0.5, y - s * 1.05)
                ..moveTo(x, y - s * 0.75)
                ..lineTo(x + s * 0.5, y - s * 0.75)
                ..lineTo(x + s * 0.5, y - s * 1.2),
              p);
        }
        cactus(62, 378, 56);
        cactus(250, 368, 34);
      case NightScene.balloons:
        _stars(c, 20, 33, rgb: 0xFFF1D6, bottom: 150);
        void balloon(double x, double y, double r, List<int> cols) {
          _glow(c, x, y + r * 0.4, r * 1.7, 0xFFE0A0, 0.5);
          final body = Path()
            ..moveTo(x - r * 0.28, y + r * 1.35)
            ..cubicTo(x - r * 0.5, y + r * 0.95, x - r, y + r * 0.6, x - r, y)
            ..arcToPoint(Offset(x + r, y), radius: Radius.circular(r))
            ..cubicTo(x + r, y + r * 0.6, x + r * 0.5, y + r * 0.95, x + r * 0.28, y + r * 1.35)
            ..close();
          c.save();
          c.clipPath(body);
          for (var i = 0; i < 5; i++) {
            c.drawRect(Rect.fromLTWH(x - r + i * r * 0.4, y - r, r * 0.41, r * 2.5), _fill(cols[i % 2]));
          }
          c.restore();
          c.drawPath(_poly([x - r * 0.24, y + r * 1.35, x - r * 0.18, y + r * 1.62], close: false), _line(0xFF4A2338, r * 0.04));
          c.drawPath(_poly([x + r * 0.24, y + r * 1.35, x + r * 0.18, y + r * 1.62], close: false), _line(0xFF4A2338, r * 0.04));
          c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - r * 0.23, y + r * 1.6, r * 0.46, r * 0.32), Radius.circular(r * 0.08)), _fill(0xFF5E2B33));
        }
        balloon(86, 62, 44, const [0xFFFF7F63, 0xFFFFE3AE]);
        balloon(238, 284, 50, const [0xFF7A4BB8, 0xFFFFC765]);
        balloon(250, 52, 22, const [0xFF46B5A8, 0xFFFFF1CE]);
        balloon(66, 316, 26, const [0xFFE0507A, 0xFFFFD6B0]);
        c.drawPath(_hill(388, 372, 392), _fill(0xFF8A3E3A));
      case NightScene.moonSea:
        _stars(c, 22, 9, rgb: 0xD8FFF0, bottom: 130);
        _glow(c, 222, 66, 70, 0xC9FFE8);
        _dot(c, 222, 66, 27, 0xFFEFFFF6);
        for (final (i, col) in const [0xFF0E7C78, 0xFF12927F, 0xFF17AC88, 0xFF26C798, 0xFF58E0B2].indexed) {
          final y = 178 + i * 46.0, o = i.isOdd ? -50.0 : 0.0;
          c.drawPath(_wave(y, o), _fill(col));
          c.drawPath(_wave(y, o, filled: false), _line(0x99D6FFEF, 3));
        }
      case NightScene.aurora:
        _stars(c, 46, 21, rgb: 0xDFFFF3, bottom: 280);
        for (final (i, col) in const [0x5CF2B8, 0x4FD6E8, 0xA98BFF].indexed) {
          final y = 60 + i * 44.0;
          final top = Path()
            ..moveTo(-10, y + 60)
            ..cubicTo(60, y - 40, 120, y + 90, 190, y + 10)
            ..cubicTo(230, y - 34, 270, y + 20, 310, y - 30);
          final band = Path.from(top)
            ..lineTo(310, y + 110)
            ..cubicTo(270, y + 160, 230, y + 100, 190, y + 150)
            ..cubicTo(120, y + 220, 60, y + 100, -10, y + 190)
            ..close();
          c.drawPath(
              band,
              Paint()
                ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF000000 | col).withValues(alpha: 0.6), Color(0xFF000000 | col).withValues(alpha: 0)])
                    .createShader(Rect.fromLTWH(0, y - 30, 300, 200)));
          c.drawPath(top, _line(0xB0000000 | col, 3.5));
        }
        c.drawPath(_poly([-10, 400, -10, 340, 50, 282, 92, 326, 142, 270, 204, 338, 246, 296, 310, 350, 310, 400]), _fill(0xFF0A4A56));
        c.drawPath(_poly([50, 282, 70, 303, 56, 308, 44, 302, 30, 302]), _fill(0xFFCFF5EA));
        c.drawPath(_poly([142, 270, 166, 296, 150, 302, 136, 294, 121, 295]), _fill(0xFFCFF5EA));
        c.drawPath(_hill(374, 350, 366), _fill(0xFF05303C));
        for (final p in const [[28.0, 378.0, 46.0], [58.0, 384.0, 34.0], [236.0, 382.0, 40.0], [270.0, 376.0, 54.0]]) {
          _pine(c, p[0], p[1], p[2], 0xFF04222C);
        }
      case NightScene.pond:
        for (final (o, n) in const [(Offset(64, 60), 3), (Offset(236, 340), 3)]) {
          for (var i = 1; i <= n; i++) {
            c.drawOval(Rect.fromCenter(center: o, width: i * 40, height: i * 24), _line(0xB3FFFFFF & 0x00FFFFFF | ((0x80 - i * 18) << 24), 2.2));
          }
        }
        void pad(double x, double y, double r, double turn, int col) {
          c.drawArc(Rect.fromCenter(center: Offset(x, y), width: r * 2, height: r * 1.3), turn, math.pi * 1.8, true, _fill(col));
        }
        pad(212, 96, 44, 0.3, 0xFF2FB885);
        pad(82, 344, 50, 3.6, 0xFF2FB885);
        void lotus(double x, double y, double s) {
          for (final (a, col) in const [(-1.1, 0xFFFFA9C6), (1.1, 0xFFFFA9C6), (-0.55, 0xFFFFC4D8), (0.55, 0xFFFFC4D8), (0.0, 0xFFFFE3EC)]) {
            c.save();
            c.translate(x, y);
            c.rotate(a);
            c.drawPath(
                Path()
                  ..moveTo(0, 0)
                  ..quadraticBezierTo(-s * 0.42, -s * 0.6, 0, -s)
                  ..quadraticBezierTo(s * 0.42, -s * 0.6, 0, 0),
                _fill(col));
            c.restore();
          }
        }
        lotus(208, 98, 36);
        lotus(80, 346, 42);
        for (final p in const [[128.0, 34.0], [20.0, 250.0], [172.0, 300.0]]) {
          _glow(c, p[0], p[1], 15, 0xFFF3A0, 0.9);
          _dot(c, p[0], p[1], 2.8, 0xFFFFFBD6);
        }
      case NightScene.constellation:
        _stars(c, 48, 31, rgb: 0xEDE5FF);
        for (final p in const [
          [42.0, 72.0, 108.0, 38.0, 176.0, 78.0, 252.0, 48.0, 236.0, 112.0],
          [40.0, 318.0, 104.0, 352.0, 170.0, 312.0, 232.0, 350.0, 268.0, 296.0]
        ]) {
          c.drawPath(_poly(p, close: false), _line(0x99D9CBFF, 2.2));
          for (var i = 0; i < p.length; i += 2) {
            _glow(c, p[i], p[i + 1], 24, 0xD9CBFF, 0.6);
            _spark(c, p[i], p[i + 1], i % 3 == 0 ? 19 : 12);
          }
        }
      case NightScene.ringed:
        _stars(c, 50, 14, rgb: 0xEDE5FF);
        void saturn(double x, double y, double r, int col, int band, int ring) {
          _glow(c, x, y, r * 2.2, ring & 0xFFFFFF, 0.4);
          c.save();
          c.translate(x, y);
          c.rotate(-0.38);
          final rr = Rect.fromCenter(center: Offset.zero, width: r * 3.7, height: r * 1.05);
          c.drawArc(rr, math.pi, math.pi, false, _line(ring, r * 0.2)..strokeCap = StrokeCap.butt);
          c.drawCircle(Offset.zero, r, _fill(col));
          c.clipPath(Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: r)));
          c.drawRect(Rect.fromLTWH(-r, -r * 0.5, r * 2, r * 0.22), _fill(band));
          c.drawRect(Rect.fromLTWH(-r, r * 0.42, r * 2, r * 0.3), _fill(band));
          c.restore();
          c.save();
          c.translate(x, y);
          c.rotate(-0.38);
          c.drawArc(rr, 0, math.pi, false, _line(ring, r * 0.2)..strokeCap = StrokeCap.butt);
          c.restore();
        }
        saturn(190, 78, 40, 0xFFFFB98A, 0xFFF19A72, 0xFFFFE0B8);
        saturn(74, 330, 26, 0xFF8FD8F0, 0xFF66B9DD, 0xFFD5F2FF);
        _dot(c, 246, 332, 18, 0xFFD98BE8);
        _dot(c, 240, 327, 5, 0xFFBE6BD0);
        _spark(c, 50, 60, 14);
        _spark(c, 164, 376, 11);
      case NightScene.galaxy:
        _stars(c, 22, 27, rgb: 0xEDE5FF);
        c.save();
        c.translate(150, 200);
        c.rotate(-0.5);
        c.scale(1, 0.72);
        _glow(c, 0, 0, 210, 0xA57BFF, 0.5);
        final rnd = math.Random(6);
        for (var arm = 0; arm < 2; arm++) {
          for (var i = 0; i < 90; i++) {
            final t = i / 90, a = arm * math.pi + t * 7.2 + (rnd.nextDouble() - 0.5) * 0.5, r = 34 + t * 185;
            const cols = [0xFFFFFFFF, 0xFFFFC7E6, 0xFFC9B2FF, 0xFF9FD8FF];
            _dot(c, math.cos(a) * r + (rnd.nextDouble() - 0.5) * 16, math.sin(a) * r + (rnd.nextDouble() - 0.5) * 16, 1.4 + rnd.nextDouble() * 3.6, cols[rnd.nextInt(4)]);
          }
        }
        c.restore();
      case NightScene.bubbles:
        for (final b in const [
          [60.0, 66.0, 46.0], [250.0, 52.0, 20.0], [234.0, 336.0, 58.0], [62.0, 352.0, 22.0]
        ]) {
          final x = b[0], y = b[1], r = b[2], o = Offset(x, y);
          _glow(c, x, y, r * 1.45, 0xFFD9B0, 0.4);
          c.drawCircle(
              o,
              r,
              Paint()
                ..shader = const RadialGradient(center: Alignment(-0.3, -0.4), radius: 0.95, colors: [Color(0xFFFFE3BD), Color(0xFFFF9D5C), Color(0xFFE05A34)], stops: [0, 0.55, 1])
                    .createShader(Rect.fromCircle(center: o, radius: r)));
          c.drawArc(Rect.fromCircle(center: o, radius: r * 0.68), math.pi * 1.08, math.pi * 0.34, false, _line(0xD9FFF3E4, r * 0.1));
        }
      case NightScene.lanterns:
        _stars(c, 16, 41, rgb: 0xFFE7CF, bottom: 300);
        void lantern(double x, double y, double s) {
          _glow(c, x, y, s * 2.1, 0xFFC070, 0.7);
          final body = Path()
            ..moveTo(x - s * 0.5, y + s * 0.7)
            ..quadraticBezierTo(x - s * 0.95, y - s * 0.2, x - s * 0.55, y - s * 0.75)
            ..quadraticBezierTo(x, y - s * 1.05, x + s * 0.55, y - s * 0.75)
            ..quadraticBezierTo(x + s * 0.95, y - s * 0.2, x + s * 0.5, y + s * 0.7)
            ..close();
          c.drawPath(
              body,
              Paint()
                ..shader = const LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [Color(0xFFFFF0B8), Color(0xFFFFB057), Color(0xFFE8663A)])
                    .createShader(Rect.fromCircle(center: Offset(x, y), radius: s)));
          c.drawOval(Rect.fromCenter(center: Offset(x, y + s * 0.7), width: s, height: s * 0.2), _fill(0xFFB23F2C));
        }
        for (final l in const [
          [214.0, 70.0, 44.0], [70.0, 54.0, 24.0], [76.0, 336.0, 40.0], [232.0, 344.0, 24.0]
        ]) {
          lantern(l[0], l[1], l[2]);
        }
      case NightScene.campfire:
        _stars(c, 50, 52, rgb: 0xFFE9D8, bottom: 260);
        _moon(c, 70, 66, 26);
        for (final p in const [[24.0, 350.0, 150.0], [70.0, 346.0, 104.0], [236.0, 348.0, 118.0], [280.0, 352.0, 170.0]]) {
          _pine(c, p[0], p[1], p[2], 0xFF3A1D3A);
        }
        c.drawPath(_hill(344, 326, 340), _fill(0xFF2A142F));
        c.drawPath(_poly([32, 368, 88, 284, 144, 368]), _fill(0xFFFF8A55));
        c.drawPath(_poly([88, 284, 144, 368, 110, 368]), _fill(0xFFD95F3F));
        c.drawPath(_poly([70, 368, 88, 318, 104, 368]), _fill(0xFF5B2432));
        _glow(c, 212, 350, 92, 0xFFB45A);
        void flame(double s, int col) => c.drawPath(
            Path()
              ..moveTo(212 - s * 0.5, 366)
              ..cubicTo(212 - s * 0.95, 366 - s * 0.7, 212 - s * 0.1, 366 - s * 0.8, 212, 366 - s * 1.75)
              ..cubicTo(212 + s * 0.2, 366 - s * 1.0, 212 + s * 0.95, 366 - s * 0.7, 212 + s * 0.5, 366)
              ..close(),
            _fill(col));
        flame(40, 0xFFFF7A3C);
        flame(27, 0xFFFFB347);
        flame(14, 0xFFFFF0B8);
        c.drawLine(const Offset(184, 374), const Offset(240, 364), _line(0xFF6B2F2C, 9));
        c.drawLine(const Offset(184, 364), const Offset(240, 374), _line(0xFF7E3A31, 9));
        for (final p in const [[196.0, 276.0], [226.0, 268.0], [240.0, 296.0], [180.0, 300.0]]) {
          _dot(c, p[0], p[1], 2.6, 0xFFFFCF87);
        }
      case NightScene.meteors:
        _stars(c, 14, 63, rgb: 0xFFE1EF);
        for (final m in const [
          [70.0, 110.0, 150.0, 7.0], [214.0, 74.0, 110.0, 5.0], [206.0, 352.0, 150.0, 8.0], [48.0, 356.0, 90.0, 5.0]
        ]) {
          final l = m[2], w = m[3];
          c.save();
          c.translate(m[0], m[1]);
          c.rotate(-math.pi / 4);
          final tail = Rect.fromLTWH(0, -w / 2, l, w);
          c.drawRRect(RRect.fromRectAndRadius(tail, Radius.circular(w / 2)), Paint()..shader = const LinearGradient(colors: [_white, Color(0x00FFB9DA)]).createShader(tail));
          _glow(c, 0, 0, w * 2.6, 0xFFD0E4);
          _dot(c, 0, 0, w * 0.8, 0xFFFFFFFF);
          c.restore();
        }
      case NightScene.retroSun:
        _stars(c, 14, 71, rgb: 0xFFE1F2, bottom: 200);
        _glow(c, 150, 120, 170, 0xFF7FB8, 0.6);
        c.save();
        c.clipPath(Path()..addOval(Rect.fromCircle(center: const Offset(150, 134), radius: 96)));
        const sun = Rect.fromLTWH(54, 38, 192, 192);
        for (final (top, bottom) in const [(38.0, 120.0), (125.0, 148.0), (155.0, 174.0), (183.0, 198.0), (209.0, 219.0)]) {
          c.drawRect(Rect.fromLTRB(54, top, 246, bottom),
              Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE27F), Color(0xFFFF6FA8)]).createShader(sun));
        }
        c.restore();
        c.drawRect(const Rect.fromLTWH(0, 262, 300, 138), _fill(0xFF2A1160));
        for (var i = -5; i <= 5; i++) {
          c.drawLine(Offset(150 + i * 28, 262), Offset(150 + i * 120, 400), _line(0xB3FF7FC4, 1.8));
        }
        for (final y in const [262.0, 278.0, 305.0, 348.0]) {
          c.drawLine(Offset(0, y), Offset(300, y), _line(0xB3FF7FC4, 1.8));
        }
      case NightScene.fireworks:
        _stars(c, 14, 81, rgb: 0xFFE1F2);
        void burst(double x, double y, double r, int col, int n) {
          _glow(c, x, y, r * 1.2, col & 0xFFFFFF, 0.45);
          for (var i = 0; i < n; i++) {
            final a = i * 2 * math.pi / n;
            final long = i.isEven ? 1.0 : 0.68;
            c.drawLine(Offset(x + math.cos(a) * r * 0.26, y + math.sin(a) * r * 0.26), Offset(x + math.cos(a) * r * long * 0.84, y + math.sin(a) * r * long * 0.84), _line(col, r * 0.05));
            _dot(c, x + math.cos(a) * r * long, y + math.sin(a) * r * long, r * 0.055, 0xFFFFFFFF);
          }
        }
        burst(88, 70, 58, 0xFFFFC46B, 12);
        burst(218, 334, 58, 0xFF8FE3FF, 12);
        burst(246, 64, 26, 0xFFFF8FC4, 10);
      case NightScene.paperPlane:
        for (var y = 44.0; y < 400; y += 33) {
          c.drawLine(Offset(0, y), Offset(300, y), _line(0x57B7EAFF, 2));
        }
        c.drawLine(const Offset(58, 0), const Offset(58, 400), _line(0x40FF7D6B, 12));
        c.drawLine(const Offset(58, 0), const Offset(58, 400), _line(0xFFFF9585, 3.5));
        final trail = Path()
          ..moveTo(84, 372)
          ..cubicTo(150, 384, 176, 338, 140, 326)
          ..cubicTo(104, 314, 110, 372, 178, 350)
          ..cubicTo(214, 338, 226, 318, 236, 300);
        for (final m in trail.computeMetrics()) {
          for (var d = 0.0; d < m.length; d += 12) {
            final o = m.getTangentForOffset(d)!.position;
            _dot(c, o.dx, o.dy, 2.1, 0xFFE3F7FF);
          }
        }
        c.drawPath(_poly([280, 262, 212, 290, 236, 299, 246, 322]), _fill(0xFFFFFFFF));
        c.drawPath(_poly([280, 262, 236, 299, 246, 322]), _fill(0xFFA9DDF5));
        _spark(c, 236, 56, 15);
        _spark(c, 102, 74, 9, 0xCCFFFFFF);
      case NightScene.whale:
        _stars(c, 34, 91, rgb: 0xDDF5FF, bottom: 160);
        _moon(c, 72, 66, 28, body: 0xFFEAF8FF, crater: 0xFFC3E4F5, glow: 0xBFEBFF);
        c.drawPath(_wave(250, -30, h: 9), _fill(0xFF14699C));
        final whale = Path()
          ..moveTo(48, 330)
          ..cubicTo(56, 262, 164, 250, 214, 300)
          ..cubicTo(232, 318, 250, 312, 256, 286)
          ..cubicTo(238, 284, 226, 268, 228, 252)
          ..cubicTo(246, 250, 260, 258, 266, 270)
          ..cubicTo(270, 256, 282, 248, 298, 252)
          ..cubicTo(298, 270, 286, 284, 272, 288)
          ..cubicTo(272, 344, 226, 372, 160, 372)
          ..cubicTo(92, 372, 46, 364, 48, 330)
          ..close();
        c.drawPath(whale, _fill(0xFF5CB8E6));
        c.save();
        c.clipPath(whale);
        c.drawOval(const Rect.fromLTWH(30, 334, 190, 70), _fill(0xFFE4F6FF));
        for (var i = 0; i < 4; i++) {
          c.drawLine(Offset(60 + i * 24, 350), Offset(66 + i * 24, 376), _line(0xFFA9D8EE, 3));
        }
        c.restore();
        _dot(c, 84, 318, 5, 0xFF0A2A50);
        for (final p in const [[122.0, 236.0, 4.0], [112.0, 248.0, 3.0], [134.0, 246.0, 3.0]]) {
          _dot(c, p[0], p[1], p[2], 0xFFE4F6FF);
        }
        c.drawPath(_wave(376, 0, h: 8), _fill(0xCC0B3F70));
        _spark(c, 212, 62, 14);
      case NightScene.snowPeak:
        _stars(c, 10, 99, rgb: 0xE9F7FF, bottom: 180);
        _dot(c, 226, 66, 28, 0xFFF2FAFF);
        _glow(c, 226, 66, 74, 0xDDF3FF, 0.6);
        c.drawPath(_poly([-20, 400, 90, 236, 190, 400]), _fill(0xFF3C78B4));
        c.drawPath(_poly([90, 236, 120, 286, 104, 278, 90, 294, 76, 278, 57, 286]), _fill(0xFFF2FAFF));
        c.drawPath(_poly([90, 400, 214, 252, 330, 400]), _fill(0xFF2B629E));
        c.drawPath(_poly([214, 252, 248, 296, 230, 290, 214, 306, 198, 288, 178, 295]), _fill(0xFFF2FAFF));
        c.drawPath(_hill(372, 352, 378), _fill(0xFFDDF1FC));
        for (final p in const [[36.0, 376.0, 54.0], [62.0, 382.0, 38.0], [262.0, 384.0, 50.0]]) {
          _pine(c, p[0], p[1], p[2], 0xFF1B4A7C);
        }
        final r = math.Random(17);
        for (var i = 0; i < 14; i++) {
          _dot(c, r.nextDouble() * 300, r.nextDouble() * 380, 1.8 + r.nextDouble() * 2.6, 0xD9FFFFFF);
        }
        c.save();
        c.translate(74, 74);
        for (var i = 0; i < 6; i++) {
          c.rotate(math.pi / 3);
          c.drawPath(_poly([0, 0, 0, -30], close: false), _line(0xFFFFFFFF, 3.2));
          c.drawPath(_poly([-8, -26, 0, -18, 8, -26], close: false), _line(0xFFFFFFFF, 2.8));
        }
        c.restore();
      case NightScene.city:
        _stars(c, 14, 15, rgb: 0xDFFFF1, bottom: 150);
        _glow(c, 70, 62, 60, 0xFFE9A8);
        _dot(c, 70, 62, 20, 0xFFFFF3C9);
        final r = math.Random(12);
        void tower(double x, double y, double w, int col, double lit) {
          c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, 420), const Radius.circular(5)), _fill(col));
          final n = ((w - 8) / 18).floor();
          for (var i = 0; i < n; i++) {
            for (var yy = y + 14; yy < 392; yy += 22) {
              // Dark windows are left out: only the lit ones show.
              if (r.nextDouble() >= lit) continue;
              c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x + (w - n * 18) / 2 + i * 18 + 3, yy, 12, 13), const Radius.circular(2.5)), _fill(0xFFFFD977));
            }
          }
        }
        tower(-6, 196, 72, 0xFF0D5A57, 0.12);
        tower(150, 150, 64, 0xFF0D5A57, 0.12);
        tower(56, 262, 84, 0xFF0A4349, 0.2);
        tower(206, 226, 100, 0xFF0A4349, 0.2);
        tower(128, 306, 86, 0xFF073139, 0.25);
      case NightScene.forest:
        _stars(c, 16, 23, rgb: 0xDFFFF1, bottom: 200);
        _moon(c, 218, 72, 34, body: 0xFFF4FFE0, crater: 0xFFD3E8B4, glow: 0xE2FFC4);
        for (var i = 0; i < 4; i++) {
          _pine(c, 20 + i * 88.0, 340, 150 + (i * 37 % 50), 0xFF17705A);
        }
        for (var i = 0; i < 3; i++) {
          _pine(c, 62 + i * 90.0, 376, 128 + (i * 29 % 44), 0xFF0C4C43);
        }
        c.drawPath(_hill(364, 350, 370), _fill(0xFF06302F));
        for (final p in const [[40.0, 312.0], [112.0, 366.0], [196.0, 330.0], [264.0, 372.0]]) {
          _glow(c, p[0], p[1], 16, 0xFFF08A, 0.9);
          _dot(c, p[0], p[1], 3, 0xFFFFFBD0);
        }
      case NightScene.leaves:
        void leaf(double x, double y, double s, double turn, int col, int vein) {
          c.save();
          c.translate(x, y);
          c.rotate(turn);
          c.drawPath(
              Path()
                ..moveTo(0, 0)
                ..cubicTo(-s * 0.62, -s * 0.3, -s * 0.5, -s * 0.95, 0, -s * 1.35)
                ..cubicTo(s * 0.5, -s * 0.95, s * 0.62, -s * 0.3, 0, 0),
              _fill(col));
          c.drawLine(Offset(0, s * 0.18), Offset(0, -s * 1.2), _line(vein, s * 0.035));
          for (var i = 1; i < 5; i++) {
            final yy = -s * 0.2 * i;
            c.drawLine(Offset(0, yy), Offset(-s * 0.27, yy - s * 0.2), _line(vein, s * 0.025));
            c.drawLine(Offset(0, yy), Offset(s * 0.27, yy - s * 0.2), _line(vein, s * 0.025));
          }
          c.restore();
        }
        for (final l in const [
          [310.0, 96.0, 124.0, -1.1, 0xFF1C8F62, 0xFF46BD8A], [-14.0, 60.0, 84.0, 1.3, 0xFF14724F, 0xFF2E9A70], //
          [-14.0, 400.0, 124.0, 0.8, 0xFF23A06F, 0xFF5AD49E], [300.0, 424.0, 100.0, -0.6, 0xFF14724F, 0xFF2E9A70]
        ]) {
          leaf(l[0] as double, l[1] as double, l[2] as double, l[3] as double, l[4] as int, l[5] as int);
        }
        for (final p in const [[118.0, 84.0], [178.0, 324.0], [276.0, 236.0]]) {
          _glow(c, p[0], p[1], 17, 0xFFF3A0, 0.9);
          _dot(c, p[0], p[1], 3, 0xFFFFFBD6);
        }
      case NightScene.moonClouds:
        _stars(c, 46, 88, rgb: 0xE8EBFF, bottom: 300);
        _moon(c, 212, 82, 50);
        _spark(c, 58, 62, 16);
        _spark(c, 104, 120, 9, 0xCCFFFFFF);
        void clouds(List<double> p, double flat, int argb) {
          var shape = Path()..addRect(Rect.fromLTWH(0, flat, 300, 60));
          for (var i = 0; i < p.length; i += 3) {
            shape = Path.combine(PathOperation.union, shape, Path()..addOval(Rect.fromCircle(center: Offset(p[i], p[i + 1]), radius: p[i + 2])));
          }
          c.drawPath(shape, _fill(argb));
        }
        clouds(const [40, 346, 44, 104, 330, 52, 180, 352, 48, 254, 328, 54], 346, 0xFF8F98F8);
        clouds(const [10, 392, 36, 76, 386, 38, 146, 398, 36, 216, 384, 40, 288, 394, 38], 390, 0xFFDCE0FF);
      case NightScene.rocket:
        _stars(c, 50, 101, rgb: 0xE8EBFF);
        _moon(c, 60, 64, 32);
        c.save();
        c.translate(214, 310);
        c.rotate(0.6);
        _glow(c, 0, 74, 46, 0xFFB45A);
        c.drawPath(_flame(0, 44, 17, 60), _fill(0xFFFF7A3C));
        c.drawPath(_flame(0, 44, 9, 36), _fill(0xFFFFE08A));
        c.drawPath(_poly([-24, 14, -44, 46, -22, 44]), _fill(0xFFFF6B7E));
        c.drawPath(_poly([24, 14, 44, 46, 22, 44]), _fill(0xFFE04C68));
        c.drawPath(
            Path()
              ..moveTo(-20, 46)
              ..cubicTo(-38, 0, -24, -44, 0, -66)
              ..cubicTo(24, -44, 38, 0, 20, 46)
              ..close(),
            _fill(0xFFF3F4FF));
        c.drawPath(
            Path()
              ..moveTo(-19, -40)
              ..quadraticBezierTo(-10, -58, 0, -66)
              ..quadraticBezierTo(10, -58, 19, -40)
              ..close(),
            _fill(0xFFFF6B7E));
        _dot(c, 0, -8, 13, 0xFF8F98F8);
        _dot(c, 0, -8, 8.5, 0xFF2A2F8E);
        c.restore();
        for (final p in const [[150.0, 366.0, 15.0], [128.0, 384.0, 20.0], [98.0, 396.0, 26.0], [60.0, 402.0, 32.0], [18.0, 406.0, 30.0]]) {
          _dot(c, p[0], p[1], p[2], 0xFFC5CAFF);
        }
        _spark(c, 226, 54, 16);
        _spark(c, 262, 122, 9, 0xCCFFFFFF);
      case NightScene.observatory:
        for (var i = 0; i < 8; i++) {
          final r = 30 + i * 36.0, a = (i * 1.7) % (2 * math.pi);
          final rect = Rect.fromCircle(center: const Offset(196, 86), radius: r);
          c.drawArc(rect, a, 1.5, false, _line(0x8CDDE2FF, 1.8));
          c.drawArc(rect, a + 2.4, 0.9, false, _line(0x66FFE9B8, 1.8));
        }
        _glow(c, 196, 86, 20, 0xFFFFFF);
        _dot(c, 196, 86, 4, 0xFFFFFFFF);
        c.drawPath(_hill(356, 300, 372), _fill(0xFF1C2466));
        c.drawRect(const Rect.fromLTWH(86, 312, 74, 40), _fill(0xFFCDD2FF));
        c.drawArc(const Rect.fromLTWH(80, 270, 86, 86), math.pi, math.pi, true, _fill(0xFFF0F1FF));
        c.save();
        c.translate(123, 312);
        c.rotate(0.6);
        c.drawRect(const Rect.fromLTWH(-7, -58, 14, 58), _fill(0xFF333C96));
        c.drawRect(const Rect.fromLTWH(-9, -64, 18, 10), _fill(0xFFFFC765));
        c.restore();
        c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(114, 328, 18, 24), const Radius.circular(9)), _fill(0xFFFFD977));
        c.drawPath(_hill(384, 344, 392), _fill(0xFF10164A));
        for (final p in const [[214.0, 378.0, 54.0], [244.0, 386.0, 72.0], [276.0, 390.0, 50.0], [28.0, 384.0, 48.0]]) {
          _pine(c, p[0], p[1], p[2], 0xFF10164A);
        }
      case NightScene.flamingo:
        _stars(c, 12, 111, rgb: 0xFFE1EF, bottom: 130);
        _moon(c, 214, 70, 36, body: 0xFFFFE9EE, crater: 0xFFF6C9D6, glow: 0xFFC6DA);
        c.drawPath(_wave(366, -20, h: 5), _fill(0x66FFD6E2));
        c.drawPath(_poly([146, 340, 146, 384], close: false), _line(0xFFB3255F, 4));
        c.drawPath(_poly([160, 340, 172, 358, 160, 384], close: false), _line(0xFFB3255F, 4));
        c.drawPath(
            Path()
              ..moveTo(122, 334)
              ..cubicTo(92, 326, 118, 304, 104, 292),
            _line(0xFFFFB3CC, 10));
        c.drawPath(
            Path()
              ..moveTo(116, 336)
              ..cubicTo(124, 304, 172, 300, 204, 330)
              ..cubicTo(180, 356, 124, 362, 116, 336)
              ..close(),
            _fill(0xFFFFB3CC));
        c.drawPath(
            Path()
              ..moveTo(140, 330)
              ..cubicTo(158, 314, 184, 318, 204, 330)
              ..cubicTo(184, 344, 152, 348, 140, 330)
              ..close(),
            _fill(0xFFFF8FB4));
        _dot(c, 102, 292, 10, 0xFFFFB3CC);
        c.drawPath(_poly([95, 288, 80, 298, 84, 306, 97, 299]), _fill(0xFF43183F));
        _dot(c, 100, 290, 2, 0xFF43183F);
      case NightScene.hearts:
        _stars(c, 12, 112, rgb: 0xFFE1EF);
        void heart(double x, double y, double s, int col) {
          _glow(c, x, y, s * 1.9, 0xFFC6DA, 0.4);
          c.drawPath(
              Path()
                ..moveTo(x, y + s)
                ..relativeCubicTo(-s * 0.3, s * 0.5, s * 0.3, s * 0.9, 0, s * 1.5),
              _line(0x99FFE1EF, 2));
          c.drawPath(
              Path()
                ..moveTo(x, y + s)
                ..cubicTo(x - s * 1.5, y, x - s * 0.95, y - s, x, y - s * 0.4)
                ..cubicTo(x + s * 0.95, y - s, x + s * 1.5, y, x, y + s)
                ..close(),
              _fill(col));
          c.save();
          c.translate(x - s * 0.5, y - s * 0.32);
          c.rotate(-0.6);
          c.drawOval(Rect.fromCenter(center: Offset.zero, width: s * 0.4, height: s * 0.2), _fill(0x99FFFFFF));
          c.restore();
        }
        heart(212, 66, 36, 0xFFFF7FA6);
        heart(74, 52, 20, 0xFFFFC4D6);
        heart(82, 330, 32, 0xFFFFA9C4);
        heart(230, 316, 20, 0xFFFFD6E2);
      case NightScene.sailboat:
        _stars(c, 16, 113, rgb: 0xDCE9FF, bottom: 250);
        _moon(c, 78, 66, 30);
        c.drawPath(_wave(346, -40, h: 6), _fill(0xFF1B46B8));
        c.drawPath(_poly([196, 350, 196, 282], close: false), _line(0xFF0C1F66, 4));
        c.drawPath(
            Path()
              ..moveTo(190, 284)
              ..quadraticBezierTo(152, 316, 146, 338)
              ..lineTo(190, 338)
              ..close(),
            _fill(0xFFFFFFFF));
        c.drawPath(
            Path()
              ..moveTo(202, 292)
              ..quadraticBezierTo(232, 318, 236, 338)
              ..lineTo(202, 338)
              ..close(),
            _fill(0xFFFFC765));
        c.drawPath(
            Path()
              ..moveTo(140, 346)
              ..lineTo(248, 346)
              ..quadraticBezierTo(238, 374, 218, 374)
              ..lineTo(166, 374)
              ..quadraticBezierTo(148, 372, 140, 346)
              ..close(),
            _fill(0xFFFF7F63));
        c.drawPath(_wave(370, 0, h: 6), _fill(0xFF123391));
      case NightScene.satellite:
        _stars(c, 20, 114, rgb: 0xDCE9FF, bottom: 300);
        _glow(c, 150, 520, 260, 0x8DB6FF, 0.6);
        _dot(c, 150, 520, 200, 0xFF5BA6FF);
        c.save();
        c.clipPath(Path()..addOval(Rect.fromCircle(center: const Offset(150, 520), radius: 200)));
        c.drawOval(const Rect.fromLTWH(60, 336, 96, 34), _fill(0xFF62D6A8));
        c.drawOval(const Rect.fromLTWH(112, 356, 70, 30), _fill(0xFF62D6A8));
        c.drawOval(const Rect.fromLTWH(214, 352, 90, 50), _fill(0xFF62D6A8));
        c.restore();
        c.save();
        c.translate(196, 70);
        c.rotate(-0.45);
        c.drawLine(const Offset(-60, 0), const Offset(60, 0), _line(0xFFDCE9FF, 4));
        for (final x in const [-72.0, 26.0]) {
          c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, -16, 46, 32), const Radius.circular(4)), _fill(0xFF7FB0FF));
          c.drawLine(Offset(x + 23, -16), Offset(x + 23, 16), _line(0xFF2456CF, 2));
          c.drawLine(Offset(x, 0), Offset(x + 46, 0), _line(0xFF2456CF, 2));
        }
        c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-17, -22, 34, 44), const Radius.circular(7)), _fill(0xFFF1F5FF));
        c.drawArc(const Rect.fromLTWH(-15, 16, 30, 30), math.pi, math.pi, true, _fill(0xFFFFC765));
        c.restore();
        _spark(c, 56, 58, 13);
      case NightScene.sunflowers:
        _stars(c, 14, 115, rgb: 0xFFEFD6, bottom: 130);
        _moon(c, 220, 66, 30);
        c.drawPath(_hill(382, 366, 384), _fill(0xFF6B2A35));
        void sunflower(double x, double y, double r) {
          c.drawPath(
              Path()
                ..moveTo(x, y)
                ..quadraticBezierTo(x + 6, y + r, x, 410),
              _line(0xFF4F7A3A, 6));
          for (var i = 0; i < 12; i++) {
            c.save();
            c.translate(x, y);
            c.rotate(i * math.pi / 6);
            c.drawOval(Rect.fromCenter(center: Offset(0, -r * 0.7), width: r * 0.38, height: r * 0.74), _fill(i.isEven ? 0xFFFFD04F : 0xFFFFBE3A));
            c.restore();
          }
          _dot(c, x, y, r * 0.46, 0xFF6B3322);
          _dot(c, x, y, r * 0.28, 0xFF8A4A2C);
        }
        sunflower(222, 344, 34);
        sunflower(88, 330, 44);
      case NightScene.lighthouse:
        _stars(c, 16, 116, rgb: 0xFFEFD6, bottom: 260);
        c.drawPath(_poly([222, 62, -10, 14, -10, 118]), Paint()..shader = const LinearGradient(begin: Alignment.centerRight, end: Alignment.centerLeft, colors: [Color(0xB3FFE9A8), Color(0x00FFE9A8)]).createShader(const Rect.fromLTWH(-10, 14, 232, 104)));
        c.drawPath(_hill(392, 372, 330), _fill(0xFF5B2432));
        final tower = _poly([204, 84, 240, 84, 254, 372, 190, 372]);
        c.drawPath(tower, _fill(0xFFFFF4E2));
        c.save();
        c.clipPath(tower);
        for (final y in const [106.0, 206.0, 306.0]) {
          c.drawRect(Rect.fromLTWH(180, y, 90, 42), _fill(0xFFE0563F));
        }
        c.restore();
        _glow(c, 222, 62, 46, 0xFFE9A8);
        c.drawRect(const Rect.fromLTWH(209, 48, 26, 30), _fill(0xFFFFE08A));
        c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(196, 76, 52, 9), const Radius.circular(3)), _fill(0xFF43194F));
        c.drawPath(_poly([202, 50, 222, 26, 242, 50]), _fill(0xFF43194F));
        c.drawPath(_wave(382, -20, h: 6), _fill(0xFF43194F));
      case NightScene.turtle:
        for (final (x, w) in const [(60.0, 34.0), (150.0, 50.0), (236.0, 30.0)]) {
          c.drawPath(_poly([x, -5, x + w, -5, x + w - 60, 300, x - w - 60, 300]),
              Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x40D6FFEF), Color(0x00D6FFEF)]).createShader(const Rect.fromLTWH(0, 0, 300, 300)));
        }
        for (final b in const [[236.0, 60.0, 9.0], [254.0, 92.0, 5.0], [56.0, 300.0, 6.0], [74.0, 280.0, 3.5]]) {
          c.drawCircle(Offset(b[0], b[1]), b[2], _line(0x99D6FFEF, 2));
        }
        c.save();
        c.translate(158, 336);
        c.rotate(-0.18);
        for (final (x, y, turn, w) in const [(-38.0, 22.0, 2.3, 54.0), (-34.0, -20.0, -2.5, 40.0), (46.0, 20.0, 0.9, 32.0)]) {
          c.save();
          c.translate(x, y);
          c.rotate(turn);
          c.drawOval(Rect.fromLTWH(-6, -9, w, 18), _fill(0xFF7DEBC2));
          c.restore();
        }
        c.drawOval(const Rect.fromLTWH(-94, -16, 40, 30), _fill(0xFF7DEBC2));
        _dot(c, -80, -4, 3, 0xFF05302F);
        c.drawOval(const Rect.fromLTWH(-62, -34, 124, 68), _fill(0xFF1F7F63));
        c.drawOval(const Rect.fromLTWH(-54, -29, 108, 54), _fill(0xFF2FB885));
        final plates = _line(0xFF1F7F63, 3.5);
        c.drawPath(_poly([-20, -14, 12, -14, 24, 0, 12, 14, -20, 14, -32, 0]), plates);
        for (final l in const [[-20.0, -14.0, -28.0, -26.0], [12.0, -14.0, 20.0, -26.0], [-20.0, 14.0, -28.0, 24.0], [12.0, 14.0, 20.0, 24.0], [24.0, 0.0, 52.0, 0.0], [-32.0, 0.0, -52.0, 0.0]]) {
          c.drawLine(Offset(l[0], l[1]), Offset(l[2], l[3]), plates);
        }
        c.restore();
      case NightScene.bamboo:
        _stars(c, 14, 118, rgb: 0xDFFFF3, bottom: 280);
        _moon(c, 132, 68, 34, body: 0xFFF4FFE0, crater: 0xFFD3E8B4, glow: 0xE2FFC4);
        void stalk(double x, double w, double shift, int col, int joint) {
          c.drawRect(Rect.fromLTWH(x, 0, w, 400), _fill(col));
          for (var y = shift; y < 400; y += 78) {
            c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 2, y, w + 4, 6), const Radius.circular(3)), _fill(joint));
          }
        }
        stalk(238, 13, 20, 0xFF167A62, 0xFF0F5E50);
        stalk(262, 22, 52, 0xFF35B98A, 0xFF8AF0C4);
        stalk(14, 18, 34, 0xFF259C78, 0xFF6DE0B2);
        void blade(double x, double y, double turn, double s) {
          c.save();
          c.translate(x, y);
          c.rotate(turn);
          c.drawPath(
              Path()
                ..moveTo(0, 0)
                ..quadraticBezierTo(s * 0.5, -s * 0.2, s, 0)
                ..quadraticBezierTo(s * 0.5, s * 0.2, 0, 0),
              _fill(0xFF5FE0AC));
          c.restore();
        }
        blade(262, 110, 2.7, 62);
        blade(262, 110, 2.1, 46);
        blade(32, 304, 0.5, 66);
        blade(32, 304, -0.1, 52);
        blade(262, 346, 2.75, 60);
      case NightScene.crystals:
        _stars(c, 16, 119, rgb: 0xEDE5FF, bottom: 260);
        _spark(c, 216, 62, 20);
        _spark(c, 78, 84, 11);
        _glow(c, 150, 350, 150, 0xBBA0FF, 0.7);
        void crystal(double x, double base, double w, double h, double lean, int light, int dark) {
          final top = x + lean, y = base - h;
          c.drawPath(_poly([x - w, base, x - w + lean * 0.7, y + w, top, y, x + lean * 0.7, y + w * 1.3, x, base]), _fill(light));
          c.drawPath(_poly([x, base, x + lean * 0.7, y + w * 1.3, top, y, x + w + lean * 0.7, y + w, x + w, base]), _fill(dark));
        }
        crystal(92, 392, 20, 74, -26, 0xFFC7B1FF, 0xFF8F6BE8);
        crystal(214, 392, 22, 84, 28, 0xFFFFC7E6, 0xFFD98BE8);
        crystal(150, 396, 28, 116, 0, 0xFFE9DFFF, 0xFFAE8CFA);
        c.drawPath(_hill(388, 378, 390), _fill(0xFF2C1772));
      case NightScene.butterflies:
        _stars(c, 18, 120, rgb: 0xEDE5FF);
        void butterfly(double x, double y, double s, double turn, int col, int light) {
          _glow(c, x, y, s * 1.9, light & 0xFFFFFF, 0.45);
          c.save();
          c.translate(x, y);
          c.rotate(turn);
          for (final side in const [-1.0, 1.0]) {
            c.save();
            c.scale(side, 1);
            c.drawPath(
                Path()
                  ..moveTo(0, 0)
                  ..cubicTo(s * 0.2, -s * 0.9, s * 1.2, -s * 1.1, s * 1.1, -s * 0.4)
                  ..cubicTo(s * 1.05, 0, s * 0.5, s * 0.1, 0, 0),
                _fill(col));
            c.drawPath(
                Path()
                  ..moveTo(0, 0)
                  ..cubicTo(s * 0.6, 0, s * 1.0, s * 0.3, s * 0.7, s * 0.7)
                  ..cubicTo(s * 0.4, s * 0.9, s * 0.1, s * 0.5, 0, 0),
                _fill(light));
            _dot(c, s * 0.74, -s * 0.5, s * 0.15, light);
            c.drawPath(
                Path()
                  ..moveTo(0, -s * 0.3)
                  ..quadraticBezierTo(s * 0.08, -s * 0.7, s * 0.28, -s * 0.8),
                _line(0xFFEDE5FF, s * 0.05));
            c.restore();
          }
          c.drawOval(Rect.fromCenter(center: Offset(0, s * 0.05), width: s * 0.16, height: s * 0.85), _fill(0xFF1B1150));
          c.restore();
        }
        butterfly(204, 72, 42, 0.35, 0xFFFF9FD0, 0xFFFFD0E8);
        butterfly(92, 334, 48, -0.35, 0xFF9FC4FF, 0xFFD6E6FF);
        butterfly(238, 328, 18, 0.5, 0xFFC7B1FF, 0xFFEDE5FF);
      case NightScene.autumn:
        _stars(c, 12, 121, rgb: 0xFFE7CF, bottom: 130);
        c.drawPath(
            Path()
              ..moveTo(310, 34)
              ..cubicTo(250, 40, 210, 70, 150, 56)
              ..moveTo(234, 54)
              ..quadraticBezierTo(214, 76, 206, 98),
            _line(0xFF3A1730, 7));
        void leaf(double x, double y, double s, double turn, int col) {
          c.save();
          c.translate(x, y);
          c.rotate(turn);
          c.drawPath(
              Path()
                ..moveTo(0, s)
                ..cubicTo(-s * 0.9, s * 0.4, -s * 0.6, -s * 0.6, 0, -s)
                ..cubicTo(s * 0.6, -s * 0.6, s * 0.9, s * 0.4, 0, s)
                ..close(),
              _fill(col));
          c.drawLine(Offset(0, s * 1.35), Offset(0, -s * 0.6), _line(0x803A1730, s * 0.09));
          c.restore();
        }
        leaf(150, 72, 18, 0.5, 0xFFFFB45A);
        leaf(206, 112, 18, 0.2, 0xFFFF8A4C);
        leaf(262, 62, 20, -0.4, 0xFFFFD27F);
        leaf(56, 96, 15, 1.1, 0xFFFF9D5C);
        leaf(228, 312, 21, -0.9, 0xFFFFC46B);
        leaf(84, 336, 25, 0.8, 0xFFFFE0A0);
        c.drawPath(_hill(384, 372, 380), _fill(0xFF6B2230));
      case NightScene.fox:
        _stars(c, 18, 122, rgb: 0xFFE9D8, bottom: 260);
        _moon(c, 214, 70, 36);
        c.drawPath(_hill(366, 352, 362), _fill(0xFF3A1730));
        c.drawOval(const Rect.fromLTWH(92, 296, 134, 78), _fill(0xFFFF8F4F));
        c.drawPath(_poly([72, 326, 74, 292, 98, 310]), _fill(0xFFE8703A));
        c.drawPath(_poly([106, 310, 130, 292, 132, 328]), _fill(0xFFE8703A));
        c.drawOval(const Rect.fromLTWH(68, 306, 68, 54), _fill(0xFFFFA468));
        c.drawPath(
            Path()
              ..moveTo(72, 340)
              ..quadraticBezierTo(102, 324, 132, 340)
              ..quadraticBezierTo(122, 362, 102, 362)
              ..quadraticBezierTo(82, 362, 72, 340)
              ..close(),
            _fill(0xFFFFF0DC));
        _dot(c, 102, 345, 4, 0xFF3A1730);
        for (final x in const [80.0, 110.0]) {
          c.drawArc(Rect.fromLTWH(x, 326, 14, 9), 0, math.pi, false, _line(0xFF3A1730, 2.6));
        }
        c.drawPath(
            Path()
              ..moveTo(212, 344)
              ..quadraticBezierTo(196, 374, 150, 368),
            _line(0xFFE8703A, 26));
        c.drawLine(const Offset(152, 368), const Offset(142, 366), _line(0xFFFFF0DC, 24));
      case NightScene.kite:
        _stars(c, 14, 123, rgb: 0xFFE1EF, bottom: 300);
        c.drawPath(
            Path()
              ..moveTo(186, 118)
              ..cubicTo(130, 190, 230, 250, 150, 312)
              ..cubicTo(120, 336, 96, 330, 70, 372),
            _line(0xFFFFD6EA, 3));
        c.save();
        c.translate(206, 66);
        c.rotate(0.35);
        c.drawPath(_poly([0, -52, -36, -8, 0, -8]), _fill(0xFFFFE08A));
        c.drawPath(_poly([0, -52, 36, -8, 0, -8]), _fill(0xFFFF9D5C));
        c.drawPath(_poly([-36, -8, 0, 56, 0, -8]), _fill(0xFFFF7FB8));
        c.drawPath(_poly([36, -8, 0, 56, 0, -8]), _fill(0xFFB98CFF));
        c.restore();
        for (final (x, y, turn, col) in const [(152.0, 310.0, -0.6, 0xFFFFE08A), (98.0, 340.0, -0.4, 0xFFFF9DC6)]) {
          c.save();
          c.translate(x, y);
          c.rotate(turn);
          c.drawPath(_poly([0, 0, -15, -9, -15, 9]), _fill(col));
          c.drawPath(_poly([0, 0, 15, -9, 15, 9]), _fill(col));
          c.restore();
        }
        for (final p in const [[214.0, 390.0, 26.0], [246.0, 376.0, 32.0], [284.0, 390.0, 30.0]]) {
          _dot(c, p[0], p[1], p[2], 0xFFFFB9DA);
        }
        c.drawRect(const Rect.fromLTWH(200, 388, 100, 12), _fill(0xFFFFB9DA));
      case NightScene.tulips:
        _stars(c, 16, 124, rgb: 0xFFE1EF, bottom: 250);
        _moon(c, 82, 68, 32, body: 0xFFFFE9EE, crater: 0xFFF6C9D6, glow: 0xFFC6DA);
        void tulip(double x, double y, double s, int col, int light) {
          c.drawLine(Offset(x, y), Offset(x, 410), _line(0xFF3C7A5E, 5));
          c.drawPath(
              Path()
                ..moveTo(x, 402)
                ..quadraticBezierTo(x + s * 0.3, y + s * 2, x + s * 1.1, y + s * 1.5)
                ..quadraticBezierTo(x + s * 1.1, 390, x, 402),
              _fill(0xFF4F9A74));
          c.drawPath(
              Path()
                ..moveTo(x, y + s * 0.8)
                ..cubicTo(x - s, y + s * 0.8, x - s * 0.9, y - s * 0.2, x - s * 0.75, y - s * 0.9)
                ..lineTo(x - s * 0.3, y - s * 0.4)
                ..lineTo(x, y - s)
                ..lineTo(x + s * 0.3, y - s * 0.4)
                ..lineTo(x + s * 0.75, y - s * 0.9)
                ..cubicTo(x + s * 0.9, y - s * 0.2, x + s, y + s * 0.8, x, y + s * 0.8)
                ..close(),
              _fill(col));
          c.drawOval(Rect.fromCenter(center: Offset(x, y + s * 0.1), width: s * 0.66, height: s * 1.3), _fill(light));
        }
        tulip(60, 336, 21, 0xFFFF7FA6, 0xFFFFA9C6);
        tulip(150, 312, 25, 0xFFFFB347, 0xFFFFD27F);
        tulip(238, 332, 22, 0xFFD98BE8, 0xFFEDB8F5);
        c.drawPath(_hill(394, 384, 392), _fill(0xFF5E1F5E));
      case NightScene.umbrella:
        for (final p in const [[186.0, 84.0, 26.0], [220.0, 66.0, 36.0], [256.0, 84.0, 26.0]]) {
          _dot(c, p[0], p[1], p[2], 0xFFD6F1FC);
        }
        c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(162, 82, 120, 28), const Radius.circular(14)), _fill(0xFFD6F1FC));
        for (final p in const [[40.0, 40.0], [96.0, 78.0], [24.0, 120.0], [18.0, 240.0], [50.0, 306.0], [276.0, 150.0], [284.0, 250.0], [252.0, 316.0], [22.0, 366.0], [278.0, 372.0]]) {
          c.drawLine(Offset(p[0], p[1]), Offset(p[0] - 6, p[1] + 20), _line(0x99C9F0FF, 4));
        }
        c.drawPath(
            Path()
              ..moveTo(150, 330)
              ..lineTo(150, 380)
              ..arcToPoint(const Offset(172, 380), radius: const Radius.circular(11), clockwise: false),
            _line(0xFFFFF3D6, 5));
        final canopy = Path()
          ..moveTo(76, 348)
          ..arcToPoint(const Offset(224, 348), radius: const Radius.circular(76))
          ..quadraticBezierTo(206, 332, 187, 348)
          ..quadraticBezierTo(168, 332, 150, 348)
          ..quadraticBezierTo(132, 332, 113, 348)
          ..quadraticBezierTo(94, 332, 76, 348)
          ..close();
        c.drawPath(canopy, _fill(0xFFFF7F6B));
        c.drawPath(
            Path()
              ..moveTo(150, 274)
              ..quadraticBezierTo(112, 300, 113, 348)
              ..quadraticBezierTo(132, 332, 150, 348)
              ..quadraticBezierTo(168, 332, 187, 348)
              ..quadraticBezierTo(188, 300, 150, 274)
              ..close(),
            _fill(0xFFFFB09A));
      case NightScene.penguin:
        _stars(c, 18, 126, rgb: 0xE9F7FF, bottom: 250);
        _moon(c, 220, 66, 30, body: 0xFFF2FAFF, crater: 0xFFCDE6F4, glow: 0xDDF3FF);
        c.drawPath(_poly([168, 372, 196, 304, 222, 326, 244, 290, 290, 372]), _fill(0xFF9FD8F2));
        c.drawPath(_poly([244, 290, 290, 372, 236, 372, 230, 330]), _fill(0xFF6FBDE2));
        c.drawPath(_hill(368, 354, 366), _fill(0xFFE4F6FF));
        for (final x in const [84.0, 108.0]) {
          c.drawOval(Rect.fromCenter(center: Offset(x, 375), width: 24, height: 11), _fill(0xFFFFB347));
        }
        c.drawOval(const Rect.fromLTWH(60, 282, 72, 94), _fill(0xFF12264E));
        c.drawPath(
            Path()
              ..moveTo(64, 322)
              ..quadraticBezierTo(42, 340, 48, 358)
              ..quadraticBezierTo(62, 352, 70, 344)
              ..close(),
            _fill(0xFF12264E));
        c.drawPath(
            Path()
              ..moveTo(128, 322)
              ..quadraticBezierTo(150, 340, 144, 358)
              ..quadraticBezierTo(130, 352, 122, 344)
              ..close(),
            _fill(0xFF12264E));
        c.drawOval(const Rect.fromLTWH(72, 316, 48, 56), _fill(0xFFFFFFFF));
        _dot(c, 85, 312, 12, 0xFFFFFFFF);
        _dot(c, 107, 312, 12, 0xFFFFFFFF);
        _dot(c, 87, 311, 3.4, 0xFF12264E);
        _dot(c, 105, 311, 3.4, 0xFF12264E);
        c.drawPath(_poly([89, 318, 103, 318, 96, 328]), _fill(0xFFFFB347));
        c.drawLine(const Offset(70, 336), const Offset(122, 336), _line(0xFFFF7F6B, 9));
      case NightScene.mushrooms:
        _stars(c, 14, 127, rgb: 0xDFFFF1, bottom: 130);
        _moon(c, 224, 64, 28, body: 0xFFF4FFE0, crater: 0xFFD3E8B4, glow: 0xE2FFC4);
        c.drawPath(_hill(378, 360, 374), _fill(0xFF06302F));
        void mushroom(double x, double base, double s, int cap) {
          _glow(c, x, base - s * 1.1, s * 1.9, cap & 0xFFFFFF, 0.45);
          c.drawPath(
              Path()
                ..moveTo(x - s * 0.24, base - s)
                ..quadraticBezierTo(x - s * 0.18, base - s * 0.4, x - s * 0.34, base)
                ..lineTo(x + s * 0.34, base)
                ..quadraticBezierTo(x + s * 0.18, base - s * 0.4, x + s * 0.24, base - s)
                ..close(),
              _fill(0xFFF6F3DF));
          c.drawPath(
              Path()
                ..moveTo(x - s, base - s * 0.85)
                ..cubicTo(x - s * 0.9, base - s * 2.05, x + s * 0.9, base - s * 2.05, x + s, base - s * 0.85)
                ..quadraticBezierTo(x, base - s * 0.62, x - s, base - s * 0.85)
                ..close(),
              _fill(cap));
          _dot(c, x - s * 0.42, base - s * 1.18, s * 0.15, 0xE6FFFFFF);
          _dot(c, x + s * 0.12, base - s * 1.42, s * 0.18, 0xE6FFFFFF);
          _dot(c, x + s * 0.55, base - s * 1.08, s * 0.12, 0xE6FFFFFF);
        }
        mushroom(108, 378, 50, 0xFFFF7F6B);
        mushroom(208, 382, 32, 0xFFFFC765);
        for (final p in const [[52.0, 70.0], [116.0, 104.0], [262.0, 304.0]]) {
          _glow(c, p[0], p[1], 16, 0xFFF08A, 0.9);
          _dot(c, p[0], p[1], 3, 0xFFFFFBD0);
        }
      case NightScene.cabin:
        _stars(c, 18, 128, rgb: 0xDFFFF1, bottom: 260);
        _moon(c, 78, 66, 30, body: 0xFFF4FFE0, crater: 0xFFD3E8B4, glow: 0xE2FFC4);
        _pine(c, 44, 372, 92, 0xFF0C4C43);
        _pine(c, 266, 372, 104, 0xFF0C4C43);
        c.drawPath(_hill(366, 354, 364), _fill(0xFF06302F));
        for (final p in const [[190.0, 292.0, 7.0], [200.0, 278.0, 10.0]]) {
          _dot(c, p[0], p[1], p[2], 0x66E4FFF3);
        }
        c.drawRect(const Rect.fromLTWH(180, 300, 14, 30), _fill(0xFF5B2E2A));
        c.drawRect(const Rect.fromLTWH(104, 330, 94, 44), _fill(0xFF8A4A35));
        c.drawPath(_poly([92, 334, 151, 290, 210, 334]), _fill(0xFFE4FFF3));
        _glow(c, 130, 350, 34, 0xFFD977, 0.6);
        c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(119, 340, 22, 20), const Radius.circular(3)), _fill(0xFFFFD977));
        c.drawLine(const Offset(130, 340), const Offset(130, 360), _line(0xFF8A4A35, 2.4));
        c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(160, 342, 20, 32), const Radius.circular(3)), _fill(0xFF4A2320));
      case NightScene.owl:
        _stars(c, 18, 129, rgb: 0xE8EBFF, bottom: 300);
        _moon(c, 210, 72, 42);
        c.drawPath(
            Path()
              ..moveTo(-10, 384)
              ..quadraticBezierTo(140, 360, 310, 378),
            _line(0xFF141A55, 12));
        c.drawPath(_poly([116, 310, 112, 276, 140, 296]), _fill(0xFF7C83F5));
        c.drawPath(_poly([184, 310, 188, 276, 160, 296]), _fill(0xFF7C83F5));
        c.drawOval(const Rect.fromLTWH(108, 284, 84, 90), _fill(0xFF7C83F5));
        c.drawOval(const Rect.fromLTWH(126, 328, 48, 44), _fill(0xFFDCE0FF));
        for (final x in const [132.0, 168.0]) {
          _dot(c, x, 314, 18, 0xFFF3F4FF);
          _dot(c, x, 314, 9, 0xFF10164A);
          _dot(c, x + 3, 311, 3, 0xFFFFFFFF);
        }
        c.drawPath(_poly([143, 322, 157, 322, 150, 335]), _fill(0xFFFFC765));
        for (final x in const [136.0, 164.0]) {
          c.drawLine(Offset(x - 5, 371), Offset(x + 5, 371), _line(0xFFFFC765, 6));
        }
      case NightScene.ufo:
        _stars(c, 24, 130, rgb: 0xE8EBFF, bottom: 340);
        c.drawPath(_poly([112, 82, 188, 82, 248, 384, 52, 384]),
            Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xB3FFF0B8), Color(0x40FFF0B8)]).createShader(const Rect.fromLTWH(52, 82, 196, 302)));
        c.drawArc(const Rect.fromLTWH(112, 20, 76, 76), math.pi, math.pi, true, _fill(0xFFBFE9FF));
        c.drawOval(const Rect.fromLTWH(74, 48, 152, 42), _fill(0xFFDCE0FF));
        c.drawOval(const Rect.fromLTWH(96, 66, 108, 22), _fill(0xFF8F98F8));
        for (final p in const [[100.0, 66.0], [133.0, 72.0], [167.0, 72.0], [200.0, 66.0]]) {
          _dot(c, p[0], p[1], 4.5, 0xFFFFC765);
        }
        c.drawPath(_hill(384, 368, 382), _fill(0xFF141A55));
        // An open book, floating up.
        c.save();
        c.translate(150, 322);
        c.rotate(-0.14);
        for (final side in const [-1.0, 1.0]) {
          c.save();
          c.scale(side, 1);
          c.drawPath(_poly([0, 20, 42, 12, 42, -20, 0, -10]), _fill(0xFFFF6B7E));
          c.drawPath(
              Path()
                ..moveTo(0, 14)
                ..quadraticBezierTo(18, 2, 38, 7)
                ..lineTo(38, -25)
                ..quadraticBezierTo(18, -30, 0, -16)
                ..close(),
              _fill(side < 0 ? 0xFFFFFFFF : 0xFFE8EBFF));
          c.restore();
        }
        c.restore();
    }
  }

  static Path _flame(double x, double y, double w, double h) => Path()
    ..moveTo(x - w, y)
    ..quadraticBezierTo(x - w * 0.8, y + h * 0.5, x, y + h)
    ..quadraticBezierTo(x + w * 0.8, y + h * 0.5, x + w, y)
    ..close();
}

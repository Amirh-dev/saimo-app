import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:simo_learn/features/study_hall/hall_aquarium.dart';
import 'package:simo_learn/features/study_hall/study_hall_api.dart';
import 'package:simo_learn/presentation/screens/study_hall/study_hall_screen.dart' show hallClock, hallNight;
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/colors.dart';

const _fishBlue = Color(0xFF2A9CC8);

ColorFilter _saturation(double s) {
  final r = .2126 * (1 - s), g = .7152 * (1 - s), b = .0722 * (1 - s);
  return ColorFilter.matrix([r + s, g, b, 0, 0, r, g + s, b, 0, 0, r, g, b + s, 0, 0, 0, 0, 0, 1, 0]);
}

/// A fish as old as [day] days of its kind's growing: eggs on day 0, then a
/// small, pale fry that grows and gets its colours. [size] is a grown
/// fish's box. Without [day], the grown fish.
class HallFishView extends StatelessWidget {
  const HallFishView({super.key, required this.kind, int? day, this.size = 70, this.facingRight = false}) : _day = day;

  final HallFishKind kind;
  final int? _day;
  final double size;
  final bool facingRight;

  @override
  Widget build(BuildContext context) {
    final stage = HallFishStage.of(_day ?? kind.days, kind.days);
    if (stage == HallFishStage.egg) {
      return SizedBox(width: size * .5, height: size * .5, child: SvgPicture.string(hallFishEggSvg));
    }
    final s = size * stage.scale;
    return SizedBox(
      width: s,
      height: s,
      child: Transform.flip(
        flipX: facingRight,
        child: ColorFiltered(colorFilter: _saturation(stage.saturation), child: SvgPicture.string(kind.svg)),
      ),
    );
  }
}

/// «آکواریوم من»: every fish that finished its 30 days swims here, the tank
/// grows with them, and the one growing in the bowl is below.
class AquariumScreen extends StatefulWidget {
  const AquariumScreen({super.key, required this.repository, this.initial, this.animate = true});

  final StudyHallRepository repository;
  final HallAquarium? initial;

  /// Tests switch the swimming off.
  final bool animate;

  @override
  State<AquariumScreen> createState() => _AquariumScreenState();
}

class _AquariumScreenState extends State<AquariumScreen> {
  late HallAquarium? _aq = widget.initial ?? StudyHallRepository.aquariumCache;
  bool _failed = false;
  bool _night = false;
  final _tank = GlobalKey<_TankState>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final aq = await widget.repository.loadAquarium();
      if (mounted) setState(() => _aq = aq);
    } catch (_) {
      if (mounted && _aq == null) setState(() => _failed = true);
    }
  }

  Future<void> _pick() async {
    final aq = _aq;
    if (aq == null) return;
    final picked = await showFishPickSheet(context, aq);
    if (picked == null) return;
    try {
      final next = await widget.repository.pickFish(picked);
      if (mounted) setState(() => _aq = next);
    } catch (_) {
      if (mounted) showReToast(context, 'انتخاب ناموفق بود. دوباره امتحان کن.', ReToastType.failed);
    }
  }

  Future<void> _openFish(HallFishItem f) async {
    final aq = _aq;
    final kind = aq?.kind(f.kind);
    if (aq == null || kind == null) return;
    final name = await showFishSheet(context, fish: f, kind: kind);
    if (name == null || name == f.name) return;
    try {
      await widget.repository.nameFish(f.id, name);
      if (mounted) setState(() => _aq = _aq!.withFishName(f.id, name));
    } catch (_) {
      if (mounted) showReToast(context, 'اسم ذخیره نشد. دوباره امتحان کن.', ReToastType.failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final aq = _aq;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: hallNight,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  children: [
                    _RoundIcon(key: const ValueKey('aq-back'), icon: Icons.chevron_left_rounded, onTap: () => Navigator.of(context).maybePop()),
                    const Expanded(child: ReText('آکواریوم من', fontSize: 18, fontWeight: 1000, color: Colors.white, textAlign: TextAlign.center)),
                    _RoundIcon(
                      key: const ValueKey('aq-lamp'),
                      icon: _night ? Icons.lightbulb_outline_rounded : Icons.lightbulb_rounded,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _night = !_night);
                      },
                    ),
                  ],
                ),
              ),
              Expanded(
                child: aq == null
                    ? Center(
                        child: _failed
                            ? TextButton(
                                onPressed: () {
                                  setState(() => _failed = false);
                                  _load();
                                },
                                child: const ReText('آکواریوم باز نشد. دوباره', fontSize: 14, fontWeight: 900, color: Colors.white),
                              )
                            : const CircularProgressIndicator(color: Colors.white54, strokeWidth: 2.4),
                      )
                    : ListView(
                        padding: EdgeInsets.zero,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: _Tank(key: _tank, aquarium: aq, night: _night, animate: widget.animate, onFish: _openFish),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _PillButton(
                                    key: const ValueKey('aq-feed'),
                                    icon: Icons.grain_rounded,
                                    label: 'غذا بده',
                                    onTap:
                                        aq.fish.isEmpty ? () => showReToast(context, 'آکواریوم هنوز خالیه؛ ماهیِ تُنگت که بزرگ شد میاد این‌جا.', ReToastType.info) : () => _tank.currentState?.feed(),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(child: _TankLevelChip(count: aq.fish.length)),
                              ],
                            ),
                          ),
                          _Panel(aquarium: aq, onPick: _pick, onFish: _openFish),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({super.key, required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white.withAlpha(20),
        shape: const CircleBorder(),
        child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: SizedBox(width: 40, height: 40, child: Icon(icon, color: Colors.white, size: 22))),
      );
}

class _PillButton extends StatelessWidget {
  const _PillButton({super.key, required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFFF2A33A),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: SizedBox(
            height: 46,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(width: 6),
              Flexible(child: ReText(label, fontSize: 14.5, fontWeight: 1000, color: Colors.white, maxLines: 1, overflow: TextOverflow.ellipsis)),
            ]),
          ),
        ),
      );
}

class _TankLevelChip extends StatelessWidget {
  const _TankLevelChip({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    final l = hallTankLevel(count);
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(color: Colors.white.withAlpha(20), borderRadius: BorderRadius.circular(16)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ReText('آکواریوم سطح ${l.level}', key: const ValueKey('aq-level'), fontSize: 12.5, fontWeight: 1000, color: Colors.white, maxLines: 1, overflow: TextOverflow.ellipsis),
          ReText(l.nextAt == null ? 'بزرگ‌ترین آکواریوم' : '${l.nextAt! - count} ماهی تا بزرگ‌تر شدن',
              fontSize: 10.5, fontWeight: 700, color: const Color(0xFFAEB3D3), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- the tank

class _Swimmer {
  _Swimmer(this.fish, this.kind, this.x, this.y, this.speed, this.phase)
      : tx = x,
        ty = y;
  final HallFishItem fish;
  final HallFishKind kind;
  double x, y, tx, ty;
  final double speed;
  final double phase;
  bool right = false;
  double hearts = 0;
}

class _Flake {
  _Flake(this.x, this.y);
  double x, y;
}

class _Bubble {
  _Bubble(this.x, this.y, this.r);
  double x, y;
  final double r;
}

class _Tank extends StatefulWidget {
  const _Tank({super.key, required this.aquarium, required this.night, required this.animate, required this.onFish});
  final HallAquarium aquarium;
  final bool night;
  final bool animate;
  final ValueChanged<HallFishItem> onFish;

  @override
  State<_Tank> createState() => _TankState();
}

class _TankState extends State<_Tank> with SingleTickerProviderStateMixin {
  static const fishSize = 70.0;
  final _rnd = math.Random(7);
  final _swimmers = <_Swimmer>[];
  final _flakes = <_Flake>[];
  final _bubbles = <_Bubble>[];
  Ticker? _ticker;
  Duration _last = Duration.zero;
  double _t = 0;
  Size _size = Size.zero;
  int _feeds = 0;
  Offset? _ripple;
  double _rippleAge = 0;

  int get _level => hallTankLevel(widget.aquarium.fish.length).level;
  double get _height => 250 + (_level - 1) * 28.0;

  @override
  void initState() {
    super.initState();
    if (widget.animate) _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  void _sync(Size size) {
    _size = size;
    final ids = {for (final f in widget.aquarium.fish) f.id};
    _swimmers.removeWhere((s) => !ids.contains(s.fish.id));
    final have = {for (final s in _swimmers) s.fish.id};
    var i = _swimmers.length;
    for (final f in widget.aquarium.fish) {
      final kind = widget.aquarium.kind(f.kind);
      if (have.contains(f.id) || kind == null) continue;
      // Spread over the water, away from the sand.
      final col = i % 3, row = (i ~/ 3) % 3;
      final x = size.width * (.22 + col * .28) + _rnd.nextDouble() * 10;
      final y = size.height * (.2 + row * .22) + _rnd.nextDouble() * 10;
      _swimmers.add(_Swimmer(f, kind, x, y, 26 + _rnd.nextDouble() * 22, _rnd.nextDouble() * 6)..right = i.isOdd);
      i++;
    }
  }

  Offset _randomSpot() => Offset(30 + _rnd.nextDouble() * (_size.width - 60), 30 + _rnd.nextDouble() * (_size.height * (widget.night ? .3 : .62)) + (widget.night ? _size.height * .45 : 0));

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, .05);
    _last = now;
    _t += dt;
    if (_size == Size.zero) return;
    final night = widget.night;
    for (final f in _flakes) {
      if (f.y < _size.height * .8) f.y += 34 * dt;
    }
    for (final s in _swimmers) {
      _Flake? food;
      var best = double.infinity;
      if (!night) {
        for (final f in _flakes) {
          final d = (Offset(f.x, f.y) - Offset(s.x, s.y)).distance;
          if (d < best) {
            best = d;
            food = f;
          }
        }
      }
      if (food != null) {
        s.tx = food.x;
        s.ty = food.y;
        if (best < 14) {
          _flakes.remove(food);
          s.hearts = 1.2;
        }
      } else if ((Offset(s.tx, s.ty) - Offset(s.x, s.y)).distance < 8) {
        final p = _randomSpot();
        s.tx = p.dx;
        s.ty = p.dy;
      }
      final to = Offset(s.tx - s.x, s.ty - s.y);
      final d = to.distance;
      final speed = s.speed *
          (food != null
              ? 2.4
              : night
                  ? .35
                  : 1);
      if (d > .5) {
        final step = math.min(d, speed * dt);
        s.x += to.dx / d * step;
        s.y += to.dy / d * step;
        if (to.dx.abs() > 2) s.right = to.dx > 0;
      }
      s.y += math.sin(_t * 2 + s.phase) * .15;
      if (s.hearts > 0) s.hearts -= dt;
    }
    if (!night && _rnd.nextDouble() < dt * 1.6) _bubbles.add(_Bubble(20 + _rnd.nextDouble() * (_size.width - 40), _size.height * .82, 2 + _rnd.nextDouble() * 3));
    for (final b in _bubbles) {
      b.y -= 40 * dt;
      b.x += math.sin(_t * 3 + b.r) * .3;
    }
    _bubbles.removeWhere((b) => b.y < 12);
    if (_ripple != null) {
      _rippleAge += dt;
      if (_rippleAge > .7) _ripple = null;
    }
    setState(() {});
  }

  /// Drops a pinch of flakes; after three the fish are full.
  void feed() {
    if (_feeds >= 3) {
      showReToast(context, 'سیرن! این‌جا هیچ‌وقت گرسنه نمی‌مونن؛ غذا دادن فقط برای کیفشه.', ReToastType.info);
      return;
    }
    _feeds++;
    HapticFeedback.lightImpact();
    setState(() {
      for (var i = 0; i < 7; i++) {
        _flakes.add(_Flake(_size.width * (.2 + _rnd.nextDouble() * .6), 14 + _rnd.nextDouble() * 18));
      }
    });
  }

  void _tap(Offset p) {
    for (final s in _swimmers) {
      if ((Offset(s.x, s.y) - p).distance < fishSize * .4) {
        HapticFeedback.selectionClick();
        s.hearts = 1.2;
        widget.onFish(s.fish);
        return;
      }
    }
    // A tap on the glass: the fish nearby dart away.
    setState(() {
      _ripple = p;
      _rippleAge = 0;
      for (final s in _swimmers) {
        final away = Offset(s.x, s.y) - p;
        if (away.distance < 120) {
          final dir = away.distance == 0 ? const Offset(1, 0) : away / away.distance;
          s.tx = (s.x + dir.dx * 110).clamp(30, _size.width - 30);
          s.ty = (s.y + dir.dy * 70).clamp(30, _size.height * .78);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final size = Size(box.maxWidth, _height);
      if (size != _size || _swimmers.length != widget.aquarium.fish.length) _sync(size);
      return GestureDetector(
        key: const ValueKey('aq-tank'),
        onTapUp: (d) => _tap(d.localPosition),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: Stack(
              children: [
                Positioned.fill(child: CustomPaint(painter: _TankPainter(_level, widget.night, _t))),
                for (final b in _bubbles)
                  Positioned(
                    left: b.x - b.r,
                    top: b.y - b.r,
                    child: Container(
                      width: b.r * 2,
                      height: b.r * 2,
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white70, width: 1.2)),
                    ),
                  ),
                for (final f in _flakes)
                  Positioned(left: f.x - 2.5, top: f.y - 2, child: Container(width: 5, height: 4, decoration: BoxDecoration(color: const Color(0xFFD9822B), borderRadius: BorderRadius.circular(1.5)))),
                for (final s in _swimmers) ...[
                  Positioned(
                    key: ValueKey('aq-fish-${s.fish.id}'),
                    left: s.x - fishSize / 2,
                    top: s.y - fishSize / 2,
                    child: IgnorePointer(child: HallFishView(kind: s.kind, size: fishSize, facingRight: s.right)),
                  ),
                  if (s.hearts > 0)
                    Positioned(
                      left: s.x - 7,
                      top: s.y - fishSize * .45 - (1.2 - s.hearts) * 24,
                      child: Opacity(opacity: s.hearts.clamp(0.0, 1.0), child: const Icon(Icons.favorite_rounded, size: 14, color: Color(0xFFFF6F91))),
                    ),
                ],
                if (_ripple != null)
                  Positioned(
                    left: _ripple!.dx - 30 * _rippleAge - 8,
                    top: _ripple!.dy - 30 * _rippleAge - 8,
                    child: IgnorePointer(
                      child: Container(
                        width: 60 * _rippleAge + 16,
                        height: 60 * _rippleAge + 16,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white.withValues(alpha: (1 - _rippleAge / .7).clamp(0.0, 1.0) * .7), width: 2),
                        ),
                      ),
                    ),
                  ),
                if (widget.aquarium.fish.isEmpty)
                  const Positioned(
                    left: 20,
                    right: 20,
                    top: 70,
                    child: ReText('هنوز ماهی‌ای این‌جا نیست. ماهیِ توی تُنگت که بزرگ شد، میاد این‌جا زندگی کنه.',
                        fontSize: 13, fontWeight: 800, color: Colors.white, textAlign: TextAlign.center, maxLines: 3, lineHeight: 1.8),
                  ),
              ],
            ),
          ),
        ),
      );
    });
  }
}

/// Water, light, sand and the decor of each tank level.
class _TankPainter extends CustomPainter {
  _TankPainter(this.level, this.night, this.t);
  final int level;
  final bool night;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final water = night ? const [Color(0xFF1D4E78), Color(0xFF0E2A48)] : const [Color(0xFF5FD3E8), Color(0xFF1B6FA3)];
    canvas.drawRect(Offset.zero & size, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: water).createShader(Offset.zero & size));
    if (!night) {
      final ray = Paint()..color = Colors.white.withValues(alpha: .1);
      for (final x in [.1, .36, .62]) {
        final sway = math.sin(t * .6 + x * 9) * 10;
        canvas.drawPath(
            Path()
              ..moveTo(w * x + sway, 0)
              ..lineTo(w * (x + .1) + sway, 0)
              ..lineTo(w * (x + .24), h)
              ..lineTo(w * (x + .06), h)
              ..close(),
            ray);
      }
    }
    final sandTop = h * .84;
    final sand = Path()
      ..moveTo(0, sandTop)
      ..cubicTo(w * .3, sandTop - 10, w * .6, sandTop + 8, w, sandTop - 6)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(sand, Paint()..color = night ? const Color(0xFF8A7A58) : const Color(0xFFE9CF9B));
    final rock = Paint()..color = night ? const Color(0xFF4A5268) : const Color(0xFF8E9AAF);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * .1, sandTop + 6), width: 46, height: 26), rock);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * .9, sandTop + 4), width: 54, height: 30), rock);
    // Plants: more of them as the tank grows.
    final plants = const [.06, .16, .86, .94, .3, .7, .45, .58].take(math.min(8, 2 + level)).toList();
    for (var i = 0; i < plants.length; i++) {
      final x = w * plants[i], hh = 50.0 + (i * 37 % 60) + level * 6;
      final sway = math.sin(t * 1.2 + i) * 4;
      canvas.drawPath(
        Path()
          ..moveTo(x, sandTop + 4)
          ..cubicTo(x - 10, sandTop - hh * .35, x + 10 + sway, sandTop - hh * .7, x + sway, sandTop - hh),
        Paint()
          ..color = [const Color(0xFF3FA66B), const Color(0xFF2F8A57), const Color(0xFF56B97B)][i % 3].withValues(alpha: night ? .6 : 1)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round,
      );
    }
    if (level >= 2) {
      // A little castle.
      final c = Offset(w * .62, sandTop + 4);
      final castle = Paint()..color = night ? const Color(0xFFA89A88) : const Color(0xFFE7D2B8);
      canvas.drawRect(Rect.fromLTWH(c.dx - 30, c.dy - 34, 60, 34), castle);
      for (var i = 0; i < 4; i++) {
        canvas.drawRect(Rect.fromLTWH(c.dx - 30 + i * 17, c.dy - 42, 9, 9), castle);
      }
      canvas.drawRRect(
          RRect.fromRectAndCorners(Rect.fromLTWH(c.dx - 7, c.dy - 18, 14, 18), topLeft: const Radius.circular(7), topRight: const Radius.circular(7)), Paint()..color = const Color(0xFF3A2E4A));
      canvas.drawPath(
          Path()
            ..moveTo(c.dx - 26, c.dy - 42)
            ..lineTo(c.dx - 26, c.dy - 58)
            ..lineTo(c.dx - 14, c.dy - 52)
            ..lineTo(c.dx - 26, c.dy - 46),
          Paint()..color = AppColors.primary);
    }
    if (level >= 3) {
      // Coral.
      final p = Paint()
        ..color = const Color(0xFFFF8A8A).withValues(alpha: night ? .6 : 1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round;
      final o = Offset(w * .25, sandTop + 4);
      canvas.drawLine(o, o + const Offset(0, -40), p);
      canvas.drawLine(o + const Offset(0, -20), o + const Offset(-14, -34), p);
      canvas.drawLine(o + const Offset(0, -28), o + const Offset(12, -44), p);
    }
    if (level >= 4) {
      // A treasure chest.
      final o = Offset(w * .8, sandTop + 6);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(o.dx - 20, o.dy - 20, 40, 20), const Radius.circular(3)), Paint()..color = const Color(0xFF8A5A33));
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(o.dx - 20, o.dy - 30, 40, 12), const Radius.circular(6)), Paint()..color = const Color(0xFF6B4426));
      canvas.drawCircle(o + const Offset(0, -14), 3.4, Paint()..color = const Color(0xFFF2C94C));
    }
    if (level >= 5) {
      // A big shell.
      final o = Offset(w * .42, sandTop + 8);
      canvas.drawPath(
          Path()
            ..moveTo(o.dx - 18, o.dy)
            ..quadraticBezierTo(o.dx, o.dy - 34, o.dx + 18, o.dy)
            ..close(),
          Paint()..color = const Color(0xFFF7C6D9));
    }
    if (night) {
      canvas.drawCircle(Offset(w * .85, h * .12), 10, Paint()..color = Colors.white.withValues(alpha: .25));
    }
    // Glass shine.
    canvas.drawLine(
        Offset(12, h * .1),
        Offset(12, h * .4),
        Paint()
          ..color = Colors.white.withValues(alpha: .35)
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(_TankPainter old) => old.t != t || old.night != night || old.level != level;
}

// ---------------------------------------------------------------- panel

class _Panel extends StatelessWidget {
  const _Panel({required this.aquarium, required this.onPick, required this.onFish});
  final HallAquarium aquarium;
  final VoidCallback onPick;
  final ValueChanged<HallFishItem> onFish;

  @override
  Widget build(BuildContext context) {
    final aq = aquarium;
    final kind = aq.currentKind;
    final finished = aq.justFinished;
    return Container(
      padding: EdgeInsets.fromLTRB(18, 18, 18, 24 + MediaQuery.paddingOf(context).bottom),
      decoration: const BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (kind == null) ...[
            if (finished != null && aq.kind(finished.kind) != null) Center(child: HallFishView(kind: aq.kind(finished.kind)!, size: 110)),
            ReText(finished == null ? 'یه تخم انتخاب کن' : '${aq.kind(finished.kind)?.name ?? 'ماهیت'} کامل شد!',
                key: const ValueKey('aq-finished'), fontSize: 20, fontWeight: 1000, color: AppColors.black1, textAlign: TextAlign.center),
            const SizedBox(height: 4),
            const ReText('حالا توی آکواریوم زندگی می‌کنه. یه ماهی برای تُنگت انتخاب کن تا روی میزت بزرگ بشه.',
                fontSize: 12.5, fontWeight: 700, color: AppColors.gray, textAlign: TextAlign.center, maxLines: 3, lineHeight: 1.8),
            const SizedBox(height: 12),
            FilledButton(
              key: const ValueKey('aq-pick'),
              onPressed: onPick,
              style: FilledButton.styleFrom(backgroundColor: _fishBlue, minimumSize: const Size.fromHeight(50), shape: const StadiumBorder()),
              child: const ReText('انتخاب تخم بعدی', fontSize: 15, fontWeight: 1000, color: Colors.white),
            ),
          ] else
            _CurrentFish(aquarium: aq, kind: kind),
          const SizedBox(height: 18),
          Row(children: [
            const ReText('ماهی‌های من', fontSize: 15, fontWeight: 1000, color: AppColors.black1),
            const Spacer(),
            ReText('${aq.fish.length} ماهی', fontSize: 12, fontWeight: 800, color: AppColors.gray),
          ]),
          const SizedBox(height: 8),
          _Collection(aquarium: aq, onFish: onFish),
        ],
      ),
    );
  }
}

/// The fish in the desk bowl: its five stages drawn as this very fish, where
/// it is now, and how studying grows it.
class _CurrentFish extends StatelessWidget {
  const _CurrentFish({required this.aquarium, required this.kind});
  final HallAquarium aquarium;
  final HallFishKind kind;

  @override
  Widget build(BuildContext context) {
    final aq = aquarium, day = aq.shownDay, stage = aq.stage;
    final left = math.max(0, aq.goalSeconds - aq.todaySeconds);
    final goal = hallClock(aq.goalSeconds);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FishHeader(kind: kind, day: day, stage: stage),
        const SizedBox(height: 12),
        _Journey(kind: kind, day: day),
        const SizedBox(height: 14),
        // Today's growth.
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(color: aq.fedToday ? const ThemeColor(0xFFE9F8EE, 0xFF214042) : AppColors.gray1, borderRadius: BorderRadius.circular(18)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                const ReText('رشد امروز', fontSize: 14, fontWeight: 1000, color: AppColors.black1),
                const Spacer(),
                ReText('${hallClock(aq.todaySeconds)} از $goal', fontSize: 12, fontWeight: 800, color: AppColors.gray),
              ]),
              const SizedBox(height: 7),
              ClipRRect(
                borderRadius: BorderRadius.circular(100),
                child: LinearProgressIndicator(value: (aq.todaySeconds / aq.goalSeconds).clamp(0.0, 1.0), minHeight: 8, backgroundColor: AppColors.whiteSec, color: const Color(0xFF3FA66B)),
              ),
              const SizedBox(height: 6),
              ReText(
                aq.fedToday ? 'امروز به هدف رسیدی و ماهیت یه روز بزرگ‌تر شد.' : '${(left / 60).ceil()} دقیقه‌ی دیگه بخونی، امروز یه روز بزرگ‌تر می‌شه.',
                key: const ValueKey('aq-food'),
                fontSize: 12,
                fontWeight: 700,
                color: aq.fedToday ? const ThemeColor(0xFF087A45, 0xFF7EF1B3) : AppColors.gray,
                textAlign: TextAlign.right,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const ReText('چطور بزرگ می‌شه؟', fontSize: 14, fontWeight: 1000, color: AppColors.black1, textAlign: TextAlign.right),
        const SizedBox(height: 6),
        _Rule(
          icon: Icons.trending_up_rounded,
          color: const Color(0xFF3FA66B),
          text: 'هر روز که ${aq.goalSeconds % 3600 == 0 ? '${aq.goalSeconds ~/ 3600} ساعت' : '$goal ساعت'} بخونی، یه روز بزرگ‌تر می‌شه.',
        ),
        const _Rule(icon: Icons.trending_down_rounded, color: Color(0xFFE0505F), text: 'روزی که به هدف نرسی، یه روز کوچیک‌تر می‌شه؛ تا جایی که برگرده تخم.'),
        _Rule(
          key: const ValueKey('aq-reserve'),
          icon: Icons.shield_rounded,
          color: const Color(0xFF2B7BC0),
          text: 'هر ۷ روز رشد، یه «روز ذخیره» می‌گیری که یه روز نخوندن رو جبران می‌کنه. الان: ${aq.reserve} از ۲',
        ),
        _Rule(icon: Icons.water_rounded, color: _fishBlue, text: 'روز ${kind.days} میاد توی آکواریوم و دیگه همیشه اون‌جا می‌مونه. ماهی‌های خوشگل‌تر روزای بیشتری می‌خوان.'),
      ],
    );
  }
}

/// The bowl's fish at a glance: how it looks today, its name, its stage and
/// what comes next, and the day it is on.
class _FishHeader extends StatelessWidget {
  const _FishHeader({required this.kind, required this.day, required this.stage});
  final HallFishKind kind;
  final int day;
  final HallFishStage stage;

  @override
  Widget build(BuildContext context) {
    final next = stage.next;
    final toNext = next == null ? kind.days - day : next.from(kind.days) - day;
    final nextText = next == null ? (toNext <= 0 ? 'فردا میاد توی آکواریوم' : '$toNext روز تا آکواریوم') : '$toNext روز تا ${next.label}';
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.whiteSec,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const ThemeColor(0xFFDDEFF6, 0xFF275473), width: 1.5),
      ),
      child: Row(
        children: [
          // How it looks today, in a little bowl.
          Container(
            width: 74,
            height: 74,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [ThemeColor(0xFFE6F6FB, 0xFF213A53), ThemeColor(0xFFBFE6F3, 0xFF275673)]),
            ),
            alignment: Alignment.center,
            // Small stages get a bigger box so a fry still shows; the growth stays visible.
            child: HallFishView(kind: kind, day: day, size: stage == HallFishStage.egg ? 96 : 66 / math.sqrt(stage.scale)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ReText('ماهیِ توی تُنگت', fontSize: 11.5, fontWeight: 800, color: AppColors.gray),
                Row(children: [
                  Flexible(child: ReText(kind.name, key: const ValueKey('aq-current'), fontSize: 20, fontWeight: 1000, color: AppColors.black1, maxLines: 1)),
                  const SizedBox(width: 6),
                  _RarityChip(kind: kind),
                ]),
                const SizedBox(height: 5),
                Row(children: [
                  Container(
                    key: const ValueKey('aq-stage'),
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                    decoration: BoxDecoration(color: _fishBlue, borderRadius: BorderRadius.circular(100)),
                    child: ReText(stage.label, fontSize: 11, fontWeight: 1000, color: Colors.white),
                  ),
                  const SizedBox(width: 6),
                  Flexible(child: ReText(nextText, key: const ValueKey('aq-day'), fontSize: 11.5, fontWeight: 800, color: AppColors.gray, maxLines: 1)),
                ]),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // The day it is on.
          Container(
            width: 58,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(color: const ThemeColor(0xFFE6F6FB, 0xFF213A53), borderRadius: BorderRadius.circular(16)),
            child: Column(children: [
              const ReText('روز', fontSize: 10.5, fontWeight: 800, color: AppColors.gray),
              ReText('$day', key: const ValueKey('aq-day-count'), fontSize: 24, fontWeight: 1000, color: _fishBlue, lineHeight: 1.2),
              ReText('از ${kind.days}', fontSize: 10.5, fontWeight: 800, color: AppColors.gray),
            ]),
          ),
        ],
      ),
    );
  }
}

/// The five stages of [kind], each drawn as it will look, with the way
/// between them filled up to [day].
class _Journey extends StatelessWidget {
  const _Journey({required this.kind, required this.day});
  final HallFishKind kind;
  final int day;

  @override
  Widget build(BuildContext context) {
    final total = kind.days, now = HallFishStage.of(day, total);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
      decoration: BoxDecoration(color: const ThemeColor(0xFFE6F6FB, 0xFF213A53), borderRadius: BorderRadius.circular(20)),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final s in HallFishStage.values)
                Expanded(
                  child: Opacity(
                    opacity: s.index <= now.index ? 1 : .35,
                    child: Column(
                      children: [
                        SizedBox(
                          height: 56,
                          child: Center(child: HallFishView(kind: kind, day: s == HallFishStage.grown ? total : s.from(total), size: 58)),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          key: s == now ? const ValueKey('aq-stage-now') : null,
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: s == now ? _fishBlue : Colors.transparent, borderRadius: BorderRadius.circular(100)),
                          child: ReText(s.label, fontSize: 11, fontWeight: 1000, color: s == now ? Colors.white : AppColors.black1, maxLines: 1),
                        ),
                        ReText('روز ${s.from(total)}', fontSize: 10, fontWeight: 800, color: AppColors.gray),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          LayoutBuilder(builder: (context, box) {
            final w = box.maxWidth, at = day / total;
            return SizedBox(
              height: 14,
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned(left: 0, right: 0, top: 4, child: Container(height: 6, decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(3)))),
                // RTL: the way runs from the right.
                Positioned(right: 0, width: w * at, top: 4, child: Container(height: 6, decoration: BoxDecoration(color: _fishBlue, borderRadius: BorderRadius.circular(3)))),
                Positioned(
                  right: (w * at - 7).clamp(0.0, w - 14),
                  top: 0,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(color: AppColors.whiteSec, shape: BoxShape.circle, border: Border.all(color: _fishBlue, width: 3)),
                  ),
                ),
              ]),
            );
          }),
          const SizedBox(height: 4),
          Row(children: [
            const ReText('تخم', fontSize: 10, fontWeight: 800, color: AppColors.gray),
            const Spacer(),
            ReText('روز $total: آکواریوم', fontSize: 10, fontWeight: 800, color: AppColors.gray),
          ]),
        ],
      ),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule({super.key, required this.icon, required this.color, required this.text});
  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(color: color.withAlpha(30), borderRadius: BorderRadius.circular(8)),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(width: 8),
            Expanded(child: ReText(text, fontSize: 12, fontWeight: 700, color: AppColors.black1, maxLines: 3, lineHeight: 1.7, textAlign: TextAlign.right)),
          ],
        ),
      );
}

class _RarityChip extends StatelessWidget {
  const _RarityChip({required this.kind});
  final HallFishKind kind;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (kind.rarity) {
      'legendary' => (const ThemeColor(0xFFFFF0D6, 0xFF493C36), const ThemeColor(0xFFB7791F, 0xFFF4C46A)),
      'rare' => (const ThemeColor(0xFFEDE7FF, 0xFF272652), const ThemeColor(0xFF6A3FD0, 0xFFB9A2F2)),
      _ => (AppColors.gray1, AppColors.gray),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(100)),
      child: ReText(kind.rarityLabel, fontSize: 10.5, fontWeight: 900, color: fg),
    );
  }
}

class _Collection extends StatelessWidget {
  const _Collection({required this.aquarium, required this.onFish});
  final HallAquarium aquarium;
  final ValueChanged<HallFishItem> onFish;

  @override
  Widget build(BuildContext context) {
    final aq = aquarium, owned = aq.ownedKinds;
    final tiles = <Widget>[
      for (final f in aq.fish.reversed)
        if (aq.kind(f.kind) case final k?)
          _Tile(
            key: ValueKey('aq-mine-${f.id}'),
            onTap: () => onFish(f),
            color: const ThemeColor(0xFFE6F6FB, 0xFF213A53),
            label: f.name.isEmpty ? k.name : f.name,
            child: HallFishView(kind: k, size: 54),
          ),
      for (final k in aq.kinds)
        if (!owned.contains(k.id))
          _Tile(
            key: ValueKey('aq-missing-${k.id}'),
            color: AppColors.gray1,
            label: '؟',
            child: Opacity(opacity: .18, child: ColorFiltered(colorFilter: _saturation(0), child: HallFishView(kind: k, size: 54))),
          ),
    ];
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: .86,
      children: tiles,
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({super.key, required this.color, required this.child, required this.label, this.onTap});
  final Color color;
  final Widget child;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: color,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(height: 50, child: Center(child: child)),
              ReText(label, fontSize: 11, fontWeight: 900, color: AppColors.black1, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      );
}

// ---------------------------------------------------------------- sheets

Future<T?> _sheet<T>(BuildContext context, WidgetBuilder body) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
          child: Container(
            padding: EdgeInsets.fromLTRB(18, 12, 18, 20 + MediaQuery.paddingOf(context).bottom),
            decoration: const BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(3)))),
              const SizedBox(height: 12),
              body(context),
            ]),
          ),
        ),
      ),
    );

/// Picks the next egg; returns its kind.
Future<String?> showFishPickSheet(BuildContext context, HallAquarium aq) {
  String? selected;
  final count = <String, int>{};
  for (final f in aq.fish) {
    count[f.kind] = (count[f.kind] ?? 0) + 1;
  }
  return _sheet<String>(
    context,
    (context) => StatefulBuilder(
      builder: (context, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ReText('یه ماهی برای تُنگت', fontSize: 19, fontWeight: 1000, color: AppColors.black1, textAlign: TextAlign.right),
          const ReText('توی تُنگ میزت بزرگ می‌شه و بعد میاد توی آکواریوم. هر ماهی رو که بزرگ کنی، ماهی بعدی باز می‌شه.',
              fontSize: 12.5, fontWeight: 700, color: AppColors.gray, textAlign: TextAlign.right, maxLines: 3, lineHeight: 1.8),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .5),
            child: GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: .82,
              children: [
                for (final (i, k) in aq.kinds.indexed)
                  Material(
                    color: selected == k.id ? const ThemeColor(0xFFE6F6FB, 0xFF213A53) : AppColors.gray1,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(color: selected == k.id ? _fishBlue : Colors.transparent, width: 2),
                    ),
                    child: InkWell(
                      key: ValueKey('aq-kind-${k.id}'),
                      borderRadius: BorderRadius.circular(18),
                      onTap: k.unlocked ? () => setState(() => selected = k.id) : null,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            height: 58,
                            child: Center(
                              child: k.unlocked
                                  ? HallFishView(kind: k, size: 62)
                                  : Stack(alignment: Alignment.center, children: [
                                      Opacity(opacity: .25, child: ColorFiltered(colorFilter: _saturation(0), child: HallFishView(kind: k, size: 62))),
                                      const Icon(Icons.lock_rounded, size: 20, color: AppColors.gray),
                                    ]),
                            ),
                          ),
                          ReText(k.name, fontSize: 13, fontWeight: 1000, color: k.unlocked ? AppColors.black1 : AppColors.gray),
                          const SizedBox(height: 2),
                          if (k.unlocked) ...[
                            ReText('${k.days} روز', fontSize: 11, fontWeight: 800, color: AppColors.gray),
                            if ((count[k.id] ?? 0) > 0) ReText('داری: ${count[k.id]}', fontSize: 10.5, fontWeight: 800, color: _fishBlue),
                          ] else
                            ReText('بعد از ${i > 0 ? aq.kinds[i - 1].name : ''}', fontSize: 10.5, fontWeight: 800, color: AppColors.gray, maxLines: 1),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            key: const ValueKey('aq-pick-go'),
            onPressed: selected == null ? null : () => Navigator.of(context).pop(selected),
            style: FilledButton.styleFrom(backgroundColor: _fishBlue, minimumSize: const Size.fromHeight(50), shape: const StadiumBorder()),
            child: const ReText('بذارش توی تُنگ', fontSize: 15, fontWeight: 1000, color: Colors.white),
          ),
        ],
      ),
    ),
  );
}

/// One fish's card, where it can be named. Returns the new name, or null.
Future<String?> showFishSheet(BuildContext context, {required HallFishItem fish, required HallFishKind kind}) {
  final ctrl = TextEditingController(text: fish.name);
  final j = Jalali.fromDateTime(fish.completedAt);
  return _sheet<String>(
    context,
    (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 140,
            height: 110,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: const ThemeColor(0xFFE6F6FB, 0xFF213A53), borderRadius: BorderRadius.circular(24)),
            child: HallFishView(kind: kind, size: 110),
          ),
        ),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          ReText(fish.name.isEmpty ? kind.name : fish.name, fontSize: 19, fontWeight: 1000, color: AppColors.black1),
          const SizedBox(width: 6),
          _RarityChip(kind: kind),
        ]),
        ReText('${kind.name}، ${j.day} ${j.formatter.mN} ${j.year} اومد توی آکواریوم', fontSize: 12, fontWeight: 700, color: AppColors.gray, textAlign: TextAlign.center),
        const SizedBox(height: 14),
        TextField(
          key: const ValueKey('aq-name'),
          controller: ctrl,
          maxLength: 20,
          textAlign: TextAlign.right,
          decoration: InputDecoration(
            hintText: 'یه اسم براش بذار',
            filled: true,
            fillColor: AppColors.gray1,
            counterText: '',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 10),
        FilledButton(
          key: const ValueKey('aq-name-save'),
          onPressed: () => Navigator.of(context).pop(ctrl.text.trim()),
          style: FilledButton.styleFrom(backgroundColor: _fishBlue, minimumSize: const Size.fromHeight(48), shape: const StadiumBorder()),
          child: const ReText('ذخیره', fontSize: 15, fontWeight: 1000, color: Colors.white),
        ),
      ],
    ),
  );
}

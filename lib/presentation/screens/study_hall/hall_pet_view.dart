import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:simo_learn/features/study_hall/hall_mochi.dart';
import 'package:simo_learn/features/study_hall/hall_pet_moves.dart';

/// A living companion: it breathes, blinks and has a habit of its own, and
/// jumps with little hearts when tapped. Fills a square of [size]; its feet
/// are at (50%, [feet]) of it.
class HallPetView extends StatefulWidget {
  const HallPetView({super.key, required this.pet, required this.size, this.alive = true, this.calm = false, this.greets = false});

  final HallItem pet;
  final double size;

  /// Moves all the time. Off for the battery saver, reduced motion and
  /// places that should come to rest.
  final bool alive;

  /// The timer runs: only the breath and the blinks.
  final bool calm;

  /// Jumps once when it appears or changes, and does not take taps.
  final bool greets;

  static const feet = 116 / 120;

  @override
  State<HallPetView> createState() => _HallPetViewState();
}

class _HallPetViewState extends State<HallPetView> with TickerProviderStateMixin {
  late final AnimationController _life =
      AnimationController(vsync: this, duration: Duration(milliseconds: (hallPetLoop * 1000).round()));
  late final AnimationController _joy =
      AnimationController(vsync: this, duration: Duration(milliseconds: (hallPetJoy * 1000).round()));
  late String _open, _shut;
  bool _blinks = false;

  bool get _still => MediaQuery.disableAnimationsOf(context);

  void _draw() {
    _open = hallItemSvg(HallSlot.pet, widget.pet, viewBox: '40 84 120 120');
    final shut = hallPetBlink(_open);
    _blinks = shut != null;
    _shut = shut ?? '';
  }

  void _run() {
    if (widget.alive && !_still) {
      if (!_life.isAnimating) _life.repeat();
    } else {
      _life
        ..stop()
        ..value = 0;
    }
  }

  @override
  void initState() {
    super.initState();
    _draw();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run();
    if (widget.greets && !_still && _joy.isDismissed) _joy.forward(from: 0);
  }

  @override
  void didUpdateWidget(HallPetView old) {
    super.didUpdateWidget(old);
    if (!identical(old.pet, widget.pet)) {
      _draw();
      if (widget.greets && !_still) _joy.forward(from: 0);
    }
    if (old.alive != widget.alive) _run();
  }

  @override
  void dispose() {
    _life.dispose();
    _joy.dispose();
    super.dispose();
  }

  void _tapped() {
    HapticFeedback.lightImpact();
    if (!_still && !_joy.isAnimating) _joy.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final unit = widget.size / 120;
    // Both drawings stay mounted, so a blink never waits for one to load.
    final open = SvgPicture.string(_open, width: widget.size, height: widget.size);
    final shut = _blinks ? SvgPicture.string(_shut, width: widget.size, height: widget.size) : null;
    final picture = RepaintBoundary(
      child: AnimatedBuilder(
        animation: Listenable.merge([_life, _joy]),
        builder: (_, __) {
          final t = _life.value * hallPetLoop;
          final joy = _joy.isAnimating;
          final pose = joy ? hallPetJoyPose(_joy.value) : hallPetPose(widget.pet.id, t, calm: widget.calm);
          final blink = shut != null && (joy ? _joy.value > .12 && _joy.value < .6 : _life.isAnimating && hallPetBlinks(t));
          return Stack(clipBehavior: Clip.none, children: [
            Transform(
              alignment: const Alignment(0, HallPetView.feet * 2 - 1),
              transform: Matrix4.identity()
                ..translateByDouble(pose.dx * unit, pose.dy * unit, 0, 1)
                ..rotateZ(pose.angle)
                ..scaleByDouble(pose.sx, pose.sy, 1, 1),
              child: Stack(children: [
                Opacity(opacity: blink ? 0 : 1, child: open),
                if (shut != null) Opacity(opacity: blink ? 1 : 0, child: shut),
              ]),
            ),
            if (joy) Positioned.fill(child: CustomPaint(painter: _HeartsPainter(_joy.value))),
          ]);
        },
      ),
    );
    return SizedBox.square(
      dimension: widget.size,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: IgnorePointer(child: picture)),
        if (!widget.greets)
          // Only around its body, not the whole square.
          Positioned(
            left: widget.size * .18,
            right: widget.size * .18,
            top: widget.size * .34,
            bottom: widget.size * (1 - HallPetView.feet),
            child: GestureDetector(key: const ValueKey('pet-tap'), behavior: HitTestBehavior.opaque, onTap: _tapped),
          ),
      ]),
    );
  }
}

/// Three hearts rising from its head and fading.
class _HeartsPainter extends CustomPainter {
  const _HeartsPainter(this.p);
  final double p;

  static const _hearts = [(-20.0, .08, 7.0, Color(0xFFFF7FA0)), (4.0, .0, 9.0, Color(0xFFF14F6E)), (24.0, .16, 6.0, Color(0xFFFFA6BC))];

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 120;
    for (final (x, late, r, color) in _hearts) {
      final q = ((p - late) / .8).clamp(0.0, 1.0);
      if (q == 0 || q == 1) continue;
      final grow = math.min(1.0, q * 5), fade = q < .6 ? 1.0 : (1 - q) / .4;
      canvas
        ..save()
        ..translate((60 + x + math.sin(q * 7 + x) * 3) * u, (44 - 34 * Curves.easeOut.transform(q)) * u)
        ..scale(r * grow * u);
      canvas.drawPath(
          Path()
            ..moveTo(0, .9)
            ..cubicTo(-1.5, -.1, -.9, -1.1, 0, -.4)
            ..cubicTo(.9, -1.1, 1.5, -.1, 0, .9),
          Paint()..color = color.withValues(alpha: fade));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_HeartsPainter old) => old.p != p;
}

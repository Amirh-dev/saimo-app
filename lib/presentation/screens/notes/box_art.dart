import 'package:flutter/material.dart';
import 'package:simo_learn/utils/colors.dart';
import 'package:simo_learn/utils/fonts.dart';

/// What the Leitner box card shows.
enum BoxArtState { due, mid, many, done, rest, empty }

/// The 3D cardboard box on the Leitner card.
///
/// Pre-rendered image layers (three.js scene in design-previews/leitner-card):
/// the box, the cards and the extras (check and stars, moon). The cards rise out
/// of the box when the card first shows; that rise is rendered in 3D as frames,
/// so the box hides the cards correctly the whole way up.
class BoxArt extends StatefulWidget {
  const BoxArt({super.key, required this.state});

  final BoxArtState state;

  /// The art area on the card; the image hangs a little past it.
  static const double width = 150;

  /// Frames in each rise.
  static const int frames = 16;

  /// Shows the finished picture straight away (screenshot tests).
  static bool skipRise = false;

  @override
  State<BoxArt> createState() => _BoxArtState();
}

// The layers are cropped out of a 600×600 render that's shown at 182 px.
const double _k = 182 / 600;
const double _left = -16 + 51 * _k;
const double _bottom = -14 + 55 * _k;
const double _w = 549 * _k;
const double _h = 474 * _k;

const _dir = 'assets/images/leitner';

class _BoxArtState extends State<BoxArt> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  bool _started = false;

  bool get _rises => switch (widget.state) { BoxArtState.due || BoxArtState.mid || BoxArtState.many || BoxArtState.done => true, _ => false };

  String _frame(int i) => '$_dir/${widget.state.name}_cards_${i.toString().padLeft(2, '0')}.webp';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (BoxArt.skipRise || (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      _c.value = 1;
      return;
    }
    if (!_rises) {
      _c.forward();
      return;
    }
    // Decode every frame first, so the rise doesn't stutter or blink.
    Future.wait([for (var i = 0; i < BoxArt.frames; i++) precacheImage(AssetImage(_frame(i)), context)]).timeout(const Duration(seconds: 3)).then((_) {
      if (mounted) _c.forward();
    }, onError: (_) {
      if (mounted) _c.value = 1;
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _layer(String path) => Image.asset(path, width: _w, height: _h, fit: BoxFit.fill, gaplessPlayback: true);

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final extra = switch (s) { BoxArtState.done || BoxArtState.rest => '$_dir/${s.name}_extra.webp', _ => null };

    // The rise is the first 70%; the check and stars, or the moon, come after.
    final rise = CurvedAnimation(parent: _c, curve: const Interval(0, 0.7));
    final float = CurvedAnimation(parent: _c, curve: const Interval(0.1, 0.75, curve: Curves.easeOutCubic));
    final pop = CurvedAnimation(parent: _c, curve: Interval(_rises ? 0.55 : 0.1, 1, curve: Curves.easeOutBack));
    final popShow = CurvedAnimation(parent: _c, curve: Interval(_rises ? 0.55 : 0.1, _rises ? 0.8 : 0.5, curve: Curves.easeOut));

    return ExcludeSemantics(
      child: SizedBox(
        width: BoxArt.width,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned(
            left: _left,
            bottom: _bottom,
            width: _w,
            height: _h,
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) {
                return Stack(children: [
                  _layer('$_dir/${s == BoxArtState.rest ? 'box_lid' : 'box'}.webp'),
                  if (_rises)
                    _layer(_frame((rise.value * (BoxArt.frames - 1)).round()))
                  else if (s == BoxArtState.empty)
                    // the empty box's card floats down into place
                    Opacity(
                      opacity: float.value.clamp(0.0, 1.0),
                      child: Transform.translate(offset: Offset(0, -12 * (1 - float.value)), child: _layer('$_dir/empty_cards.webp')),
                    ),
                  if (extra != null)
                    Opacity(
                      opacity: popShow.value.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(0, -8 * (1 - pop.value)),
                        child: Transform.scale(scale: 0.9 + 0.1 * pop.value, child: _layer(extra)),
                      ),
                    ),
                ]);
              },
            ),
          ),
        ]),
      ),
    );
  }
}

/// Faint squared paper, like a notebook page (behind the 3D box art).
class NotebookPaper extends CustomPainter {
  const NotebookPaper();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const ThemeColor(0xFFEEF0F6, 0xFF222843)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 18) {
      canvas.drawLine(Offset(x + 0.5, 0), Offset(x + 0.5, size.height), p);
    }
    for (double y = 0; y < size.height; y += 18) {
      canvas.drawLine(Offset(0, y + 0.5), Offset(size.width, y + 0.5), p);
    }
  }

  @override
  bool shouldRepaint(NotebookPaper oldDelegate) => false;
}

/// The box page's Leitner box: five compartments, each holding a stack of
/// cards as tall as the student's count there (the biggest one full), the
/// last one green: «یاد گرفتم».
///
/// Each stack is its own pre-rendered layer (comp_s<compartment>_<height>),
/// already hidden where the box and dividers stand in front of it, laid over
/// the empty box. They fade in one after another when the page opens.
class BoxCompartments extends StatefulWidget {
  const BoxCompartments({super.key, required this.levels, this.onTap});

  /// Cards in compartments 1-5.
  final List<int> levels;

  /// Tapping a compartment (0-4); each one is then its own button.
  final ValueChanged<int>? onTap;

  /// How many heights a stack is rendered in.
  static const int heights = 9;

  /// Where each compartment's label sits on the picture, as fractions of it
  /// (projected from the 3D scene that drew it); compartment 1 is on the right.
  static const spots = [(0.881, 0.667), (0.700, 0.708), (0.516, 0.750), (0.327, 0.792), (0.133, 0.836)];

  /// The stack height (0 = empty) for [count] when the fullest has [most].
  static int heightFor(int count, int most) => count <= 0 ? 0 : (count / (most < 1 ? 1 : most) * heights).round().clamp(1, heights);

  /// What a screen reader says for compartment [i].
  static String spoken(int i, int count) => '${i == 4 ? 'یاد گرفتم' : 'خانهٔ ${_fa(i + 1)}'}: ${_fa(count)} کارت';

  @override
  State<BoxCompartments> createState() => _BoxCompartmentsState();
}

class _BoxCompartmentsState extends State<BoxCompartments> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.isAnimating || _c.value > 0) return;
    if (BoxArt.skipRise || (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final levels = [for (var i = 0; i < 5; i++) i < widget.levels.length ? widget.levels[i] : 0];
    final most = levels.fold<int>(0, (a, b) => b > a ? b : a);
    final onTap = widget.onTap;
    Widget layer(String name) => Positioned.fill(child: Image.asset('$_dir/$name.webp', fit: BoxFit.fill, gaplessPlayback: true));
    final picture = LayoutBuilder(builder: (context, size) {
      final w = size.maxWidth, h = size.maxHeight;
      return AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Stack(clipBehavior: Clip.none, children: [
          layer('comp_box'),
          // Compartment 1 sits furthest back, so it's laid first.
          for (var i = 0; i < 5; i++)
            if (BoxCompartments.heightFor(levels[i], most) case final s when s > 0)
              Opacity(
                opacity: Interval(i * 0.12, 0.5 + i * 0.12, curve: Curves.easeOut).transform(_c.value),
                child: Stack(children: [layer('comp_s${i + 1}_$s')]),
              ),
          // Each compartment's number on the front wall.
          for (var i = 0; i < 5; i++)
            Positioned(
              left: BoxCompartments.spots[i].$1 * w,
              top: BoxCompartments.spots[i].$2 * h,
              child: FractionalTranslation(
                translation: const Offset(-0.5, -0.5),
                child: Transform.rotate(angle: -0.08, child: _NameLabel(index: i, height: w * 0.066)),
              ),
            ),
        ]),
      );
    });
    return AspectRatio(
      aspectRatio: 961 / 340,
      child: onTap == null
          ? Semantics(label: [for (var i = 0; i < 5; i++) BoxCompartments.spoken(i, levels[i])].join('، '), excludeSemantics: true, child: picture)
          : LayoutBuilder(builder: (context, size) {
              final w = size.maxWidth;
              final slot = w * 0.185;
              return Stack(children: [
                ExcludeSemantics(child: picture),
                // One tap area per compartment, over its stack and label.
                for (var i = 0; i < 5; i++)
                  Positioned(
                    left: BoxCompartments.spots[i].$1 * w - slot / 2,
                    width: slot,
                    top: 0,
                    bottom: 0,
                    child: Semantics(
                      container: true,
                      button: true,
                      label: BoxCompartments.spoken(i, levels[i]),
                      excludeSemantics: true,
                      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => onTap(i)),
                    ),
                  ),
              ]);
            }),
    );
  }
}

String _fa(int n) => n.toString().split('').map((d) => '۰۱۲۳۴۵۶۷۸۹'[int.parse(d)]).join();

/// A paper label on the box with its compartment's number; «یاد گرفتم» is a
/// green check.
class _NameLabel extends StatelessWidget {
  const _NameLabel({required this.index, required this.height});

  final int index;
  final double height;

  @override
  Widget build(BuildContext context) {
    final learned = index == 4;
    return Container(
      height: height,
      constraints: BoxConstraints(minWidth: height * 1.5),
      padding: EdgeInsets.symmetric(horizontal: height * 0.3),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: learned ? const Color(0xFF1C9A62) : const Color(0xFFFFFDF6),
        borderRadius: BorderRadius.circular(height * 0.3),
        boxShadow: const [BoxShadow(color: Color(0x335A4632), blurRadius: 2, offset: Offset(0, 1))],
      ),
      child: learned
          ? Icon(Icons.check_rounded, size: height * 0.72, color: Colors.white)
          : Text(
              _fa(index + 1),
              style: TextStyle(
                fontFamily: AppFonts.iranSansVar,
                fontVariations: AppFonts.fontVariations(1000),
                fontSize: height * 0.66,
                height: 1.1,
                color: const Color(0xFF5A4632),
              ),
            ),
    );
  }
}

/// A count short enough for a narrow column: ۹۸۷، ۱٫۲ هزار، ۳۴ هزار.
String shortCount(int n) {
  if (n < 1000) return _fa(n);
  if (n < 10000) {
    final tenths = (n / 100).round();
    return tenths % 10 == 0 ? '${_fa(tenths ~/ 10)} هزار' : '${_fa(tenths ~/ 10)}٫${_fa(tenths % 10)} هزار';
  }
  return '${_fa((n / 1000).round())} هزار';
}

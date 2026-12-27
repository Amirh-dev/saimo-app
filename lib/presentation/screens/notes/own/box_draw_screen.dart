import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/widgets/net_image.dart';
import 'package:simo_learn/utils/_utils.dart';

// «روی عکس بپوشون»: the student sticks «برچسب»s on a picture, each over a
// place to remember. Shared by free picture cards and own notes' figures.
//
// One finger: draw a برچسب on empty space, drag one to move it, drag a
// selected one's corner to resize it. A tap selects (no instant delete).
// Two fingers zoom. The first visit shows a 3-step tutorial; «؟» reopens it.

/// What the student made: the places, and (free cards) whether they're asked
/// all on one card.
class BoxDrawResult {
  const BoxDrawResult(this.masks, {this.together = false});
  final List<ReviewMask> masks;
  final bool together;
}

class BoxDrawScreen extends StatefulWidget {
  const BoxDrawScreen({
    super.key,
    required this.imageUrl,
    this.initial = const [],
    this.askMode = false,
    this.together = false,
    this.picture,
  });

  final String imageUrl;
  final List<ReviewMask> initial;

  /// Free cards only: offer the «همه در یک کارت» switch. Own notes always
  /// make one card per place.
  final bool askMode;
  final bool together;

  /// Stands in for the network picture (tests).
  final Widget? picture;

  /// Set once the tutorial has been seen.
  static const tutorialKey = 'box_draw_tutorial_v1';

  static const canvasKey = ValueKey('box-draw-canvas');

  /// Tests: the tutorial's demo stands still so frames settle.
  static bool still = false;

  @override
  State<BoxDrawScreen> createState() => _BoxDrawScreenState();
}

enum _Drag { none, draw, move, resize, zoom }

const _minW = 14.0, _minH = 10.0; // px, in picture space
const _handle = 18.0;

class _BoxDrawScreenState extends State<BoxDrawScreen> {
  late final List<ReviewMask> _boxes = [for (final m in widget.initial) _plain(m)];
  late bool _together = widget.together;
  int? _selected;
  (int, ReviewMask)? _removed;

  // Picture size on screen, before zoom.
  Size _size = Size.zero;

  // Zoom: screen = picture * _scale + _pan.
  double _scale = 1;
  Offset _pan = Offset.zero;

  _Drag _drag = _Drag.none;
  Offset _down = Offset.zero; // where the finger went down (screen)
  Offset _start = Offset.zero; // picture space
  Rect _startRect = Rect.zero;
  int _corner = 0; // 0 top-left, 1 top-right, 2 bottom-left, 3 bottom-right
  Rect? _drawing;
  double _startScale = 1;
  Offset _startFocal = Offset.zero, _startPan = Offset.zero;

  static ReviewMask _plain(ReviewMask m) => ReviewMask(x: m.x, y: m.y, w: m.w, h: m.h, label: m.label, target: false);

  @override
  void initState() {
    super.initState();
    _maybeTutorial();
  }

  Future<void> _maybeTutorial() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(BoxDrawScreen.tutorialKey) ?? false) return;
      await prefs.setBool(BoxDrawScreen.tutorialKey, true);
    } catch (_) {
      return;
    }
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showBoxTutorial(context);
    });
  }

  // ---------------- geometry

  Offset _toPicture(Offset screen) => (screen - _pan) / _scale;

  Rect _px(ReviewMask m) => Rect.fromLTWH(m.x / 100 * _size.width, m.y / 100 * _size.height, m.w / 100 * _size.width, m.h / 100 * _size.height);

  ReviewMask _mask(Rect r, {String? label}) => ReviewMask(
        x: r.left / _size.width * 100,
        y: r.top / _size.height * 100,
        w: r.width / _size.width * 100,
        h: r.height / _size.height * 100,
        label: label,
        target: false,
      );

  Rect _clampRect(Rect r) {
    final w = math.min(r.width, _size.width), h = math.min(r.height, _size.height);
    final l = r.left.clamp(0.0, _size.width - w), t = r.top.clamp(0.0, _size.height - h);
    return Rect.fromLTWH(l, t, w, h);
  }

  Offset _clampPoint(Offset p) => Offset(p.dx.clamp(0.0, _size.width), p.dy.clamp(0.0, _size.height));

  Offset _clampPan(Offset pan, double scale) => Offset(
        pan.dx.clamp(_size.width * (1 - scale), 0.0),
        pan.dy.clamp(_size.height * (1 - scale), 0.0),
      );

  int? _hit(Offset p) {
    final slop = 6 / _scale;
    for (var i = _boxes.length - 1; i >= 0; i--) {
      if (_px(_boxes[i]).inflate(slop).contains(p)) return i;
    }
    return null;
  }

  int? _hitCorner(Offset p) {
    final s = _selected;
    if (s == null || s >= _boxes.length) return null;
    final r = _px(_boxes[s]);
    final corners = [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight];
    final reach = 24 / _scale;
    for (var i = 0; i < 4; i++) {
      if ((corners[i] - p).distance <= reach) return i;
    }
    return null;
  }

  // ---------------- gestures

  void _onStart(ScaleStartDetails d) {
    if (_size.isEmpty) return;
    if (d.pointerCount >= 2) {
      _drag = _Drag.zoom;
      _drawing = null;
      _startScale = _scale;
      _startFocal = d.localFocalPoint;
      _startPan = _pan;
      return;
    }
    final p = _toPicture(_down);
    _start = p;
    final corner = _hitCorner(p);
    if (corner != null) {
      _drag = _Drag.resize;
      _corner = corner;
      _startRect = _px(_boxes[_selected!]);
      return;
    }
    final hit = _hit(p);
    if (hit != null) {
      setState(() {
        _drag = _Drag.move;
        _selected = hit;
        _startRect = _px(_boxes[hit]);
      });
      return;
    }
    setState(() {
      _drag = _Drag.draw;
      _selected = null;
      _removed = null;
      _drawing = Rect.fromPoints(_clampPoint(p), _clampPoint(p));
    });
  }

  void _onUpdate(ScaleUpdateDetails d) {
    switch (_drag) {
      case _Drag.zoom:
        final scale = (_startScale * d.scale).clamp(1.0, 4.0);
        final anchor = (_startFocal - _startPan) / _startScale;
        setState(() {
          _scale = scale;
          _pan = _clampPan(d.localFocalPoint - anchor * scale, scale);
        });
      case _Drag.draw:
        setState(() => _drawing = Rect.fromPoints(_clampPoint(_start), _clampPoint(_toPicture(d.localFocalPoint))));
      case _Drag.move:
        final i = _selected;
        if (i == null) return;
        final r = _clampRect(_startRect.shift(_toPicture(d.localFocalPoint) - _start));
        setState(() => _boxes[i] = _mask(r, label: _boxes[i].label));
      case _Drag.resize:
        final i = _selected;
        if (i == null) return;
        final s = _startRect;
        final fixed = [s.bottomRight, s.bottomLeft, s.topRight, s.topLeft][_corner];
        final p = _clampPoint(_toPicture(d.localFocalPoint));
        // Keep the dragged corner on its side of the fixed one, at least a
        // small برچسب big.
        final left = _corner.isEven ? math.min(p.dx, fixed.dx - _minW) : fixed.dx;
        final right = _corner.isEven ? fixed.dx : math.max(p.dx, fixed.dx + _minW);
        final top = _corner < 2 ? math.min(p.dy, fixed.dy - _minH) : fixed.dy;
        final bottom = _corner < 2 ? fixed.dy : math.max(p.dy, fixed.dy + _minH);
        final r = _clampRect(Rect.fromLTRB(left, top, right, bottom));
        setState(() => _boxes[i] = _mask(r, label: _boxes[i].label));
      case _Drag.none:
        break;
    }
  }

  void _onEnd(ScaleEndDetails _) {
    if (_drag == _Drag.draw) {
      final r = _drawing;
      setState(() {
        if (r != null && r.width >= _minW && r.height >= _minH && _boxes.length < 30) {
          _boxes.add(_mask(r));
          _selected = _boxes.length - 1;
        }
        _drawing = null;
      });
    }
    _drag = _Drag.none;
  }

  void _onTap(TapUpDetails d) {
    final hit = _hit(_toPicture(d.localPosition));
    setState(() => _selected = hit);
  }

  // ---------------- actions

  void _delete() {
    final i = _selected;
    if (i == null) return;
    setState(() {
      _removed = (i, _boxes.removeAt(i));
      _selected = null;
    });
  }

  void _restore() {
    final r = _removed;
    if (r == null) return;
    setState(() {
      final at = math.min(r.$1, _boxes.length);
      _boxes.insert(at, r.$2);
      _removed = null;
      _selected = at;
    });
  }

  Future<void> _name() async {
    final i = _selected;
    if (i == null) return;
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(initial: _boxes[i].label ?? '', number: i + 1),
    );
    if (name == null || !mounted || i >= _boxes.length) return;
    final m = _boxes[i];
    setState(() => _boxes[i] = ReviewMask(x: m.x, y: m.y, w: m.w, h: m.h, label: name.isEmpty ? null : name, target: false));
  }

  int get _cardCount => _boxes.isEmpty ? 0 : (widget.askMode && _together ? 1 : _boxes.length);

  void _done() => Navigator.of(context).pop(BoxDrawResult(List.unmodifiable(_boxes), together: widget.askMode && _together));

  Future<void> _preview() async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => BoxPreviewScreen(
        imageUrl: widget.imageUrl,
        picture: widget.picture,
        cards: occlusionCards(_boxes, together: widget.askMode && _together),
      ),
    ));
    if (ok == true && mounted) _done();
  }

  // ---------------- build

  @override
  Widget build(BuildContext context) {
    final n = _cardCount;
    return NotesPage(
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (_removed != null) ...[_undoBar(), const SizedBox(height: 10)],
          if (widget.askMode && _boxes.length > 1) ...[_modeToggle(), const SizedBox(height: 10)],
          Row(children: [
            _OutlineButton(icon: Icons.visibility_outlined, label: 'پیش‌نمایش', onTap: _boxes.isEmpty ? null : _preview),
            const SizedBox(width: 10),
            Expanded(
              child: _MainButton(
                label: _boxes.isEmpty ? 'یه جا رو بپوشون' : '${faNum(n)} کارت بساز',
                onTap: _boxes.isEmpty ? null : _done,
              ),
            ),
          ]),
        ]),
      ),
      child: Column(children: [
        NotesTopBar(
          title: 'روی عکس بپوشون',
          subtitle: 'هر جا که باید یادت بمونه رو بکش',
          close: true,
          trailing: NRoundButton(icon: Icons.question_mark_rounded, label: 'راهنما', onTap: () => showBoxTutorial(context)),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Center(child: _canvas()),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.zoom_in_rounded, size: 16, color: AppColors.gray),
            const SizedBox(width: 4),
            Flexible(
              child: NText(
                _boxes.isEmpty ? 'با دو انگشت بزرگش کن تا دقیق‌تر بکشی' : 'روی برچسب بزن تا جابه‌جا یا پاکش کنی',
                size: 12,
                weight: 600,
                color: AppColors.gray,
                maxLines: 1,
              ),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _canvas() {
    final picture = widget.picture ?? NetImage(widget.imageUrl, fit: BoxFit.contain);
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(children: [
        Transform(
          key: BoxDrawScreen.canvasKey,
          transform: Matrix4.identity()
            ..translateByDouble(_pan.dx, _pan.dy, 0, 1)
            ..scaleByDouble(_scale, _scale, 1, 1),
          child: Stack(children: [
            picture,
            Positioned.fill(
              child: LayoutBuilder(builder: (context, c) {
                _size = Size(c.maxWidth, c.maxHeight);
                return Stack(clipBehavior: Clip.none, children: [
                  for (var i = 0; i < _boxes.length; i++) _sticker(i),
                  if (_drawing != null)
                    Positioned.fromRect(
                      rect: _drawing!,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.3),
                          border: Border.all(color: AppColors.primary, width: 2 / _scale),
                          borderRadius: BorderRadius.circular(8 / _scale),
                        ),
                      ),
                    ),
                ]);
              }),
            ),
          ]),
        ),
        Positioned.fill(
          child: Listener(
            onPointerDown: (e) => _down = e.localPosition,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: _onTap,
              onScaleStart: _onStart,
              onScaleUpdate: _onUpdate,
              onScaleEnd: _onEnd,
            ),
          ),
        ),
        if (_selected != null && _selected! < _boxes.length && _drag == _Drag.none) _actionBar(_selected!),
      ]),
    );
  }

  Widget _sticker(int i) {
    final r = _px(_boxes[i]);
    final on = _selected == i;
    final k = 1 / _scale; // handles and text keep their size when zoomed
    return Positioned.fromRect(
      rect: r,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(8 * k),
              border: on ? Border.all(color: AppColors.black1, width: 2.5 * k) : null,
            ),
            child: FittedBox(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 4 * k),
                child: NText(faNum(i + 1), size: 14 * k, weight: 1000, color: Colors.white, maxLines: 1),
              ),
            ),
          ),
        ),
        if (on)
          for (final a in const [Alignment.topLeft, Alignment.topRight, Alignment.bottomLeft, Alignment.bottomRight])
            Positioned.fill(
              child: Align(
                alignment: a,
                child: Transform.translate(
                  offset: Offset(a.x * _handle * k / 2.4, a.y * _handle * k / 2.4),
                  child: Container(
                    width: _handle * k,
                    height: _handle * k,
                    decoration: BoxDecoration(color: AppColors.whiteSec, shape: BoxShape.circle, border: Border.all(color: AppColors.black1, width: 2.5 * k)),
                  ),
                ),
              ),
            ),
      ]),
    );
  }

  /// «پاک» and «اسمش», under (or over) the selected برچسب, unzoomed.
  Widget _actionBar(int i) {
    final r = _px(_boxes[i]);
    final screen = Rect.fromPoints(r.topLeft * _scale + _pan, r.bottomRight * _scale + _pan);
    const w = 170.0, h = 40.0;
    final below = screen.bottom + 12 + h <= _size.height;
    final top = below ? screen.bottom + 12 : math.max(0.0, screen.top - 12 - h);
    final left = (screen.center.dx - w / 2).clamp(4.0, math.max(4.0, _size.width - w - 4)).toDouble();
    final label = _boxes[i].label;
    return Positioned(
      left: left,
      top: top,
      width: w,
      height: h,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.inverse,
          borderRadius: BorderRadius.circular(100),
          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 12, offset: Offset(0, 4))],
        ),
        child: Row(children: [
          Expanded(
            child: _BarItem(icon: Icons.edit_rounded, label: label == null || label.isEmpty ? 'اسمش' : label, onTap: _name),
          ),
          Container(width: 1, height: 20, color: const Color(0x33FFFFFF)),
          Expanded(child: _BarItem(icon: Icons.delete_outline_rounded, label: 'پاک', onTap: _delete)),
        ]),
      ),
    );
  }

  Widget _undoBar() {
    final n = _removed!.$1 + 1;
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(color: AppColors.inverse, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        Expanded(child: NText('برچسب ${faNum(n)} پاک شد', size: 13, weight: 800, color: Colors.white, maxLines: 1)),
        Semantics(
          button: true,
          child: GestureDetector(
            onTap: _restore,
            behavior: HitTestBehavior.opaque,
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 12, horizontal: 4),
              child: Row(children: [
                Icon(Icons.undo_rounded, size: 18, color: Color(0xFFFF9A6B)),
                SizedBox(width: 4),
                NText('برگردون', size: 13, weight: 900, color: Color(0xFFFF9A6B), maxLines: 1),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _modeToggle() => TogetherSwitch(
        on: _together,
        count: _boxes.length,
        what: 'برچسب',
        onChanged: (v) => setState(() => _together = v),
      );
}

// ------------------------------------------------------------ small parts

/// «همه در یک کارت»: off (default) makes one card per [what] (blank or
/// برچسب); on makes one card asking them all.
class TogetherSwitch extends StatelessWidget {
  const TogetherSwitch({super.key, required this.on, required this.count, required this.what, required this.onChanged});
  final bool on;
  final int count;
  final String what;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
        toggled: on,
        label: 'همه در یک کارت',
        excludeSemantics: true,
        child: GestureDetector(
          onTap: () => onChanged(!on),
          behavior: HitTestBehavior.opaque,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
            decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(18)),
            child: Row(children: [
              Icon(on ? Icons.crop_square_rounded : Icons.filter_none_rounded, size: 20, color: AppColors.black1),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const NText('همه در یک کارت', size: 13.5, weight: 900, maxLines: 1),
                  NText(
                    on ? 'یک کارت؛ همه رو با هم می‌پرسه' : 'خاموش: هر $what یک کارت جدا (${faNum(count)} کارت)',
                    size: 11,
                    weight: 600,
                    color: AppColors.gray,
                    maxLines: 1,
                  ),
                ]),
              ),
              const SizedBox(width: 8),
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 46,
                height: 28,
                padding: const EdgeInsets.all(3),
                alignment: on ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                decoration: BoxDecoration(color: on ? AppColors.inverse : AppColors.gray2, borderRadius: BorderRadius.circular(100)),
                child: Container(width: 22, height: 22, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
              ),
            ]),
          ),
        ),
      );
}

class _BarItem extends StatelessWidget {
  const _BarItem({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 16, color: Colors.white),
            const SizedBox(width: 4),
            Flexible(child: NText(label, size: 12.5, weight: 900, color: Colors.white, maxLines: 1)),
          ]),
        ),
      );
}

class _MainButton extends StatelessWidget {
  const _MainButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: onTap != null,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            height: 54,
            decoration: BoxDecoration(color: onTap == null ? AppColors.gray2 : AppColors.primary, borderRadius: BorderRadius.circular(100)),
            child: Center(child: NText(label, size: 15, weight: 900, color: Colors.white, maxLines: 1)),
          ),
        ),
      );
}

class _OutlineButton extends StatelessWidget {
  const _OutlineButton({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: onTap != null,
        child: GestureDetector(
          onTap: onTap,
          child: Opacity(
            opacity: onTap == null ? 0.45 : 1,
            child: Container(
              height: 54,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(100)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: 18, color: AppColors.black1),
                const SizedBox(width: 6),
                NText(label, size: 14, weight: 900, maxLines: 1),
              ]),
            ),
          ),
        ),
      );
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial, required this.number});
  final String initial;
  final int number;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: AppColors.whiteSec,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: NText('اسم برچسب ${faNum(widget.number)}', size: 16, weight: 1000),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const NText('موقع مرور، جواب همین‌جا نشون داده میشه.', size: 12, weight: 600, color: AppColors.gray),
            const SizedBox(height: 10),
            TextField(
              controller: _c,
              autofocus: true,
              maxLength: 60,
              textInputAction: TextInputAction.done,
              onSubmitted: (v) => Navigator.of(context).pop(v.trim()),
              decoration: const InputDecoration(hintText: 'مثلاً هسته', counterText: ''),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const NText('بی‌خیال', size: 13, weight: 800, color: AppColors.gray)),
            TextButton(onPressed: () => Navigator.of(context).pop(_c.text.trim()), child: const NText('ثبت', size: 13, weight: 900)),
          ],
        ),
      );
}

// ------------------------------------------------------------ preview

/// Pages through the cards the برچسب‌ها make, as review will show them.
class BoxPreviewScreen extends StatefulWidget {
  const BoxPreviewScreen({super.key, required this.imageUrl, required this.cards, this.picture});
  final String imageUrl;
  final List<List<ReviewMask>> cards;
  final Widget? picture;

  @override
  State<BoxPreviewScreen> createState() => _BoxPreviewScreenState();
}

class _BoxPreviewScreenState extends State<BoxPreviewScreen> {
  int _at = 0;
  final _open = <int>{};

  @override
  Widget build(BuildContext context) {
    final total = widget.cards.length;
    return NotesPage(
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: _MainButton(label: 'خوبه، بساز', onTap: () => Navigator.of(context).pop(true)),
      ),
      child: Column(children: [
        NotesTopBar(title: 'پیش‌نمایش مرور', subtitle: 'کارت ${faNum(_at + 1)} از ${faNum(total)}', close: true),
        Expanded(
          child: PageView.builder(
            itemCount: total,
            onPageChanged: (i) => setState(() => _at = i),
            itemBuilder: (context, i) {
              final open = _open.contains(i);
              return Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: GestureDetector(
                    onTap: () => setState(() => open ? _open.remove(i) : _open.add(i)),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.whiteSec,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: const ThemeColor(0xFFD6E4FF, 0xFF273E73), width: 3),
                      ),
                      child: Column(children: [
                        OcclusionPicture(
                          picture: widget.picture ?? NetImage(widget.imageUrl, fit: BoxFit.contain),
                          masks: widget.cards[i],
                          open: open,
                        ),
                        const SizedBox(height: 12),
                        NText(open ? 'جوابش این بود' : 'زیر «؟» چی نوشته؟', size: 16, weight: 1000, maxLines: 1),
                        NText(open ? 'دوباره بزن تا بپوشونه' : 'بزن تا جواب رو ببینی', size: 12, weight: 600, color: AppColors.gray, maxLines: 1),
                      ]),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (total > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: _Dots(count: total, at: _at),
          ),
      ]),
    );
  }
}

/// A picture card as review shows it: asked places orange with «؟», the
/// rest gray; [open] lifts the asked ones and shows their names.
class OcclusionPicture extends StatelessWidget {
  const OcclusionPicture({super.key, required this.picture, required this.masks, this.open = false, this.radius = 14});
  final Widget picture;
  final List<ReviewMask> masks;
  final bool open;
  final double radius;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(children: [
          picture,
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, c) => Stack(clipBehavior: Clip.none, children: [
                for (final m in masks)
                  Positioned(
                    left: m.x / 100 * c.maxWidth,
                    top: m.y / 100 * c.maxHeight,
                    width: m.w / 100 * c.maxWidth,
                    height: m.h / 100 * c.maxHeight,
                    child: m.target && open
                        ? Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const ThemeColor(0xFF0F8A48, 0xFF7EF1B3), width: 2.5),
                            ),
                            child: (m.label ?? '').isEmpty
                                ? null
                                : FittedBox(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(color: const Color(0xFF0F8A48), borderRadius: BorderRadius.circular(100)),
                                      child: NText(m.label!, size: 12, weight: 900, color: Colors.white, maxLines: 1),
                                    ),
                                  ),
                          )
                        : Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: m.target ? AppColors.primary : const Color(0xFFB9BCC6),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: m.target
                                ? const FittedBox(
                                    child: Padding(padding: EdgeInsets.all(2), child: NText('؟', size: 16, weight: 1000, color: Colors.white, maxLines: 1)))
                                : null,
                          ),
                  ),
              ]),
            ),
          ),
        ]),
      );
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.at});
  final int count;
  final int at;

  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < math.min(count, 12); i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: i == at ? 22 : 8,
            height: 8,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(color: i == at ? AppColors.inverse : AppColors.gray2, borderRadius: BorderRadius.circular(9)),
          ),
      ]);
}

// ------------------------------------------------------------ tutorial

/// The 3-step «how it works», over the drawing screen.
Future<void> showBoxTutorial(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.whiteSec,
      isScrollControlled: true,
      useSafeArea: true,
      barrierColor: const Color(0x99000000),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (_) => const Directionality(textDirection: TextDirection.rtl, child: BoxTutorial()),
    );

class BoxTutorial extends StatefulWidget {
  const BoxTutorial({super.key, this.step = 0});
  final int step;

  @override
  State<BoxTutorial> createState() => _BoxTutorialState();
}

class _BoxTutorialState extends State<BoxTutorial> with SingleTickerProviderStateMixin {
  late int _step = widget.step;
  late final AnimationController _t = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  static const _steps = [
    ('جاهایی که باید یادت بمونه رو بپوشون', 'انگشتت رو روی یه اسم بکش؛ یه برچسب نارنجی روش می‌چسبه.'),
    ('برچسب رو درست کن', 'روی برچسب بزن: جابه‌جاش کن یا از گوشه‌هاش بزرگ و کوچیکش کن.'),
    ('موقع مرور این‌طوری می‌پرسه', 'هر بار یکی از جاها «؟» میشه و باید یادت بیاد زیرش چی بود.'),
  ];

  @override
  void initState() {
    super.initState();
    if (BoxDrawScreen.still) {
      _t.value = 0.8;
    } else {
      _t.repeat();
    }
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  void _next() {
    if (_step >= 2) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _step++);
  }

  @override
  Widget build(BuildContext context) {
    final (title, body) = _steps[_step];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: const ThemeColor(0xFFFFF6E8, 0xFF453A36), borderRadius: BorderRadius.circular(24)),
            child: AnimatedBuilder(animation: _t, builder: (context, _) => _demo(_step, _t.value)),
          ),
        ),
        const SizedBox(height: 18),
        _Dots(count: 3, at: _step),
        const SizedBox(height: 14),
        NText(title, size: 19, weight: 1000, align: TextAlign.center, maxLines: 2),
        const SizedBox(height: 6),
        NText(body, size: 13.5, weight: 600, color: AppColors.gray, align: TextAlign.center, height: 1.8, maxLines: 3),
        const SizedBox(height: 18),
        Row(children: [
          if (_step < 2)
            Semantics(
              button: true,
              child: GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                behavior: HitTestBehavior.opaque,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  child: NText('رد کن', size: 14, weight: 800, color: AppColors.gray, maxLines: 1),
                ),
              ),
            ),
          Expanded(child: _MainButton(label: _step < 2 ? 'بعدی' : 'بزن بریم', onTap: _next)),
        ]),
      ]),
    );
  }
}

/// The tutorial's sample: a cell with four named parts.
const _demoLabels = [
  ('هسته', Offset(0.08, 0.10)),
  ('میتوکندری', Offset(0.62, 0.12)),
  ('غشای سلول', Offset(0.06, 0.80)),
  ('ریبوزوم', Offset(0.64, 0.82)),
];
const _demoBoxes = [
  Rect.fromLTWH(5, 6, 26, 11),
  Rect.fromLTWH(59, 8, 36, 11),
  Rect.fromLTWH(3, 76, 36, 11),
  Rect.fromLTWH(61, 78, 30, 11),
];

double _ease(double t, double a, double b) => Curves.easeInOut.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

Widget _demo(int step, double t) {
  const w = 280.0, h = w * 0.78;
  Rect px(Rect p) => Rect.fromLTWH(p.left / 100 * w, p.top / 100 * h, p.width / 100 * w, p.height / 100 * h);
  final children = <Widget>[];
  Offset? finger;
  switch (step) {
    case 0:
      // The finger drags from the label's corner; the برچسب grows behind it.
      final target = px(_demoBoxes[0]);
      final k = _ease(t, 0.15, 0.65);
      final r = Rect.fromLTRB(target.left, target.top, target.left + target.width * k, target.top + target.height * k);
      if (k > 0) children.add(Positioned.fromRect(rect: r, child: _demoSticker(k >= 1 ? '۱' : null, drawing: k < 1)));
      finger = r.bottomRight;
    case 1:
      // Selected; a corner pulled out a little.
      final base = px(_demoBoxes[0]);
      final grow = 14 * _ease(t, 0.2, 0.7);
      final r = Rect.fromLTRB(base.left, base.top, base.right - 14 + grow, base.bottom);
      children.add(Positioned.fromRect(rect: r, child: _demoSticker('۱', selected: true)));
      finger = r.bottomRight;
    default:
      // Each place is asked in turn.
      final asked = BoxDrawScreen.still ? 1 : (t * 4).floor() % 4;
      return SizedBox(
        width: w,
        height: h,
        child: OcclusionPicture(
          radius: 16,
          picture: const _DemoCell(),
          masks: [
            for (var i = 0; i < 4; i++)
              ReviewMask(x: _demoBoxes[i].left, y: _demoBoxes[i].top, w: _demoBoxes[i].width, h: _demoBoxes[i].height, target: i == asked),
          ],
        ),
      );
  }
  return SizedBox(
    width: w,
    height: h,
    child: Stack(clipBehavior: Clip.none, children: [
      const Positioned.fill(child: ClipRRect(borderRadius: BorderRadius.all(Radius.circular(16)), child: _DemoCell())),
      ...children,
      Positioned(left: finger.dx - 14, top: finger.dy - 10, child: const _Finger()),
    ]),
  );
}

Widget _demoSticker(String? n, {bool selected = false, bool drawing = false}) => Stack(clipBehavior: Clip.none, children: [
      Positioned.fill(
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: drawing ? AppColors.primary.withValues(alpha: 0.35) : AppColors.primary,
            borderRadius: BorderRadius.circular(7),
            border: selected ? Border.all(color: AppColors.black1, width: 2.5) : (drawing ? Border.all(color: AppColors.primary, width: 2) : null),
          ),
          child: n == null ? null : NText(n, size: 12, weight: 1000, color: Colors.white, maxLines: 1),
        ),
      ),
      if (selected)
        for (final a in const [Alignment.topLeft, Alignment.topRight, Alignment.bottomLeft, Alignment.bottomRight])
          Positioned.fill(
            child: Align(
              alignment: a,
              child: Transform.translate(
                offset: Offset(a.x * 6, a.y * 6),
                child: Container(
                  width: 13,
                  height: 13,
                  decoration: BoxDecoration(color: AppColors.whiteSec, shape: BoxShape.circle, border: Border.all(color: AppColors.black1, width: 2.2)),
                ),
              ),
            ),
          ),
    ]);

class _Finger extends StatelessWidget {
  const _Finger();

  @override
  Widget build(BuildContext context) => Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.88),
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.black1, width: 2.5),
          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 4))],
        ),
        child: const Icon(Icons.touch_app_rounded, size: 22, color: AppColors.black1),
      );
}

class _DemoCell extends StatelessWidget {
  const _DemoCell();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth.isFinite ? c.maxWidth : 280.0;
          final h = w * 0.78;
          return SizedBox(
            width: w,
            height: h,
            child: Stack(children: [
              Positioned.fill(child: CustomPaint(painter: _CellPainter())),
              for (final (t, o) in _demoLabels)
                Positioned(left: o.dx * w, top: o.dy * h, child: NText(t, size: w * 0.045, weight: 900, color: const ThemeColor(0xFF26262E, 0xFFEEF0FA), maxLines: 1)),
            ]),
          );
        },
      );
}

class _CellPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = const ThemeColor(0xFFFFFDF7, 0xFF141930));
    final cell = Rect.fromCenter(center: s.center(Offset.zero), width: s.width * 0.62, height: s.height * 0.5);
    final rr = RRect.fromRectAndRadius(cell, Radius.circular(s.width * 0.18));
    canvas.drawRRect(rr, Paint()..color = const ThemeColor(0xFFDDF3E6, 0xFF214345));
    canvas.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = const Color(0xFF2E9A62));
    final nucleus = cell.center + Offset(-s.width * 0.08, 0);
    canvas.drawCircle(nucleus, s.width * 0.09, Paint()..color = const Color(0xFFC9B6F2));
    canvas.drawCircle(nucleus, s.width * 0.03, Paint()..color = const Color(0xFF7A55D6));
    final mito = Rect.fromCenter(center: cell.center + Offset(s.width * 0.16, -s.height * 0.08), width: s.width * 0.16, height: s.height * 0.07);
    canvas.drawRRect(RRect.fromRectAndRadius(mito, const Radius.circular(40)), Paint()..color = const Color(0xFFFFC9A8));
    for (final d in const [Offset(0.14, 0.1), Offset(0.18, 0.12), Offset(0.2, 0.07)]) {
      canvas.drawCircle(cell.center + Offset(s.width * d.dx, s.height * d.dy), 4, Paint()..color = const Color(0xFF3F6FD8));
    }
    final line = Paint()
      ..color = const ThemeColor(0xFF55555F, 0xFFB4BAD4)
      ..strokeWidth = 1.6;
    canvas.drawLine(Offset(s.width * 0.2, s.height * 0.17), nucleus, line);
    canvas.drawLine(Offset(s.width * 0.74, s.height * 0.19), mito.center, line);
    canvas.drawLine(Offset(s.width * 0.2, s.height * 0.78), Offset(cell.left + 8, cell.bottom - 16), line);
    canvas.drawLine(Offset(s.width * 0.74, s.height * 0.8), cell.center + Offset(s.width * 0.2, s.height * 0.1), line);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The sample cell picture, for tests and screenshots.
@visibleForTesting
Widget demoCellPicture() => const _DemoCell();

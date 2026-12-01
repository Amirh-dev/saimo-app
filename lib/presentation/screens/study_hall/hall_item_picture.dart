import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:simo_learn/features/study_hall/hall_mochi.dart';

/// A wardrobe item on its own, zoomed to fit: the drawing's real edges are
/// found once (by drawing it small and looking at which pixels it covers), so
/// a pair of glasses fills the frame as well as a coat does. Until then, and
/// where pictures cannot be drawn, it shows in its slot's usual box.
class HallItemPicture extends StatefulWidget {
  const HallItemPicture({super.key, required this.slot, required this.item, this.hairColor = 0, this.filter});

  final HallSlot slot;
  final HallItem item;
  final int hairColor;
  final ColorFilter? filter;

  @override
  State<HallItemPicture> createState() => _HallItemPictureState();
}

/// The whole area any item can draw in, in the body's 200×200 box.
const _area = Rect.fromLTWH(-20, -30, 240, 250);

final _boxes = <String, String>{};

class _HallItemPictureState extends State<HallItemPicture> {
  String? _box;

  String get _key => '${widget.slot.name}/${widget.item.id}/${widget.hairColor}';

  @override
  void initState() {
    super.initState();
    _box = _boxes[_key];
    if (_box == null) _measure();
  }

  Future<void> _measure() async {
    final key = _key;
    try {
      final svg = hallItemSvg(widget.slot, widget.item,
          hairColor: widget.hairColor, viewBox: '${_area.left} ${_area.top} ${_area.width} ${_area.height}');
      final info = await vg.loadPicture(SvgStringLoader(svg), null);
      final w = _area.width.toInt(), h = _area.height.toInt();
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec)..scale(w / info.size.width, h / info.size.height);
      canvas.drawPicture(info.picture);
      info.picture.dispose();
      final image = await rec.endRecording().toImage(w, h);
      final data = await image.toByteData();
      image.dispose();
      if (data == null) return;
      // Pairs on both sides of the body (bracelets, blush on both cheeks)
      // show one side, big enough to see.
      final mid = (100 - _area.left).toInt();
      Rect? bounds(int from, int to) {
        var minX = w, minY = h, maxX = -1, maxY = -1;
        for (var y = 0; y < h; y++) {
          for (var x = from; x < to; x++) {
            if (data.getUint8((y * w + x) * 4 + 3) > 8) {
              minX = math.min(minX, x);
              maxX = math.max(maxX, x);
              minY = math.min(minY, y);
              maxY = math.max(maxY, y);
            }
          }
        }
        return maxX < 0 ? null : Rect.fromLTRB(minX.toDouble(), minY.toDouble(), maxX.toDouble(), maxY.toDouble());
      }

      var found = bounds(0, w);
      if (found == null) return;
      if (widget.slot == HallSlot.wrist || widget.slot == HallSlot.tattoo) {
        final left = bounds(0, mid - 2), right = bounds(mid + 2, w);
        // Only when the sides are apart: a mark across the middle stays whole.
        if (left != null && right != null && bounds(mid - 2, mid + 2) == null) found = right;
      }
      final minX = found.left.toInt(), minY = found.top.toInt(), maxX = found.right.toInt(), maxY = found.bottom.toInt();
      // Square, with a little air around it.
      final side = math.max(maxX - minX, maxY - minY) + 1.0;
      final pad = side * .12 + 2;
      final cx = _area.left + (minX + maxX + 1) / 2, cy = _area.top + (minY + maxY + 1) / 2;
      final s = side + pad * 2;
      final box = '${(cx - s / 2).toStringAsFixed(1)} ${(cy - s / 2).toStringAsFixed(1)} ${s.toStringAsFixed(1)} ${s.toStringAsFixed(1)}';
      _boxes[key] = box;
      if (mounted && key == _key) setState(() => _box = box);
    } catch (_) {
      // The slot's box is fine.
    }
  }

  @override
  Widget build(BuildContext context) {
    final picture = SvgPicture.string(hallItemSvg(widget.slot, widget.item, hairColor: widget.hairColor, viewBox: _box));
    return widget.filter == null ? picture : ColorFiltered(colorFilter: widget.filter!, child: picture);
  }
}

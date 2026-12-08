// ignore_for_file: deprecated_member_use

import 'dart:io' show Directory, File, Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_cropper/image_cropper.dart';
import 'package:path_provider/path_provider.dart';
import 'package:simo_learn/presentation/widgets/_widgets.dart';
import 'package:simo_learn/utils/_utils.dart';

/// A photo ready to send: JPEG, at most 2048 on its long side.
class EditedPhoto {
  const EditedPhoto({required this.bytes, required this.width, required this.height, this.caption});

  final Uint8List bytes;
  final int width;
  final int height;
  final String? caption;
}

/// Opens the dark photo editor: crop, pen, rotate, undo and a caption.
Future<EditedPhoto?> openChatPhotoEditor(BuildContext context, Uint8List bytes) {
  return Navigator.of(context).push<EditedPhoto>(
    MaterialPageRoute(builder: (_) => ChatPhotoEditor(bytes: bytes)),
  );
}

/// Pen colors: red, yellow, blue, white.
const List<Color> chatPenColors = [
  Color(0xFFE5383B),
  Color(0xFFF2B705),
  Color(0xFF3B5BDB),
  Color(0xFFFFFFFF),
];

/// A pen line in 0-1 picture coordinates; [width] is a share of the
/// picture's width.
class PenStroke {
  PenStroke({required this.color, required this.width});

  final int color;
  final double width;
  final List<Offset> points = [];
}

class ChatPhotoEditor extends StatefulWidget {
  const ChatPhotoEditor({super.key, required this.bytes});

  final Uint8List bytes;

  @override
  State<ChatPhotoEditor> createState() => _ChatPhotoEditorState();
}

class _ChatPhotoEditorState extends State<ChatPhotoEditor> {
  final _caption = TextEditingController();
  Uint8List? _bytes;
  int _w = 1, _h = 1;

  /// Earlier pictures, for undo after a crop or rotate.
  final List<(Uint8List, int, int)> _snapshots = [];
  final List<PenStroke> _strokes = [];

  /// What undo takes back, most recent last: a stroke or a snapshot.
  final List<bool> _undoIsStroke = [];
  bool _pen = false;
  int _color = 0;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _run(() async {
      final r = await compute(normalizeChatPhoto, widget.bytes);
      _set(r);
    }, failed: () => Navigator.of(context).pop());
  }

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  void _set((Uint8List, int, int) r) {
    _bytes = r.$1;
    _w = r.$2;
    _h = r.$3;
  }

  Future<void> _run(Future<void> Function() job, {VoidCallback? failed}) async {
    setState(() => _busy = true);
    try {
      await job();
    } catch (_) {
      if (mounted) {
        showReToast(context, 'ویرایش عکس ناموفق بود.', ReToastType.failed);
        failed?.call();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Draws the pen lines into the picture, so crop and rotate keep them.
  Future<void> _bake() async {
    if (_strokes.isEmpty) return;
    final r = await compute(renderChatPhoto, (_bytes!, _strokesData(), 4096, 92));
    _snapshots.add((_bytes!, _w, _h));
    _undoIsStroke
      ..removeWhere((s) => s)
      ..add(false);
    _strokes.clear();
    _set(r);
  }

  void _rotate() => _run(() async {
        await _bake();
        final before = (_bytes!, _w, _h);
        final r = await compute(rotateChatPhoto, _bytes!);
        _snapshots.add(before);
        _undoIsStroke.add(false);
        _set(r);
      });

  void _crop() => _run(() async {
        await _bake();
        final source = await _cropSource(_bytes!);
        if (!mounted) return;
        final cropped = await ImageCropper().cropImage(
          sourcePath: source,
          compressFormat: ImageCompressFormat.jpg,
          compressQuality: 92,
          uiSettings: [
            AndroidUiSettings(
              toolbarTitle: 'برش عکس',
              toolbarColor: Colors.black,
              toolbarWidgetColor: Colors.white,
              statusBarColor: Colors.black,
              backgroundColor: Colors.black,
              activeControlsWidgetColor: AppColors.primary,
              lockAspectRatio: false,
            ),
            IOSUiSettings(title: 'برش عکس', doneButtonTitle: 'تأیید', cancelButtonTitle: 'انصراف'),
            WebUiSettings(
              context: context,
              presentStyle: WebPresentStyle.dialog,
              size: CropperSize(
                width: math.min(MediaQuery.sizeOf(context).width - 48, 520).round(),
                height: math.min(MediaQuery.sizeOf(context).height - 220, 520).round(),
              ),
              translations: const WebTranslations(
                title: 'برش عکس',
                rotateLeftTooltip: 'چرخش به چپ',
                rotateRightTooltip: 'چرخش به راست',
                cancelButton: 'انصراف',
                cropButton: 'تأیید',
              ),
            ),
          ],
        );
        if (cropped == null) return;
        final bytes = await cropped.readAsBytes();
        final r = await compute(normalizeChatPhoto, bytes);
        _snapshots.add((_bytes!, _w, _h));
        _undoIsStroke.add(false);
        _set(r);
      });

  static Future<String> _cropSource(Uint8List bytes) async {
    if (kIsWeb) return Uri.dataFromBytes(bytes, mimeType: 'image/jpeg').toString();
    final Directory dir = await getTemporaryDirectory();
    final file = File('${dir.path}${Platform.pathSeparator}chat_crop_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await file.writeAsBytes(bytes);
    return file.path;
  }

  void _undo() {
    if (_undoIsStroke.isEmpty) return;
    setState(() {
      final isStroke = _undoIsStroke.removeLast();
      if (isStroke) {
        if (_strokes.isNotEmpty) _strokes.removeLast();
      } else if (_snapshots.isNotEmpty) {
        _set(_snapshots.removeLast());
        _strokes.clear();
      }
    });
  }

  List<(int, double, List<(double, double)>)> _strokesData() => [
        for (final s in _strokes) (s.color, s.width, [for (final p in s.points) (p.dx, p.dy)]),
      ];

  Future<void> _send() async {
    await _run(() async {
      final r = await compute(renderChatPhoto, (_bytes!, _strokesData(), 2048, 85));
      if (!mounted) return;
      final caption = _caption.text.trim();
      Navigator.of(context).pop(EditedPhoto(
        bytes: r.$1,
        width: r.$2,
        height: r.$3,
        caption: caption.isEmpty ? null : caption,
      ));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                child: Row(
                  children: [
                    _DarkCircle(
                      key: const ValueKey('editor-close'),
                      icon: Icons.close_rounded,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    const Expanded(
                      child: ReText('ویرایش عکس',
                          fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white, textAlign: TextAlign.center),
                    ),
                    _DarkCircle(
                      key: const ValueKey('editor-undo'),
                      icon: Icons.undo_rounded,
                      onTap: _undoIsStroke.isEmpty || _busy ? null : _undo,
                    ),
                  ],
                ),
              ),
              Expanded(child: _canvas()),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _Tool(
                    key: const ValueKey('editor-crop'),
                    icon: Icons.crop_rounded,
                    label: 'برش',
                    onTap: _busy ? null : _crop,
                  ),
                  const SizedBox(width: 26),
                  _Tool(
                    key: const ValueKey('editor-pen'),
                    icon: Icons.edit_rounded,
                    label: 'قلم',
                    active: _pen,
                    onTap: _busy ? null : () => setState(() => _pen = !_pen),
                  ),
                  const SizedBox(width: 26),
                  _Tool(
                    key: const ValueKey('editor-rotate'),
                    icon: Icons.rotate_left_rounded,
                    label: 'چرخش',
                    onTap: _busy ? null : _rotate,
                  ),
                ],
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 160),
                child: _pen
                    ? Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < chatPenColors.length; i++)
                              GestureDetector(
                                key: ValueKey('pen-color-$i'),
                                onTap: () => setState(() => _color = i),
                                child: Container(
                                  margin: const EdgeInsets.symmetric(horizontal: 6),
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                    color: chatPenColors[i],
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: i == _color ? Colors.white : Colors.white24,
                                      width: i == _color ? 3 : 1,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                child: Row(
                  children: [
                    GestureDetector(
                      key: const ValueKey('editor-send'),
                      onTap: _busy ? null : _send,
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                        child: _busy
                            ? const Padding(
                                padding: EdgeInsets.all(14),
                                child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                              )
                            : const Icon(Icons.near_me_rounded, color: Colors.white, size: 23),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.10), borderRadius: BorderRadius.circular(28)),
                        child: TextField(
                          key: const ValueKey('editor-caption'),
                          controller: _caption,
                          minLines: 1,
                          maxLines: 3,
                          maxLength: 4000,
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(
                            fontFamily: AppFonts.iranSansVar,
                            fontSize: 12.5,
                            fontVariations: [FontVariation.weight(600)],
                            color: Colors.white,
                          ),
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: 'توضیح بنویس...',
                            hintStyle: TextStyle(
                              fontFamily: AppFonts.iranSansVar,
                              fontSize: 12,
                              color: Colors.white.withOpacity(0.45),
                            ),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _canvas() {
    final bytes = _bytes;
    if (bytes == null) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }
    return LayoutBuilder(builder: (context, box) {
      final scale = math.min(box.maxWidth / _w, box.maxHeight / _h);
      final size = Size(_w * scale, _h * scale);
      Offset norm(Offset local) => Offset(
            (local.dx / size.width).clamp(0.0, 1.0),
            (local.dy / size.height).clamp(0.0, 1.0),
          );
      return Center(
        child: SizedBox.fromSize(
          size: size,
          child: GestureDetector(
            key: const ValueKey('editor-canvas'),
            onPanStart: _pen
                ? (d) => setState(() {
                      _strokes.add(PenStroke(color: chatPenColors[_color].value, width: 5 / size.width)
                        ..points.add(norm(d.localPosition)));
                      _undoIsStroke.add(true);
                    })
                : null,
            onPanUpdate: _pen
                ? (d) {
                    if (_strokes.isEmpty) return;
                    setState(() => _strokes.last.points.add(norm(d.localPosition)));
                  }
                : null,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.memory(bytes, fit: BoxFit.fill, gaplessPlayback: true),
                CustomPaint(painter: _StrokePainter(_strokes, _strokes.fold(0, (n, s) => n + s.points.length))),
                if (_busy) const ColoredBox(color: Colors.black38),
              ],
            ),
          ),
        ),
      );
    });
  }
}

class _StrokePainter extends CustomPainter {
  _StrokePainter(this.strokes, this.pointCount);

  final List<PenStroke> strokes;
  final int pointCount;

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in strokes) {
      final paint = Paint()
        ..color = Color(s.color)
        ..strokeWidth = s.width * size.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final pts = [for (final p in s.points) Offset(p.dx * size.width, p.dy * size.height)];
      if (pts.length == 1) {
        canvas.drawCircle(pts.first, paint.strokeWidth / 2, paint..style = PaintingStyle.fill);
        continue;
      }
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final p in pts.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_StrokePainter old) => true;
}

class _DarkCircle extends StatelessWidget {
  const _DarkCircle({super.key, required this.icon, this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.10), shape: BoxShape.circle),
        // Undo points left as drawn; RTL must not mirror it into redo.
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Icon(icon, color: Colors.white.withOpacity(onTap == null ? 0.35 : 0.9), size: 21),
        ),
      ),
    );
  }
}

class _Tool extends StatelessWidget {
  const _Tool({super.key, required this.icon, required this.label, this.onTap, this.active = false});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: active ? Colors.white : Colors.white.withOpacity(0.10),
              shape: BoxShape.circle,
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Icon(icon, color: active ? Colors.black : Colors.white, size: 22),
            ),
          ),
          const SizedBox(height: 6),
          ReText(label, fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white.withOpacity(0.75)),
        ],
      ),
    );
  }
}

// Picture work, run off the main thread with compute.

img.Image _decode(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw const FormatException('not an image');
  return img.bakeOrientation(decoded);
}

img.Image _fit(img.Image image, int maxSide) {
  if (math.max(image.width, image.height) <= maxSide) return image;
  return image.width >= image.height
      ? img.copyResize(image, width: maxSide, interpolation: img.Interpolation.average)
      : img.copyResize(image, height: maxSide, interpolation: img.Interpolation.average);
}

/// Turned upright (camera orientation), at most 2048 wide, as JPEG.
(Uint8List, int, int) normalizeChatPhoto(Uint8List bytes) {
  final image = _fit(_decode(bytes), 2048);
  return (Uint8List.fromList(img.encodeJpg(image, quality: 92)), image.width, image.height);
}

/// A quarter turn to the left.
(Uint8List, int, int) rotateChatPhoto(Uint8List bytes) {
  final image = img.copyRotate(_decode(bytes), angle: -90);
  return (Uint8List.fromList(img.encodeJpg(image, quality: 92)), image.width, image.height);
}

/// Draws pen strokes (color, width share, 0-1 points) into the picture,
/// shrinks it to [maxSide] and encodes it as JPEG at [quality].
(Uint8List, int, int) renderChatPhoto(
  (Uint8List, List<(int, double, List<(double, double)>)>, int, int) job,
) {
  final (bytes, strokes, maxSide, quality) = job;
  var image = _decode(bytes);
  for (final (color, width, points) in strokes) {
    final c = img.ColorRgb8((color >> 16) & 0xFF, (color >> 8) & 0xFF, color & 0xFF);
    final thickness = math.max(1.0, width * image.width);
    final radius = math.max(1, (thickness / 2).round());
    (int, int)? last;
    for (final (x, y) in points) {
      final p = ((x * (image.width - 1)).round(), (y * (image.height - 1)).round());
      img.fillCircle(image, x: p.$1, y: p.$2, radius: radius, color: c, antialias: true);
      if (last != null) {
        img.drawLine(image,
            x1: last.$1, y1: last.$2, x2: p.$1, y2: p.$2, color: c, thickness: thickness, antialias: true);
      }
      last = p;
    }
  }
  image = _fit(image, maxSide);
  return (Uint8List.fromList(img.encodeJpg(image, quality: quality)), image.width, image.height);
}

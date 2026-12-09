// ignore_for_file: deprecated_member_use

import 'dart:io' show Directory, File, Platform;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_cropper/image_cropper.dart';
import 'package:path_provider/path_provider.dart';
import 'package:simo_learn/presentation/widgets/_widgets.dart';
import 'package:simo_learn/utils/_utils.dart';

/// The long side a photo is sent at, at most.
const int chatPhotoMaxSide = 2048;

/// Photos are edited at full size up to this long side: twice what is sent,
/// so a crop keeps its detail, and a size every phone can draw. Bigger ones
/// (48 MP cameras) are shrunk to it when they are read.
const int chatPhotoEditMaxSide = 4096;

/// Earlier pictures kept for undo; each is tens of megabytes.
const int _undoPictures = 3;

/// A photo ready to send: JPEG, at most [chatPhotoMaxSide] on its long side.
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

  /// The picture being edited: upright, full size.
  ui.Image? _image;

  /// The file [_image] was read from, until rotate or pen change it: the
  /// cropper gets it as it is instead of a new one.
  Uint8List? _file;

  /// Earlier pictures, for undo after a crop, rotate or pen.
  final List<(ui.Image, Uint8List?)> _snapshots = [];
  final List<PenStroke> _strokes = [];

  /// What undo takes back, most recent last: a stroke or a snapshot.
  final List<bool> _undoIsStroke = [];
  bool _pen = false;
  int _color = 0;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _run(() async => _replace(await decodeChatPhoto(widget.bytes), widget.bytes),
        failed: () => Navigator.of(context).pop());
  }

  @override
  void dispose() {
    _caption.dispose();
    _image?.dispose();
    for (final (image, _) in _snapshots) {
      image.dispose();
    }
    super.dispose();
  }

  /// Shows [image] in place of the current picture, which undo keeps.
  void _replace(ui.Image image, Uint8List? file) {
    if (!mounted) {
      image.dispose();
      return;
    }
    if (_image case final before?) {
      _snapshots.add((before, _file));
      _undoIsStroke.add(false);
      if (_snapshots.length > _undoPictures) {
        _snapshots.removeAt(0).$1.dispose();
        _undoIsStroke.remove(false);
      }
    }
    _image = image;
    _file = file;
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
    final baked = await renderChatPhoto(_image!, strokes: _strokes);
    _undoIsStroke.removeWhere((s) => s);
    _strokes.clear();
    _replace(baked, null);
  }

  void _rotate() => _run(() async {
        await _bake();
        _replace(await renderChatPhoto(_image!, rotateLeft: true), null);
      });

  void _crop() => _run(() async {
        await _bake();
        final source = await _cropSource(_file ?? await _png(_image!));
        if (!mounted) return;
        final cropped = await ImageCropper().cropImage(
          sourcePath: source,
          compressFormat: ImageCompressFormat.jpg,
          // As good as lossless: the photo is really encoded once, when sent.
          compressQuality: 100,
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
        _replace(await decodeChatPhoto(bytes), bytes);
      });

  static Future<Uint8List> _png(ui.Image image) async =>
      (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();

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
      if (_undoIsStroke.removeLast()) {
        if (_strokes.isNotEmpty) _strokes.removeLast();
      } else if (_snapshots.isNotEmpty) {
        final (image, file) = _snapshots.removeLast();
        _image!.dispose();
        _image = image;
        _file = file;
        _strokes.clear();
      }
    });
  }

  Future<void> _send() async {
    await _run(() async {
      final (bytes, width, height) = await encodeChatPhoto(_image!, _strokes);
      if (!mounted) return;
      final caption = _caption.text.trim();
      Navigator.of(context).pop(EditedPhoto(
        bytes: bytes,
        width: width,
        height: height,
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
    final image = _image;
    if (image == null) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }
    return LayoutBuilder(builder: (context, box) {
      final scale = math.min(box.maxWidth / image.width, box.maxHeight / image.height);
      final size = Size(image.width * scale, image.height * scale);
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
                RawImage(image: image, fit: BoxFit.fill, filterQuality: FilterQuality.medium),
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
  void paint(Canvas canvas, Size size) => _paintStrokes(canvas, size, strokes);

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

/// Draws pen lines over a picture [size] big; the same on screen and in
/// the photo sent.
void _paintStrokes(Canvas canvas, Size size, List<PenStroke> strokes) {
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

/// Reads a photo upright (the camera's rotation applied) at full size, or
/// shrunk to [chatPhotoEditMaxSide] on its long side when bigger.
Future<ui.Image> decodeChatPhoto(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodecWithSize(
    await ui.ImmutableBuffer.fromUint8List(bytes),
    getTargetSize: (w, h) => math.max(w, h) <= chatPhotoEditMaxSide
        ? const ui.TargetImageSize()
        : w >= h
            ? const ui.TargetImageSize(width: chatPhotoEditMaxSide)
            : const ui.TargetImageSize(height: chatPhotoEditMaxSide),
  );
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

/// A new picture: [image] on white (for see-through PNGs) with [strokes]
/// on top, turned a quarter left when [rotateLeft], and shrunk to [maxSide]
/// on its long side when bigger.
Future<ui.Image> renderChatPhoto(
  ui.Image image, {
  List<PenStroke> strokes = const [],
  bool rotateLeft = false,
  int? maxSide,
}) async {
  var scale = 1.0;
  if (maxSide != null) scale = math.min(1.0, maxSide / math.max(image.width, image.height));
  final w = math.max(1, (image.width * scale).round()), h = math.max(1, (image.height * scale).round());
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  if (rotateLeft) {
    canvas
      ..translate(0, w.toDouble())
      ..rotate(-math.pi / 2);
  }
  final area = Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
  canvas
    ..drawRect(area, Paint()..color = Colors.white)
    ..drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      area,
      Paint()..filterQuality = FilterQuality.medium,
    );
  _paintStrokes(canvas, area.size, strokes);
  final picture = recorder.endRecording();
  try {
    return await (rotateLeft ? picture.toImage(h, w) : picture.toImage(w, h));
  } finally {
    picture.dispose();
  }
}

/// The photo as it is sent: pen lines drawn in, at most [chatPhotoMaxSide]
/// on its long side, JPEG. The only time the photo is encoded.
Future<(Uint8List, int, int)> encodeChatPhoto(ui.Image image, List<PenStroke> strokes) async {
  final out = await renderChatPhoto(image, strokes: strokes, maxSide: chatPhotoMaxSide);
  try {
    final rgba = (await out.toByteData())!.buffer.asUint8List();
    return (await compute(_jpeg, (rgba, out.width, out.height)), out.width, out.height);
  } finally {
    out.dispose();
  }
}

Uint8List _jpeg((Uint8List, int, int) p) {
  final (rgba, width, height) = p;
  final image = img.Image.fromBytes(width: width, height: height, bytes: rgba.buffer, numChannels: 4);
  return img.encodeJpg(image, quality: 85);
}

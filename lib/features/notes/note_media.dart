import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

// Pictures in notes and flashcards (picture blocks, picture cards, covers)
// are made small before they leave the phone: a JPEG at most [noteImageMaxSide]
// px on its long side and at most [noteImageMaxBytes]. The server checks the
// same again (internal/httpapi/own_note_image.go), so an old build's big
// upload still ends up small.

const noteImageMaxSide = 1600;
const noteImageMaxBytes = 450 * 1024;

/// Sides tried, then qualities at each, until the picture fits.
const _sides = [noteImageMaxSide, 1280, 1024, 800];
const _qualities = [82, 72, 62, 52];

class NoteImageException implements Exception {
  const NoteImageException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// [bytes] (jpg, png, webp, gif, bmp) as a JPEG that fits the limits; runs
/// off the UI thread where the platform allows.
Future<Uint8List> prepareNoteImage(Uint8List bytes) async {
  final out = await compute(shrinkNoteImage, bytes);
  if (out == null) throw const NoteImageException('این عکس باز نشد. یه عکس jpg یا png امتحان کن.');
  return out;
}

/// The work behind [prepareNoteImage]; null when [bytes] isn't a picture.
Uint8List? shrinkNoteImage(Uint8List bytes) {
  img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } catch (_) {
    return null; // a broken or unknown file
  }
  if (decoded == null) return null;
  // Phone photos say «turn me» in their metadata; JPEG re-encoding drops it.
  var src = img.bakeOrientation(decoded);
  // JPEG has no transparency: see-through parts become white, not black.
  if (src.hasAlpha) {
    final white = img.Image(width: src.width, height: src.height, numChannels: 3)..clear(img.ColorRgb8(255, 255, 255));
    src = img.compositeImage(white, src);
  }
  Uint8List? smallest;
  for (final side in _sides) {
    final long = src.width > src.height ? src.width : src.height;
    final sized = long <= side
        ? src
        : src.width >= src.height
            ? img.copyResize(src, width: side, interpolation: img.Interpolation.average)
            : img.copyResize(src, height: side, interpolation: img.Interpolation.average);
    for (final q in _qualities) {
      final out = img.encodeJpg(sized, quality: q);
      if (out.length <= noteImageMaxBytes) return out;
      if (smallest == null || out.length < smallest.length) smallest = out;
    }
  }
  return smallest; // 800 px at quality 52 is always far under the limit
}

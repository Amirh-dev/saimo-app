import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:simo_learn/features/notes/note_media.dart';

/// Pictures for notes and cards leave the phone as a small JPEG.
void main() {
  test('a big noisy photo comes out a JPEG within the limits', () {
    final r = Random(1);
    final photo = img.Image(width: 3000, height: 2000);
    for (final p in photo) {
      p.setRgb(r.nextInt(256), r.nextInt(256), r.nextInt(256));
    }
    final out = shrinkNoteImage(img.encodePng(photo, level: 1))!;
    expect(out.length, lessThanOrEqualTo(noteImageMaxBytes));
    final back = img.decodeJpg(out)!;
    expect(max(back.width, back.height), lessThanOrEqualTo(noteImageMaxSide));
    expect(back.width / back.height, closeTo(1.5, 0.01));
  });

  test('a small picture keeps its size; see-through parts turn white', () {
    final clear = img.Image(width: 300, height: 200, numChannels: 4); // all transparent
    final out = shrinkNoteImage(img.encodePng(clear))!;
    final back = img.decodeJpg(out)!;
    expect((back.width, back.height), (300, 200));
    expect(back.getPixel(5, 5).r, greaterThan(240));
  });

  test('not a picture: null', () {
    expect(shrinkNoteImage(Uint8List.fromList([1, 2, 3, 4])), isNull);
  });
}

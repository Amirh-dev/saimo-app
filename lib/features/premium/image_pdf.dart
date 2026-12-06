import 'dart:convert';
import 'dart:typed_data';

/// A one-page PDF showing a JPEG over the whole page. [widthPt] and
/// [heightPt] are the page size in points (A4 is 595 × 842).
Uint8List imagePdf(Uint8List jpeg, {required int pixelWidth, required int pixelHeight, double widthPt = 595.28, double heightPt = 841.89}) {
  final out = BytesBuilder();
  final offsets = <int>[];
  void text(String s) => out.add(latin1.encode(s));
  void object(int n, String body, {Uint8List? stream, String? streamDict}) {
    offsets.add(out.length);
    if (stream == null) {
      text('$n 0 obj\n$body\nendobj\n');
    } else {
      text('$n 0 obj\n$streamDict\nstream\n');
      out.add(stream);
      text('\nendstream\nendobj\n');
    }
  }

  String n(double v) => v.toStringAsFixed(2);
  text('%PDF-1.4\n%\xE2\xE3\xCF\xD3\n');
  object(1, '<< /Type /Catalog /Pages 2 0 R >>');
  object(2, '<< /Type /Pages /Kids [3 0 R] /Count 1 >>');
  object(3,
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${n(widthPt)} ${n(heightPt)}] /Resources << /XObject << /Im0 4 0 R >> >> /Contents 5 0 R >>');
  object(4, '', stream: jpeg,
      streamDict: '<< /Type /XObject /Subtype /Image /Width $pixelWidth /Height $pixelHeight /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length ${jpeg.length} >>');
  final content = latin1.encode('q ${n(widthPt)} 0 0 ${n(heightPt)} 0 0 cm /Im0 Do Q');
  object(5, '', stream: content, streamDict: '<< /Length ${content.length} >>');
  final xref = out.length;
  text('xref\n0 ${offsets.length + 1}\n0000000000 65535 f \n');
  for (final o in offsets) {
    text('${o.toString().padLeft(10, '0')} 00000 n \n');
  }
  text('trailer\n<< /Size ${offsets.length + 1} /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n');
  return out.toBytes();
}

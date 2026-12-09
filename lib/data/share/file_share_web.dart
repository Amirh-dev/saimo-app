import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Downloads the file in the browser.
Future<bool> shareFile(Uint8List bytes, {required String name, required String mime, String? title}) async {
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: mime));
  final url = web.URL.createObjectURL(blob);
  final a = web.HTMLAnchorElement()
    ..href = url
    ..download = name;
  web.document.body?.append(a);
  a.click();
  a.remove();
  Future<void>.delayed(const Duration(seconds: 30), () => web.URL.revokeObjectURL(url));
  return true;
}

/// How [downloadFile] ended.
enum FileSaved { downloads, shared, failed }

/// The browser's download.
Future<FileSaved> downloadFile(Uint8List bytes, {required String name, required String mime, String? title}) async =>
    await shareFile(bytes, name: name, mime: mime, title: title) ? FileSaved.downloads : FileSaved.failed;

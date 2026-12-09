import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

const _channel = MethodChannel('app.ravi.saimo/share');

/// Opens the phone's share sheet for a file made in the app. False where
/// sharing is not built (iOS, desktop).
/// How [downloadFile] ended.
enum FileSaved { downloads, shared, failed }

/// Saves a file into the phone's Downloads folder; phones older than
/// Android 10 get the share sheet instead.
Future<FileSaved> downloadFile(Uint8List bytes, {required String name, required String mime, String? title}) async {
  if (!Platform.isAndroid) return FileSaved.failed;
  final file = await _temp(bytes, name);
  final saved = await _channel.invokeMethod<bool>('saveDownload', {'path': file.path, 'name': name, 'mime': mime}) ?? false;
  if (saved) return FileSaved.downloads;
  return await shareFile(bytes, name: name, mime: mime, title: title) ? FileSaved.shared : FileSaved.failed;
}

Future<File> _temp(Uint8List bytes, String name) async {
  final dir = Directory('${(await getTemporaryDirectory()).path}/shared');
  await dir.create(recursive: true);
  final file = File('${dir.path}/$name');
  await file.writeAsBytes(bytes, flush: true);
  return file;
}

Future<bool> shareFile(Uint8List bytes, {required String name, required String mime, String? title}) async {
  if (!Platform.isAndroid) return false;
  final file = await _temp(bytes, name);
  return await _channel.invokeMethod<bool>('shareFile', {'path': file.path, 'mime': mime, 'title': title ?? name}) ?? false;
}

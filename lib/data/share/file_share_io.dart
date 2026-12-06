import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

const _channel = MethodChannel('app.ravi.saimo/share');

/// Opens the phone's share sheet for a file made in the app. False where
/// sharing is not built (iOS, desktop).
Future<bool> shareFile(Uint8List bytes, {required String name, required String mime, String? title}) async {
  if (!Platform.isAndroid) return false;
  final dir = Directory('${(await getTemporaryDirectory()).path}/shared');
  await dir.create(recursive: true);
  final file = File('${dir.path}/$name');
  await file.writeAsBytes(bytes, flush: true);
  return await _channel.invokeMethod<bool>('shareFile', {'path': file.path, 'mime': mime, 'title': title ?? name}) ?? false;
}

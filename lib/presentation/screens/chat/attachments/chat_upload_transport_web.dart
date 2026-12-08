import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

import 'chat_media_api.dart' show ChatUploadException;

/// True here: the browser's http client reads the whole body before it
/// sends, so its progress would jump to the end at once.
const bool browserUploads = true;

/// Not used in the browser (uploads go through [browserUpload]).
http.Client uploadClient() => http.Client();

/// Posts [body] with XMLHttpRequest and reports the bytes that have left.
Future<http.Response> browserUpload({
  required Uri url,
  required Map<String, String> headers,
  required Uint8List body,
  required void Function(int sent) onSent,
  required void Function(void Function() abort) onAbortable,
}) {
  final done = Completer<http.Response>();
  final xhr = web.XMLHttpRequest()..open('POST', url.toString());
  headers.forEach((name, value) {
    if (name.toLowerCase() != 'content-length') xhr.setRequestHeader(name, value);
  });
  xhr.upload.onprogress = ((web.ProgressEvent e) => onSent(e.loaded.toInt())).toJS;
  xhr.onload = ((web.Event _) {
    if (done.isCompleted) return;
    done.complete(http.Response.bytes(utf8.encode(xhr.responseText), xhr.status));
  }).toJS;
  void fail(web.Event _) {
    if (done.isCompleted) return;
    done.completeError(const ChatUploadException('اتصال قطع شد. دوباره امتحان کن.'));
  }

  xhr.onerror = fail.toJS;
  xhr.onabort = fail.toJS;
  xhr.ontimeout = fail.toJS;
  onAbortable(() => xhr.abort());
  xhr.send(body.toJS);
  return done.future;
}

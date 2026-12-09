import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// False here: uploads use the app's http client, which reports real
/// progress.
const bool browserUploads = false;

Future<http.Response> browserUpload({
  required Uri url,
  required Map<String, String> headers,
  required Uint8List body,
  required void Function(int sent) onSent,
  required Future<void> abortTrigger,
}) =>
    throw UnsupportedError('Only in the browser');

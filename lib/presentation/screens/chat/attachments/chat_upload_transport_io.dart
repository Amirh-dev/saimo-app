import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// False here: uploads use the http client, which reports real progress.
const bool browserUploads = false;

/// The connection for uploads. Its send buffer is kept small: the phone
/// otherwise holds about a megabyte it has not sent yet, and the progress
/// ring runs that far ahead of the server.
http.Client uploadClient() => IOClient(HttpClient()..connectionFactory = _connect);

Future<ConnectionTask<Socket>> _connect(Uri url, String? proxyHost, int? proxyPort) async {
  final task = await Socket.startConnect(proxyHost ?? url.host, proxyPort ?? url.port);
  Future<Socket> ready() async {
    final socket = await task.socket;
    try {
      socket.setRawOption(RawSocketOption.fromInt(
        RawSocketOption.levelSocket,
        Platform.isLinux || Platform.isAndroid ? 7 : 0x1001, // SO_SNDBUF
        64 * 1024,
      ));
    } catch (_) {
      // Not offered here: progress just runs a little ahead.
    }
    // The client expects the factory to do TLS itself for https.
    if (url.scheme == 'https' && proxyHost == null) return SecureSocket.secure(socket, host: url.host);
    return socket;
  }

  return ConnectionTask.fromSocket(ready(), task.cancel);
}

Future<http.Response> browserUpload({
  required Uri url,
  required Map<String, String> headers,
  required Uint8List body,
  required void Function(int sent) onSent,
  required void Function(void Function() abort) onAbortable,
}) =>
    throw UnsupportedError('Only in the browser');

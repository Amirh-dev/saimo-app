import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

http.Client platformHttpClient() => IOClient(HttpClient()
  // A little longer than the default 15 s, so a voice note after a short
  // pause still finds the connection open.
  ..idleTimeout = const Duration(seconds: 30)
  ..connectionFactory = _connect);

/// The send buffer is set so upload progress follows the bytes that really
/// left: the system would otherwise take megabytes at once and the ring
/// would fill long before the file is sent. It also limits speed to about
/// buffer / round trip; 256 KB (512 KB on Android, which doubles it) stays
/// above usual mobile upload speeds even at 300 ms, and runs ahead of the
/// file by at most about half a megabyte.
Future<ConnectionTask<Socket>> _connect(Uri url, String? proxyHost, int? proxyPort) async {
  final task = await Socket.startConnect(proxyHost ?? url.host, proxyPort ?? url.port);
  Future<Socket> ready() async {
    final socket = await task.socket;
    try {
      socket.setRawOption(RawSocketOption.fromInt(
        RawSocketOption.levelSocket,
        Platform.isLinux || Platform.isAndroid ? 7 : 0x1001, // SO_SNDBUF
        256 * 1024,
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

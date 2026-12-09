import 'package:http/http.dart' as http;

import 'app_http_client_io.dart' if (dart.library.js_interop) 'app_http_client_web.dart';

/// One connection pool for the whole app: API calls, chat uploads and chat
/// files reuse an open connection instead of a new TCP and TLS handshake
/// each time.
final http.Client appHttpClient = _Shared(platformHttpClient());

/// Whoever is handed the shared client may close it; it stays open.
class _Shared extends http.BaseClient {
  _Shared(this._inner);

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) => _inner.send(request);

  @override
  void close() {}
}

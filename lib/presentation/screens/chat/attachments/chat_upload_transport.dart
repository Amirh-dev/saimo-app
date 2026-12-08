// In the browser an upload goes through XMLHttpRequest, the only way to hear
// how much of it has left; elsewhere through the http client.
export 'chat_upload_transport_io.dart' if (dart.library.js_interop) 'chat_upload_transport_web.dart';

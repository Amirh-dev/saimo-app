import 'package:http/http.dart' as http;

/// The browser keeps its own connections.
http.Client platformHttpClient() => http.Client();

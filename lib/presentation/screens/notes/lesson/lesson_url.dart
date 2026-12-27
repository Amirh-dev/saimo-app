import 'package:simo_learn/utils/theme_color.dart';

/// [url] as the reader opens it: in dark mode with `#night`, which the note
/// kit (kit-base.js) turns into its night look. A fragment never reaches the
/// server, so signed links and caches stay the same, and an older kit ignores
/// it and stays light.
String lessonUrl(String url) => ThemeColor.isDark ? '${url.split('#').first}#night' : url;

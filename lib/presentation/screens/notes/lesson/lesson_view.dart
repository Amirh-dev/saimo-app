import 'package:flutter/widgets.dart';

import 'lesson_view_io.dart' if (dart.library.js_interop) 'lesson_view_web.dart' as impl;

/// Sends calls into the lesson page (the kit's `SaimoNote` object).
class LessonViewController {
  void Function(String call, List<Object?> args)? _send;

  /// Marks a card or question as in (or out of) the box on the page.
  void setAdded(String kind, String key, bool on) => _send?.call('setAdded', [kind, key, on]);
}

/// A lesson page from the notes API, sandboxed: a WebView on phones, an
/// iframe on the web. The page reports events (card added to the box, an answer, a report)
/// as JSON maps through [onMessage].
class LessonView extends StatelessWidget {
  const LessonView({super.key, required this.url, required this.onMessage, required this.controller, this.onLoaded});

  final String url;
  final void Function(Map<String, dynamic> message) onMessage;
  final LessonViewController controller;
  final VoidCallback? onLoaded;

  @override
  Widget build(BuildContext context) => impl.buildLessonView(
        url: url,
        onMessage: onMessage,
        bind: (send) => controller._send = send,
        onLoaded: onLoaded,
      );
}

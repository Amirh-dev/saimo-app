import 'dart:convert';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:simo_learn/presentation/screens/notes/lesson/lesson_url.dart';
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

int _views = 0;

Widget buildLessonView({
  required String url,
  required void Function(Map<String, dynamic>) onMessage,
  required void Function(void Function(String, List<Object?>)) bind,
  VoidCallback? onLoaded,
}) =>
    _LessonFrame(key: ValueKey(url), url: url, onMessage: onMessage, bind: bind, onLoaded: onLoaded);

class _LessonFrame extends StatefulWidget {
  const _LessonFrame({super.key, required this.url, required this.onMessage, required this.bind, this.onLoaded});

  final String url;
  final void Function(Map<String, dynamic>) onMessage;
  final void Function(void Function(String, List<Object?>)) bind;
  final VoidCallback? onLoaded;

  @override
  State<_LessonFrame> createState() => _LessonFrameState();
}

class _LessonFrameState extends State<_LessonFrame> {
  late final String _viewType = 'saimo-lesson-${_views++}';
  late final web.HTMLIFrameElement _frame;
  JSFunction? _listener;

  @override
  void initState() {
    super.initState();
    _frame = web.HTMLIFrameElement()
      ..src = lessonUrl(widget.url)
      ..style.border = '0'
      ..style.width = '100%'
      ..style.height = '100%'
      ..setAttribute('sandbox', 'allow-scripts');
    _frame.onload = ((web.Event _) => widget.onLoaded?.call()).toJS;
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) => _frame);
    _listener = ((web.MessageEvent event) {
      // Only this frame's page; the sandbox gives it an opaque origin.
      final source = event.source;
      final frame = _frame.contentWindow;
      if (source == null || frame == null || !source.strictEquals(frame).toDart) return;
      final data = event.data.dartify();
      if (data is Map && data['saimoNote'] is Map) {
        widget.onMessage(jsonDecode(jsonEncode(data['saimoNote'])) as Map<String, dynamic>);
      }
    }).toJS;
    web.window.addEventListener('message', _listener);
    widget.bind((call, args) {
      _frame.contentWindow?.postMessage({'saimoCall': call, 'args': args}.jsify(), '*'.toJS);
    });
  }

  @override
  void dispose() {
    if (_listener != null) web.window.removeEventListener('message', _listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HtmlElementView(viewType: _viewType);
}

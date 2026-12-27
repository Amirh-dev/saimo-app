import 'dart:convert';

import 'package:simo_learn/presentation/screens/notes/lesson/lesson_url.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:simo_learn/utils/colors.dart';

Widget buildLessonView({
  required String url,
  required void Function(Map<String, dynamic>) onMessage,
  required void Function(void Function(String, List<Object?>)) bind,
  VoidCallback? onLoaded,
}) =>
    _LessonWebView(key: ValueKey(url), url: url, onMessage: onMessage, bind: bind, onLoaded: onLoaded);

class _LessonWebView extends StatefulWidget {
  const _LessonWebView({super.key, required this.url, required this.onMessage, required this.bind, this.onLoaded});

  final String url;
  final void Function(Map<String, dynamic>) onMessage;
  final void Function(void Function(String, List<Object?>)) bind;
  final VoidCallback? onLoaded;

  @override
  State<_LessonWebView> createState() => _LessonWebViewState();
}

class _LessonWebViewState extends State<_LessonWebView> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    final page = Uri.parse(lessonUrl(widget.url));
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const ThemeColor(0xFFFFFDF8, 0xFF141826))
      ..addJavaScriptChannel('SaimoBridge', onMessageReceived: (message) {
        try {
          final data = jsonDecode(message.message);
          if (data is Map<String, dynamic>) widget.onMessage(data);
        } catch (error) {
          debugPrint('Lesson bridge message ignored: $error');
        }
      })
      ..setNavigationDelegate(NavigationDelegate(
        // The page itself only; lessons never navigate anywhere else.
        onNavigationRequest: (request) {
          final target = Uri.tryParse(request.url);
          final same = target != null && target.host == page.host && target.path == page.path;
          return same ? NavigationDecision.navigate : NavigationDecision.prevent;
        },
        onPageFinished: (_) => widget.onLoaded?.call(),
      ))
      ..loadRequest(page);
    widget.bind((call, args) {
      final js = 'window.SaimoNote && window.SaimoNote.$call && window.SaimoNote.$call(${args.map(jsonEncode).join(',')});';
      _controller.runJavaScript(js);
    });
  }

  @override
  Widget build(BuildContext context) => WebViewWidget(controller: _controller);
}

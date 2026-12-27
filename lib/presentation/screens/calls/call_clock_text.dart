import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simo_learn/features/calls/voice_call.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';

/// How long the call has been on, counting up.
class CallClockText extends StatefulWidget {
  const CallClockText({super.key, required this.since, required this.color, required this.fontSize});

  final DateTime since;
  final Color color;
  final double fontSize;

  @override
  State<CallClockText> createState() => _CallClockTextState();
}

class _CallClockTextState extends State<CallClockText> {
  late final Timer _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ReText(
        callClock(DateTime.now().difference(widget.since)),
        fontSize: widget.fontSize,
        fontWeight: FontWeight.w700,
        color: widget.color,
        textDirection: TextDirection.ltr,
      );
}

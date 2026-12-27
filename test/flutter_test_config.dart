import 'dart:async';
import 'dart:io';

import 'package:simo_learn/utils/theme_color.dart';

/// DARK=1 runs any test, and its screenshots, in the dark theme.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  ThemeColor.isDark = Platform.environment['DARK'] == '1';
  await testMain();
}

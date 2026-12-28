import 'package:flutter/material.dart';
import 'package:simo_learn/presentation/widgets/_widgets.dart';
import 'package:url_launcher/url_launcher.dart';

/// The lessons about each part of the app, on the public site.
const String kLearnUrl = 'https://saimo.app/learn';

/// Opens the lessons over the app on phones, so back returns to it, and in a
/// new tab on the web.
Future<void> openLearn(BuildContext context) async {
  var opened = false;
  try {
    opened = await launchUrl(
      Uri.parse(kLearnUrl),
      mode: LaunchMode.inAppBrowserView,
    );
  } catch (_) {
    opened = false;
  }
  if (!opened && context.mounted) {
    showReToast(context, 'باز کردن آموزش ممکن نشد', ReToastType.error);
  }
}

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

const _focus = MethodChannel('app.ravi.saimo/focus');

/// Creates [channel] unless the phone already has it. Creating it again would
/// take back what focus mode set on it: while Saimo keeps the phone on Do Not
/// Disturb, its own notifications still sound (FocusSession.letOwnThrough).
Future<void> createChannelOnce(
  AndroidFlutterLocalNotificationsPlugin? android,
  AndroidNotificationChannel channel,
) async {
  if (android == null) return;
  final existing = await android.getNotificationChannels();
  if (existing?.any((c) => c.id == channel.id) ?? false) return;
  await android.createNotificationChannel(channel);
  try {
    await _focus.invokeMethod<void>('channelCreated');
  } catch (_) {
    // No activity (a background push): the next session lets it through.
  }
}

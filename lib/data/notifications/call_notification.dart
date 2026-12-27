import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'notification_channels.dart';

/// The counselor is calling: `callID`, `counselorName` and `ringsUntil`.
const String kPushTypeIncomingCall = 'INCOMING_CALL';

/// The call was answered elsewhere, refused, cancelled or missed.
const String kPushTypeCallStoppedRinging = 'CALL_STOPPED_RINGING';

const String kCallActionAnswer = 'answer_call';
const String kCallActionRefuse = 'refuse_call';

const String _channelId = 'incoming_call_channel';
const String _channelName = 'تماس مشاور';
const String _channelDescription = 'زنگ خوردن گوشی وقتی مشاورت زنگ می‌زنه';

/// `res/raw/incoming_call.m4a`, the same tune the app plays while open.
const _sound = RawResourceAndroidNotificationSound('incoming_call');

/// One call at a time, so one fixed id. Negative: task alarms use
/// non-negative ids.
const int _notificationId = -7302;

/// FLAG_INSISTENT: the ringtone repeats until the notification is gone.
const int _flagInsistent = 4;

final Int64List _vibration = Int64List.fromList([0, 700, 1300]);

bool isCallPush(Map<String, dynamic> data) =>
    data['type'] == kPushTypeIncomingCall || data['type'] == kPushTypeCallStoppedRinging;

/// Made at the app's start with the others: focus mode only lets a call ring
/// through Do Not Disturb when its channel is already there.
Future<void> createCallChannel(AndroidFlutterLocalNotificationsPlugin? android) => createChannelOnce(
      android,
      AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: _channelDescription,
        importance: Importance.max,
        sound: _sound,
        audioAttributesUsage: AudioAttributesUsage.notificationRingtone,
        vibrationPattern: _vibration,
      ),
    );

/// Rings, or stops ringing, for a call push while the app is not open. It
/// shows over the lock screen like a phone call.
Future<void> showCallPush(FlutterLocalNotificationsPlugin plugin, Map<String, dynamic> data) async {
  if (data['type'] != kPushTypeIncomingCall) return stopCallNotification(plugin);
  final until = DateTime.tryParse(data['ringsUntil']?.toString() ?? '');
  final left = until?.difference(DateTime.now()) ?? Duration.zero;
  if (left <= Duration.zero) return;

  await createCallChannel(plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>());
  final name = data['counselorName']?.toString().trim() ?? '';
  await plugin.show(
    _notificationId,
    name.isEmpty ? 'مشاور' : name,
    'داره بهت زنگ می‌زنه…',
    NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.call,
        visibility: NotificationVisibility.public,
        fullScreenIntent: true,
        sound: _sound,
        audioAttributesUsage: AudioAttributesUsage.notificationRingtone,
        vibrationPattern: _vibration,
        additionalFlags: Int32List.fromList([_flagInsistent]),
        // The push and the live connection may both bring the same call.
        onlyAlertOnce: true,
        ongoing: true,
        autoCancel: false,
        timeoutAfter: left.inMilliseconds,
        icon: '@drawable/ic_stat_notification',
        actions: const [
          AndroidNotificationAction(kCallActionAnswer, 'جواب دادن', showsUserInterface: true),
          AndroidNotificationAction(kCallActionRefuse, 'رد کردن', showsUserInterface: true),
        ],
      ),
    ),
    payload: jsonEncode(data),
  );
}

Future<void> stopCallNotification(FlutterLocalNotificationsPlugin plugin) => plugin.cancel(_notificationId);

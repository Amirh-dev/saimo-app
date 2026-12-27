import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:simo_learn/data/notifications/active_chat_tracker.dart';
import 'package:simo_learn/data/notifications/call_notification.dart';
import 'package:simo_learn/data/notifications/notification_service.dart';
import 'package:vibration/vibration.dart';

import 'voice_call.dart';

/// Rings while a call comes in.
abstract class CallRinger {
  /// Called again when the app comes to the front while it still rings.
  void start(VoiceCall call);
  void stop();
}

/// The app rings by itself while it is open, and with a notification while it
/// is in the background; never both.
class PhoneCallRinger implements CallRinger {
  AudioPlayer? _player;

  @override
  void start(VoiceCall call) {
    if (_player != null) return;
    if (!kIsWeb && !ActiveChatTracker.instance.appInForeground) {
      unawaited(NotificationService.instance.showIncomingCall({
        'type': kPushTypeIncomingCall,
        'callID': call.id,
        'counselorName': call.counselorName,
        'ringsUntil': call.ringsUntil.toUtc().toIso8601String(),
      }));
      return;
    }
    final player = _player = AudioPlayer();
    unawaited(_play(player));
    if (kIsWeb) return;
    unawaited(NotificationService.instance.clearIncomingCall());
    unawaited(Vibration.vibrate(pattern: const [0, 700, 1300], repeat: 0));
  }

  Future<void> _play(AudioPlayer player) async {
    try {
      // As a ringtone it follows the phone's ring volume and silent mode.
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        await player.setAndroidAudioAttributes(const AndroidAudioAttributes(
          contentType: AndroidAudioContentType.sonification,
          usage: AndroidAudioUsage.notificationRingtone,
        ));
      }
      await player.setAsset('assets/sounds/incoming_call.m4a');
      await player.setLoopMode(LoopMode.one);
      await player.play();
    } catch (error) {
      // Stopped while loading, or a browser that wants a tap before sound.
      debugPrint('Ringtone failed: $error');
    }
  }

  @override
  void stop() {
    if (!kIsWeb) unawaited(NotificationService.instance.clearIncomingCall());
    final player = _player;
    if (player == null) return;
    _player = null;
    unawaited(player.dispose());
    if (!kIsWeb) unawaited(Vibration.cancel());
  }
}

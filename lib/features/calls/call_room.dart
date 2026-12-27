import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:livekit_client/livekit_client.dart';

/// The sound connection of a call, behind an interface so tests can run
/// without one. It notifies when anything it shows has changed.
abstract class CallRoom extends ChangeNotifier {
  /// The connection is gone and will not come back by itself.
  VoidCallback? onLost;

  /// Asks for the microphone, so a call is never answered without one.
  Future<void> openMicrophone();
  Future<void> connect(String url, String token);
  Future<void> setMuted(bool muted);
  Future<void> setSpeaker(bool on);
  Future<void> close();

  /// This phone's connection dropped and is being restored.
  bool get reconnecting;

  /// This phone's connection is too weak for clear sound.
  bool get weak;
  bool get muted;
  bool get peerHere;
  bool get peerSpeaking;
  bool get peerMuted;
}

/// Thrown when the microphone could not be opened.
class MicrophoneUnavailable implements Exception {
  const MicrophoneUnavailable();
}

/// A call over LiveKit, with the echo cancellation, noise suppression and
/// gain control of WebRTC.
class LiveKitCallRoom extends CallRoom {
  LiveKitCallRoom() {
    _room.addListener(notifyListeners);
    _events
      ..on<RoomDisconnectedEvent>((_) {
        if (!_closed) onLost?.call();
      })
      ..on<ParticipantConnectionQualityUpdatedEvent>((_) => notifyListeners());
  }

  static const _capture = AudioCaptureOptions(
    // Muting keeps the microphone open: a phone in the background may not be
    // allowed to open it again.
    stopAudioCaptureOnMute: false,
  );

  /// CallService.kt: without it Android takes the microphone away as soon as
  /// the student opens another app.
  static const _service = MethodChannel('app.ravi.saimo/call');

  final Room _room = Room(
    roomOptions: const RoomOptions(
      defaultAudioCaptureOptions: _capture,
      defaultAudioPublishOptions: AudioPublishOptions(encoding: AudioEncoding.presetMusic),
      defaultAudioOutputOptions: AudioOutputOptions(speakerOn: false),
    ),
  );
  late final EventsListener<RoomEvent> _events = _room.createListener();
  LocalAudioTrack? _microphone;
  bool _closed = false;

  @override
  Future<void> openMicrophone() async {
    try {
      _microphone = await LocalAudioTrack.create(_capture);
    } catch (error) {
      debugPrint('Microphone failed: $error');
      throw const MicrophoneUnavailable();
    }
  }

  @override
  Future<void> connect(String url, String token) async {
    await _keepAlive(true);
    await _room.connect(url, token);
    await _room.localParticipant?.publishAudioTrack(_microphone!);
    if (kIsWeb) await _room.startAudio();
  }

  @override
  Future<void> setMuted(bool muted) async {
    final microphone = _microphone;
    if (microphone == null) return;
    muted ? await microphone.mute(stopOnMute: false) : await microphone.unmute(stopOnMute: false);
  }

  @override
  Future<void> setSpeaker(bool on) => AudioManager.instance.setSpeakerOutputPreferred(on);

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    unawaited(_keepAlive(false));
    _room.removeListener(notifyListeners);
    await _microphone?.stop();
    await _room.disconnect();
    await _events.dispose();
    await _room.dispose();
  }

  Future<void> _keepAlive(bool on) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _service.invokeMethod<void>(on ? 'start' : 'stop');
    } catch (error) {
      debugPrint('Call service failed: $error');
    }
  }

  RemoteParticipant? get _peer => _room.remoteParticipants.values.firstOrNull;

  @override
  bool get reconnecting => _room.connectionState == ConnectionState.reconnecting;

  @override
  bool get weak => switch (_room.localParticipant?.connectionQuality) {
        ConnectionQuality.poor || ConnectionQuality.lost => true,
        _ => false,
      };

  @override
  bool get muted => _microphone?.muted ?? false;

  @override
  bool get peerHere => _peer != null;

  @override
  bool get peerSpeaking => _peer?.isSpeaking ?? false;

  @override
  bool get peerMuted => _peer?.audioTrackPublications.firstOrNull?.muted ?? false;
}

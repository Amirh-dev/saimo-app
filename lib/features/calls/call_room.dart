import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' show WebRTC;
import 'package:livekit_client/livekit_client.dart';

/// The sound connection of a call, behind an interface so tests can run
/// without one. It notifies when anything it shows has changed.
abstract class CallRoom extends ChangeNotifier {
  /// The room is gone and will not come back by itself.
  void Function(RoomLoss loss)? onLost;

  /// Asks for the microphone, so a call is never answered without one.
  Future<void> openMicrophone();

  /// Enters the room. After a loss it can be called again, with the same
  /// microphone: a phone in the background may not be allowed to open a new
  /// one.
  Future<void> connect(String url, String token);
  Future<void> setMuted(bool muted);
  Future<void> setSpeaker(bool on);
  Future<void> close();

  /// This phone's connection dropped and is being restored.
  bool get reconnecting;

  /// This phone's connection is too weak for clear sound.
  bool get weak;
  bool get muted;

  /// The other side is in the room and their connection is alive.
  bool get peerConnected;
  bool get peerSpeaking;
  bool get peerMuted;
}

enum RoomLoss {
  /// The connection failed; the call may well go on.
  dropped,

  /// The server closed it: the call ended, or it is on another device now.
  closed,
}

/// Thrown when the microphone could not be opened.
class MicrophoneUnavailable implements Exception {
  const MicrophoneUnavailable();
}

/// A call over LiveKit, with the echo cancellation, noise suppression and
/// gain control of WebRTC.
class LiveKitCallRoom extends CallRoom {
  static const _capture = AudioCaptureOptions(
    // Muting keeps the microphone open: a phone in the background may not be
    // allowed to open it again.
    stopAudioCaptureOnMute: false,
  );

  /// CallService.kt: without it Android takes the microphone away as soon as
  /// the student opens another app.
  static const _service = MethodChannel('app.ravi.saimo/call');

  Room? _room;
  LocalAudioTrack? _microphone;
  StreamSubscription<List<ConnectivityResult>>? _network;
  bool _offline = false;
  bool _speaker = false;
  bool _closed = false;

  @override
  Future<void> openMicrophone() async {
    try {
      await _useSoftwareEchoCancellation();
      _microphone = await LocalAudioTrack.create(_capture);
    } catch (error) {
      debugPrint('Microphone failed: $error');
      throw const MicrophoneUnavailable();
    }
  }

  /// Many phones have an echo canceller of their own, but it garbles the voices
  /// when both sides talk at once. This only counts before the first use of
  /// WebRTC; later calls do nothing.
  static Future<void> _useSoftwareEchoCancellation() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    await WebRTC.initialize(options: {'androidUseHardwareAudioProcessing': false});
  }

  @override
  Future<void> connect(String url, String token) async {
    await _keepAlive(true);
    // The phone knows at once that it is offline; the room only notices after
    // some silence.
    _network ??= Connectivity().onConnectivityChanged.listen((networks) {
      _offline = networks.contains(ConnectivityResult.none);
      notifyListeners();
    });
    await _leave();
    if (_closed) return;
    final room = _room = _newRoom();
    await room.connect(url, token);
    await room.localParticipant?.publishAudioTrack(_microphone!);
    if (kIsWeb) await room.startAudio();
  }

  Room _newRoom() {
    final room = Room(
      roomOptions: RoomOptions(
        defaultAudioCaptureOptions: _capture,
        defaultAudioPublishOptions: const AudioPublishOptions(encoding: AudioEncoding.presetMusic),
        defaultAudioOutputOptions: AudioOutputOptions(speakerOn: _speaker),
        stopLocalTrackOnUnpublish: false,
      ),
    );
    room
      ..addListener(notifyListeners)
      ..events.on<RoomDisconnectedEvent>((event) {
        if (room == _room && !_closed) onLost?.call(_lossFor(event.reason));
      })
      ..events.on<ParticipantConnectionQualityUpdatedEvent>((_) => notifyListeners());
    return room;
  }

  static RoomLoss _lossFor(DisconnectReason? reason) => switch (reason) {
        DisconnectReason.duplicateIdentity ||
        DisconnectReason.participantRemoved ||
        DisconnectReason.roomDeleted ||
        DisconnectReason.roomClosed =>
          RoomLoss.closed,
        _ => RoomLoss.dropped,
      };

  Future<void> _leave() async {
    final room = _room;
    _room = null;
    if (room == null) return;
    room.removeListener(notifyListeners);
    try {
      // Says goodbye to the server. On a dead room it would wait for an answer.
      if (room.connectionState != ConnectionState.disconnected) await room.disconnect();
    } catch (error) {
      debugPrint('Leaving the room failed: $error');
    }
    await room.dispose();
  }

  @override
  Future<void> setMuted(bool muted) async {
    final microphone = _microphone;
    if (microphone == null) return;
    muted ? await microphone.mute(stopOnMute: false) : await microphone.unmute(stopOnMute: false);
  }

  @override
  Future<void> setSpeaker(bool on) async {
    await AudioManager.instance.setSpeakerOutputPreferred(on);
    _speaker = on;
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    unawaited(_keepAlive(false));
    unawaited(_network?.cancel());
    await _microphone?.stop();
    await _leave();
  }

  Future<void> _keepAlive(bool on) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _service.invokeMethod<void>(on ? 'start' : 'stop');
    } catch (error) {
      debugPrint('Call service failed: $error');
    }
  }

  RemoteParticipant? get _peer => _room?.remoteParticipants.values.firstOrNull;

  @override
  bool get reconnecting => _offline || _room?.connectionState == ConnectionState.reconnecting;

  @override
  bool get weak => switch (_room?.localParticipant?.connectionQuality) {
        ConnectionQuality.poor || ConnectionQuality.lost => true,
        _ => false,
      };

  @override
  bool get muted => _microphone?.muted ?? false;

  @override
  bool get peerConnected => switch (_peer?.connectionQuality) {
        null || ConnectionQuality.lost => false,
        _ => true,
      };

  @override
  bool get peerSpeaking => _peer?.isSpeaking ?? false;

  @override
  bool get peerMuted => _peer?.audioTrackPublications.firstOrNull?.muted ?? false;
}

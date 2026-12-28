import 'dart:async';

import 'package:simo_learn/features/calls/call_ringer.dart';
import 'package:simo_learn/features/calls/call_room.dart';
import 'package:simo_learn/features/calls/calls_repository.dart';
import 'package:simo_learn/features/calls/voice_call.dart';

VoiceCall call(CallStatus status, {String id = 'c1', bool recorded = true, int ringsFor = 45}) => VoiceCall(
      id: id,
      status: status,
      counselorID: 'u1',
      counselorName: 'حامد رضایی',
      recorded: recorded,
      ringsUntil: DateTime.now().add(Duration(seconds: ringsFor)),
      answeredAt: status == CallStatus.active ? DateTime.now() : null,
    );

/// The server's side of calls.
class FakeCalls implements CallsRepository {
  VoiceCall? current;
  bool offline = false;
  Completer<void>? joinGate;
  final joined = <String>[];
  final ended = <String>[];

  @override
  Future<VoiceCall?> active() async => offline ? throw Exception('offline') : current;

  @override
  Future<CallSession> join(String callID) async {
    if (offline) throw Exception('offline');
    joined.add(callID);
    await joinGate?.future;
    return CallSession(call: call(CallStatus.active, id: callID), url: 'ws://test', token: 'token');
  }

  @override
  Future<void> end(String callID) async => ended.add(callID);
}

class FakeRinger implements CallRinger {
  bool ringing = false;
  int cuts = 0;

  @override
  void start(VoiceCall call) => ringing = true;

  @override
  void stop() => ringing = false;

  @override
  void playCut() => cuts++;
}

class FakeRoom extends CallRoom {
  FakeRoom({this.microphone = true});

  final bool microphone;
  /// How often it was entered.
  int entered = 0;
  bool offline = false;
  bool closed = false;

  /// Like a real microphone, muting takes a moment.
  Completer<void>? muteGate;

  @override
  bool muted = false;
  @override
  bool reconnecting = false;
  @override
  bool weak = false;
  @override
  bool peerConnected = true;
  @override
  bool peerSpeaking = false;
  @override
  bool peerMuted = false;

  @override
  Future<void> openMicrophone() async {
    if (!microphone) throw const MicrophoneUnavailable();
  }

  @override
  Future<void> connect(String url, String token) async {
    if (offline) throw Exception('offline');
    entered++;
  }

  /// Something about the room changed.
  void change(void Function() change) {
    change();
    notifyListeners();
  }

  @override
  Future<void> setMuted(bool muted) async {
    await muteGate?.future;
    this.muted = muted;
  }

  @override
  Future<void> setSpeaker(bool on) async {}

  @override
  Future<void> close() async => closed = true;
}

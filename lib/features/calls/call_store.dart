import 'dart:async';

import 'package:flutter/foundation.dart';

import 'call_ringer.dart';
import 'call_room.dart';
import 'calls_repository.dart';
import 'voice_call.dart';

enum CallStage {
  /// No call.
  idle,

  /// The counselor is calling.
  incoming,

  /// Answered; the microphone and the room are opening.
  connecting,
  talking,

  /// The connection was lost; the app comes back to the call by itself.
  returning,

  /// The call is on, but not on this device: after a restart, or answered on
  /// another one.
  away,

  /// Shown for a moment after the call.
  over,
}

/// The one voice call the app can be in. The server decides whether a call is
/// on; this follows what it says and holds the sound connection.
class CallStore extends ChangeNotifier {
  CallStore({CallRoom Function()? openRoom, CallRinger? ringer})
      : _openRoom = openRoom ?? LiveKitCallRoom.new,
        _ringer = ringer ?? PhoneCallRinger();

  static final CallStore instance = CallStore();

  static const _overFor = Duration(seconds: 3);

  /// The server ends an unanswered call within seconds of its deadline.
  static const _ringGrace = Duration(seconds: 8);

  /// Shorter gaps are not shown: a normal end also begins with the other side
  /// leaving the room.
  static const _cutAfter = Duration(seconds: 1);

  /// The server ends a call when one side stays away this long.
  static const _returnFor = Duration(minutes: 2);
  static const _returnEvery = Duration(seconds: 2);
  static const _joinTimeout = Duration(seconds: 15);

  final CallRoom Function() _openRoom;
  final CallRinger _ringer;
  CallsRepository? _repository;
  CallRoom? _room;
  Timer? _timer;
  Timer? _cutTimer;

  /// Goes up with every try to enter a room and every end, so a slow try can
  /// tell that it is no longer wanted.
  int _attempts = 0;

  /// The last call that ended here: news about it may still be on the way.
  VoiceCall? _ended;

  CallStage _stage = CallStage.idle;
  VoiceCall? _call;
  bool _expanded = false;
  bool _speaker = false;
  bool _waiting = false;
  String _message = '';

  CallStage get stage => _stage;
  VoiceCall? get call => _call;

  /// The call to show: the one that is on, or the one that just ended.
  VoiceCall? get shownCall => _call ?? (_stage == CallStage.over ? _ended : null);
  CallRoom? get room => _room;

  /// Whether the call covers the screen; otherwise it is an island.
  bool get expanded => _expanded;

  /// As the microphone itself says, so the screen can never claim otherwise.
  bool get muted => _room?.muted ?? false;
  bool get speaker => _speaker;

  /// The call was answered, but one of the two sides is not connected: not yet,
  /// or not any more.
  bool get waiting => _waiting;

  /// What went wrong, in words for the student.
  String get message => _message;

  bool get showsIsland => _stage != CallStage.idle && !_expanded;

  /// Whether there is a call to show with this counselor.
  bool isWith(String? counselorID) =>
      counselorID != null && _stage != CallStage.idle && shownCall?.counselorID == counselorID;

  void attach(CallsRepository repository) => _repository = repository;

  /// Asks the server for the call that is on: events are not kept for us
  /// while the app is closed or offline.
  Future<void> refresh() async {
    final repository = _repository;
    if (repository == null) return;
    final known = _call;
    final VoiceCall? active;
    try {
      active = await repository.active();
    } catch (error) {
      debugPrint('Call lookup failed: $error');
      return;
    }
    if (active != null) {
      follow(active);
    } else if (known != null && _call?.id == known.id) {
      _finish(CallStatus.ended);
    }
  }

  /// The app came to the front.
  void resumed() {
    final call = _call;
    if (_stage == CallStage.incoming && call != null && _message.isEmpty) _ringer.start(call);
    unawaited(refresh());
  }

  /// Takes in what the server says about a call.
  void follow(VoiceCall next) {
    if (next.id == _ended?.id) return;
    if (!next.status.isLive) {
      if (_call?.id == next.id) _finish(next.status);
      return;
    }
    final current = _call;
    if (current != null && current.id != next.id) {
      // Nobody is in two calls at once: the older one ended while this phone
      // was offline.
      if (!next.startedAfter(current)) return;
      _ended = current;
      _reset();
      _stage = CallStage.idle;
    }
    _call = next;
    // _enter and _return come back here once the room is open.
    if (_stage == CallStage.connecting || _stage == CallStage.returning) return notifyListeners();
    if (_room != null) {
      _stage = CallStage.talking;
    } else if (next.status == CallStatus.ringing) {
      _ring(next);
    } else {
      _ringer.stop();
      _timer?.cancel();
      _stage = CallStage.away;
      _expanded = false;
    }
    notifyListeners();
  }

  void _ring(VoiceCall call) {
    if (_stage == CallStage.incoming) return;
    _stage = CallStage.incoming;
    _expanded = true;
    _message = '';
    _ringer.start(call);
    _watchRinging(call);
  }

  /// In case the news that ends the ringing gets lost.
  void _watchRinging(VoiceCall call) {
    final left = call.ringsUntil.difference(DateTime.now());
    _startTimer((left.isNegative ? Duration.zero : left) + _ringGrace, refresh);
  }

  Future<void> answer() => _enter(from: CallStage.incoming);

  /// Takes the call into this device.
  Future<void> rejoin() => _enter(from: CallStage.away);

  Future<void> _enter({required CallStage from}) async {
    final call = _call;
    final repository = _repository;
    if (call == null || repository == null || _stage != from) return;
    final attempt = ++_attempts;
    bool cancelled() => attempt != _attempts;
    _ringer.stop();
    _timer?.cancel();
    _stage = CallStage.connecting;
    _waiting = true;
    _expanded = true;
    _speaker = false;
    _message = '';
    notifyListeners();

    final room = _openRoom();
    try {
      await room.openMicrophone();
      if (cancelled()) return unawaited(room.close());
      final session = await repository.join(call.id);
      if (cancelled()) return unawaited(room.close());
      await room.connect(session.url, session.token);
      if (cancelled()) return unawaited(room.close());
      _room = room
        ..onLost = _onRoomLost
        ..addListener(_onRoomChanged);
      _stage = CallStage.talking;
      follow(session.call);
      _onRoomChanged();
    } catch (error) {
      unawaited(room.close());
      if (cancelled()) return;
      debugPrint('Joining the call failed: $error');
      // The call may still be on: stay there, to try again.
      _stage = from;
      _waiting = false;
      _message = callErrorText(error);
      _expanded = from == CallStage.incoming;
      if (from == CallStage.incoming) _watchRinging(call);
      notifyListeners();
      unawaited(refresh());
    }
  }

  /// Refuses the ringing call, or hangs up.
  Future<void> end() async {
    final call = _call;
    final repository = _repository;
    if (call == null || repository == null) return;
    _finish(CallStatus.ended);
    try {
      await repository.end(call.id);
    } catch (error) {
      // The server ends it by itself once this side stays away.
      debugPrint('Ending the call failed: $error');
    }
  }

  Future<void> toggleMute() async {
    final room = _room;
    if (room == null) return;
    await room.setMuted(!room.muted);
    notifyListeners();
  }

  Future<void> toggleSpeaker() async {
    final room = _room;
    if (room == null) return;
    await room.setSpeaker(!_speaker);
    _speaker = !_speaker;
    notifyListeners();
  }

  /// The island was tapped.
  void open() {
    switch (_stage) {
      case CallStage.away:
        unawaited(rejoin());
      case CallStage.incoming || CallStage.connecting || CallStage.talking || CallStage.returning:
        _expanded = true;
        notifyListeners();
      case CallStage.idle || CallStage.over:
        break;
    }
  }

  /// Leaves the full screen for the island. False when there was nothing to
  /// leave, so the back button does its usual job.
  bool minimize() {
    if (!_expanded) return false;
    _expanded = false;
    notifyListeners();
    return true;
  }

  /// Signed out.
  void clear() {
    _reset();
    _repository = null;
    _stage = CallStage.idle;
    _message = '';
    notifyListeners();
  }

  void _onRoomChanged() {
    final room = _room;
    final connected = _stage == CallStage.talking && room != null && !room.reconnecting && room.peerConnected;
    if (connected) {
      _waiting = false;
      _cutTimer?.cancel();
      _cutTimer = null;
    } else if (!_waiting) {
      _cutTimer ??= Timer(_cutAfter, () {
        _cutTimer = null;
        _waiting = true;
        _ringer.playCut();
        notifyListeners();
      });
    }
    notifyListeners();
  }

  void _onRoomLost(RoomLoss loss) {
    // _return is already trying.
    if (_stage == CallStage.returning) return;
    if (_call == null) return _closeRoom();
    if (loss == RoomLoss.dropped) {
      _stage = CallStage.returning;
      _onRoomChanged();
      unawaited(_return());
      return;
    }
    _closeRoom();
    _stage = CallStage.away;
    _expanded = false;
    notifyListeners();
    // The room also closes when the call ends; then the server says so.
    unawaited(refresh());
  }

  /// Comes back to the call after a drop, again and again until it works or
  /// the call is over.
  Future<void> _return() async {
    final call = _call;
    final repository = _repository;
    final room = _room;
    if (call == null || repository == null || room == null) return;
    final attempt = ++_attempts;
    bool cancelled() => attempt != _attempts;
    _startTimer(_returnFor, () => _finish(CallStatus.ended));
    while (!cancelled()) {
      try {
        final session = await repository.join(call.id).timeout(_joinTimeout);
        if (cancelled()) return;
        await room.connect(session.url, session.token);
        if (cancelled()) return;
        _timer?.cancel();
        _stage = CallStage.talking;
        follow(session.call);
        return _onRoomChanged();
      } catch (error) {
        debugPrint('Returning to the call failed: $error');
        if (cancelled()) return;
        // Maybe it ended in the meantime.
        await refresh();
        await Future<void>.delayed(_returnEvery);
      }
    }
  }

  void _finish(CallStatus status) {
    final wasIncoming = _stage == CallStage.incoming;
    _ended = _call;
    _reset();
    _expanded = false;
    // Nothing to say about a call the student never entered.
    _stage = wasIncoming ? CallStage.idle : CallStage.over;
    _message = '';
    if (!wasIncoming) {
      _startTimer(_overFor, () {
        _stage = CallStage.idle;
        notifyListeners();
      });
    }
    notifyListeners();
  }

  void _reset() {
    _attempts++;
    _timer?.cancel();
    _ringer.stop();
    _closeRoom();
    _call = null;
  }

  void _closeRoom() {
    _waiting = false;
    _cutTimer?.cancel();
    _cutTimer = null;
    final room = _room;
    _room = null;
    if (room == null) return;
    room
      ..onLost = null
      ..removeListener(_onRoomChanged);
    unawaited(room.close());
  }

  void _startTimer(Duration after, VoidCallback run) {
    _timer?.cancel();
    _timer = Timer(after, run);
  }

  @override
  void dispose() {
    _reset();
    super.dispose();
  }
}

/// Why a call could not be entered, in words for the student.
String callErrorText(Object error) {
  if (error is MicrophoneUnavailable) return 'برای تماس، دسترسی میکروفون رو روشن کن';
  final text = error.toString();
  if (text.contains('is over') || text.contains('call not found')) return 'این تماس تموم شده';
  return 'وصل نشد، دوباره امتحان کن';
}

const _ownCutText = 'اینترنتت قطع شد، در حال اتصال…';

/// The state of the call for screen readers; everyone else sees it as icons
/// (call_peer.dart). Empty while all is well.
String callStatusText(CallStore store) {
  final room = store.room;
  switch (store.stage) {
    case CallStage.idle:
      return '';
    case CallStage.incoming:
      return store.message.isEmpty ? 'داره بهت زنگ می‌زنه…' : store.message;
    case CallStage.connecting:
      return 'در حال اتصال…';
    case CallStage.returning:
      return _ownCutText;
    case CallStage.away:
      return store.message.isEmpty ? 'برای برگشت به تماس بزن' : store.message;
    case CallStage.over:
      return 'تماس تموم شد';
    case CallStage.talking:
      if (room == null) return '';
      if (store.waiting) return room.reconnecting ? _ownCutText : 'مشاور قطع شد، در حال اتصال…';
      if (room.weak) return 'اینترنتت ضعیفه';
      return room.peerMuted ? 'میکروفون مشاور بسته‌ست' : '';
  }
}

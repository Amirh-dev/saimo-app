import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/calls/call_room.dart';
import 'package:simo_learn/features/calls/call_store.dart';
import 'package:simo_learn/features/calls/voice_call.dart';

import 'fake_calls.dart';

void main() {
  late FakeCalls calls;
  late FakeRinger ringer;
  late List<FakeRoom> rooms;
  late CallStore store;

  setUp(() {
    calls = FakeCalls();
    ringer = FakeRinger();
    rooms = [];
    store = CallStore(ringer: ringer, openRoom: () {
      final room = FakeRoom();
      rooms.add(room);
      return room;
    })
      ..attach(calls);
  });

  test('rings, is answered, then ended by the counselor', () async {
    store.follow(call(CallStatus.ringing));
    expect(store.stage, CallStage.incoming);
    expect(store.expanded, isTrue);
    expect(ringer.ringing, isTrue);

    calls.current = call(CallStatus.active);
    await store.answer();
    expect(store.stage, CallStage.talking);
    expect(ringer.ringing, isFalse);
    expect(rooms.single.entered, 1);

    store.follow(call(CallStatus.ended));
    expect(store.stage, CallStage.over);
    expect(rooms.single.closed, isTrue);
    // Late news about the same call does not bring it back.
    store.follow(call(CallStatus.active));
    expect(store.stage, CallStage.over);
  });

  test('a call that stops ringing leaves nothing behind', () {
    store.follow(call(CallStatus.ringing));
    store.follow(call(CallStatus.missed));
    expect(store.stage, CallStage.idle);
    expect(store.expanded, isFalse);
    expect(ringer.ringing, isFalse);
  });

  test('refusing tells the server', () async {
    store.follow(call(CallStatus.ringing));
    await store.end();
    expect(calls.ended, ['c1']);
    expect(store.stage, CallStage.idle);
  });

  test('without a microphone the call keeps waiting for an answer', () async {
    calls.current = call(CallStatus.ringing);
    store = CallStore(ringer: ringer, openRoom: () => FakeRoom(microphone: false))..attach(calls);
    store.follow(call(CallStatus.ringing));
    await store.answer();
    expect(store.stage, CallStage.incoming);
    expect(store.message, contains('میکروفون'));
    expect(calls.joined, isEmpty);
    store.clear();
  });

  test('hanging up while it connects closes the late room', () async {
    final gate = calls.joinGate = Completer<void>();
    store.follow(call(CallStatus.ringing));
    final answering = store.answer();
    await Future<void>.delayed(Duration.zero);
    expect(store.stage, CallStage.connecting);
    await store.end();
    gate.complete();
    await answering;
    expect(store.stage, CallStage.over);
    expect(rooms.single.entered, 0);
    expect(rooms.single.closed, isTrue);
  });

  test('after a restart the call waits as an island, and a tap returns to it', () async {
    calls.current = call(CallStatus.active);
    await store.refresh();
    expect(store.stage, CallStage.away);
    expect(store.showsIsland, isTrue);
    store.open();
    await Future<void>.delayed(Duration.zero);
    expect(store.stage, CallStage.talking);
  });

  test('a room the server closed is over, or goes on elsewhere', () async {
    calls.current = call(CallStatus.active);
    await store.refresh();
    await store.rejoin();
    rooms.single.onLost!(RoomLoss.closed);
    await Future<void>.delayed(Duration.zero);
    expect(store.stage, CallStage.away);

    await store.rejoin();
    calls.current = null;
    rooms.last.onLost!(RoomLoss.closed);
    await Future<void>.delayed(Duration.zero);
    expect(store.stage, CallStage.over);
  });

  testWidgets('comes back by itself after a drop, with the same microphone', (tester) async {
    calls.current = call(CallStatus.active);
    await store.refresh();
    await store.rejoin();
    final room = rooms.single;
    await store.toggleMute();
    store.minimize();

    room.offline = true;
    room.onLost!(RoomLoss.dropped);
    await tester.pump(const Duration(seconds: 10));
    expect(store.stage, CallStage.returning);
    expect(store.waiting, isTrue);
    expect(ringer.cuts, 1);

    room.offline = false;
    await tester.pump(const Duration(seconds: 3));
    expect(store.stage, CallStage.talking);
    expect(store.waiting, isFalse);
    expect(store.muted, isTrue);
    expect(store.expanded, isFalse);
    expect(rooms, [room]);
    expect(room.entered, 2);
    store.clear();
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a drop that lasts too long ends the call', (tester) async {
    calls.current = call(CallStatus.active);
    await store.refresh();
    await store.rejoin();
    calls.offline = true;
    rooms.single.onLost!(RoomLoss.dropped);
    for (var i = 0; i < 23; i++) {
      await tester.pump(const Duration(seconds: 5));
    }
    expect(store.stage, CallStage.returning);
    await tester.pump(const Duration(seconds: 6));
    expect(store.stage, CallStage.over);
    expect(rooms.single.closed, isTrue);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a call that ended during the drop does not come back', (tester) async {
    calls.current = call(CallStatus.active);
    await store.refresh();
    await store.rejoin();
    calls.current = null;
    rooms.single
      ..offline = true
      ..onLost!(RoomLoss.dropped);
    await tester.pump(const Duration(milliseconds: 100));
    expect(store.stage, CallStage.over);
    expect(rooms.single.closed, isTrue);
    store.clear();
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('waits for the counselor to come back, but not at a normal end', (tester) async {
    calls.current = call(CallStatus.active);
    await store.refresh();
    await store.rejoin();
    final room = rooms.single;

    room.change(() => room.peerConnected = false);
    await tester.pump(const Duration(milliseconds: 1200));
    expect(store.waiting, isTrue);
    expect(ringer.cuts, 1);
    room.change(() => room.peerConnected = true);
    expect(store.waiting, isFalse);

    // The counselor leaves the room just before the news that the call is over.
    room.change(() => room.peerConnected = false);
    await tester.pump(const Duration(milliseconds: 400));
    expect(store.waiting, isFalse);
    store.follow(call(CallStatus.ended));
    await tester.pump(const Duration(seconds: 5));
    expect(ringer.cuts, 1);
    expect(store.stage, CallStage.idle);
  });

  test('a quick second tap never shows muted while the microphone is open', () async {
    calls.current = call(CallStatus.active);
    await store.refresh();
    await store.rejoin();
    final gate = rooms.single.muteGate = Completer<void>();
    final taps = [store.toggleMute(), store.toggleMute()];
    gate.complete();
    await Future.wait(taps);
    expect(store.muted, rooms.single.muted);
  });

  test('a new call rings even when the end of the last one was never heard', () async {
    calls.current = call(CallStatus.active);
    await store.refresh();
    expect(store.stage, CallStage.away);
    calls.current = call(CallStatus.ringing, id: 'c2', ringsFor: 90);
    await store.refresh();
    expect(store.stage, CallStage.incoming);
    expect(store.call?.id, 'c2');
    expect(ringer.ringing, isTrue);
    // Late news about the first call changes nothing.
    store.follow(call(CallStatus.active));
    expect(store.call?.id, 'c2');
    store.clear();
  });

  test('back leaves the full screen once, then does its usual job', () async {
    calls.current = call(CallStatus.active);
    await store.refresh();
    await store.rejoin();
    expect(store.minimize(), isTrue);
    expect(store.stage, CallStage.talking);
    expect(store.minimize(), isFalse);
  });

  testWidgets('ringing ends by itself when the news of it is lost', (tester) async {
    store.follow(call(CallStatus.ringing));
    calls.current = null;
    await tester.pump(const Duration(seconds: 60));
    expect(store.stage, CallStage.idle);
    expect(ringer.ringing, isFalse);
  });

  test('the clock', () {
    expect(callClock(const Duration(seconds: -3)), '0:00');
    expect(callClock(const Duration(seconds: 65)), '1:05');
    expect(callClock(const Duration(hours: 1, minutes: 1, seconds: 5)), '1:01:05');
  });

  test('says why a call could not be entered', () {
    expect(callErrorText(const MicrophoneUnavailable()), contains('میکروفون'));
    expect(callErrorText(Exception('this call is over')), 'این تماس تموم شده');
  });
}

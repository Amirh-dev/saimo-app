import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:simo_learn/features/calls/call_store.dart';
import 'package:simo_learn/features/calls/voice_call.dart';
import 'package:simo_learn/presentation/screens/calls/call_clock_text.dart';
import 'package:simo_learn/presentation/screens/calls/call_host.dart';
import 'package:simo_learn/presentation/screens/calls/call_island.dart';
import 'package:simo_learn/presentation/screens/calls/call_layer.dart';
import 'package:simo_learn/presentation/screens/calls/call_peer.dart';

import 'fake_calls.dart';

Finder _key(String value) => find.byKey(ValueKey(value));

void main() {
  late FakeCalls calls;
  late FakeRoom room;
  late CallStore store;

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    calls = FakeCalls();
    room = FakeRoom();
    store = CallStore(ringer: FakeRinger(), openRoom: () => room)..attach(calls);
    addTearDown(store.dispose);
    await tester.pumpWidget(MaterialApp(
      builder: (_, child) => CallLayer(store: store, child: child!),
      home: const Scaffold(body: SafeArea(child: Align(alignment: Alignment.topLeft, child: Text('header')))),
    ));
  }

  // The clock ticks all through a call, so pumpAndSettle would never return.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('answer, leave for the island, mute there, come back, hang up', (tester) async {
    await pumpApp(tester);
    final headerTop = tester.getTopLeft(find.text('header')).dy;

    store.follow(call(CallStatus.ringing));
    await settle(tester);
    expect(find.text('حامد رضایی'), findsOneWidget);
    expect(find.textContaining('ضبط می‌شه'), findsOneWidget);
    expect(find.text('در حال ضبط'), findsNothing);

    await tester.tap(_key('call-answer'));
    await settle(tester);
    expect(_key('call-hang-up'), findsOneWidget);
    expect(find.textContaining('ضبط می‌شه'), findsNothing);
    expect(find.text('در حال ضبط'), findsOneWidget);

    expect(_key('peer-unmuted'), findsOneWidget);
    room.peerMuted = true;
    store.follow(call(CallStatus.active));
    await settle(tester);
    expect(_key('peer-muted'), findsOneWidget);

    await tester.tap(_key('call-minimize'));
    await settle(tester);
    expect(_key('call-screen'), findsNothing);
    // The app moves down, so the island covers none of its header.
    expect(tester.getTopLeft(find.text('header')).dy, greaterThanOrEqualTo(headerTop + CallIsland.height));

    await tester.tap(find.bySemanticsLabel('بستن میکروفون'));
    await settle(tester);
    expect(room.muted, isTrue);
    expect(_key('call-screen'), findsNothing);

    await tester.tap(find.text('حامد رضایی'));
    await settle(tester);
    expect(_key('call-screen'), findsOneWidget);

    await tester.tap(_key('call-hang-up'));
    await settle(tester);
    expect(calls.ended, ['c1']);
    expect(find.text('حامد رضایی'), findsOneWidget);
    expect(find.byIcon(IconsaxPlusBold.call_slash), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await settle(tester);
    expect(tester.getTopLeft(find.text('header')).dy, headerTop);
  });

  testWidgets('shows when one side is cut off, and when it is back', (tester) async {
    await pumpApp(tester);
    store.follow(call(CallStatus.ringing));
    await store.answer();
    await settle(tester);
    double photo() => tester
        .widget<AnimatedOpacity>(find.descendant(of: find.byType(CallPeerFade), matching: find.byType(AnimatedOpacity)))
        .opacity;
    expect(photo(), 1);
    expect(find.text('در حال اتصال'), findsNothing);

    room.change(() => room.peerConnected = false);
    await tester.pump(const Duration(milliseconds: 1100));
    await settle(tester);
    expect(find.text('در حال اتصال'), findsOneWidget);
    expect(find.byType(CallClockText), findsNothing);
    expect(_key('peer-cut'), findsOneWidget);
    expect(photo(), lessThan(1));

    store.minimize();
    await settle(tester);
    expect(find.text('در حال اتصال'), findsOneWidget);
    expect(_key('peer-cut'), findsOneWidget);

    room.change(() => room.peerConnected = true);
    await settle(tester);
    expect(find.text('در حال اتصال'), findsNothing);
    expect(find.byType(CallClockText), findsOneWidget);
    expect(_key('peer-unmuted'), findsOneWidget);
    store.clear();
    await settle(tester);
  });

  testWidgets('a call that is not recorded does not say it is', (tester) async {
    await pumpApp(tester);
    store.follow(call(CallStatus.ringing, recorded: false));
    await settle(tester);
    expect(find.textContaining('ضبط می‌شه'), findsNothing);
    store.clear();
    await settle(tester);
  });

  testWidgets('the island stays away while the page shows the call itself', (tester) async {
    final hosts = CallHosts();
    final navigator = GlobalKey<NavigatorState>();
    store = CallStore(ringer: FakeRinger(), openRoom: FakeRoom.new)..attach(FakeCalls());
    addTearDown(store.dispose);
    await tester.pumpWidget(MaterialApp(
      navigatorKey: navigator,
      navigatorObservers: [hosts],
      builder: (_, child) => CallLayer(store: store, hosts: hosts, child: child!),
      home: const Scaffold(body: Text('home')),
    ));
    store
      ..follow(call(CallStatus.ringing))
      ..minimize();
    await settle(tester);
    expect(find.byType(CallIsland), findsOneWidget);

    navigator.currentState!.push(MaterialPageRoute<void>(
      builder: (_) => Scaffold(body: CallHost(hosts: hosts, child: const Text('chat'))),
    ));
    await settle(tester);
    await settle(tester);
    expect(find.byType(CallIsland), findsNothing);

    // A sheet leaves the chat in view.
    showModalBottomSheet<void>(context: navigator.currentContext!, builder: (_) => const Text('sheet'));
    await settle(tester);
    expect(find.byType(CallIsland), findsNothing);

    // A page over it does not, even from the sheet.
    navigator.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('photo'))));
    await settle(tester);
    await settle(tester);
    expect(find.byType(CallIsland), findsOneWidget);

    navigator.currentState!.popUntil((route) => route.isFirst);
    await settle(tester);
    await settle(tester);
    expect(find.byType(CallIsland), findsOneWidget);
    store.clear();
    await settle(tester);
  });
}

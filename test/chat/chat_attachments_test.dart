import 'dart:async';
import 'dart:convert';
import 'package:ferry/ferry.dart';
// ignore: depend_on_referenced_packages
import 'package:gql_exec/gql_exec.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/data/auth/token_storage.dart';
import 'package:simo_learn/data/graphql/graphql_console_logger.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/chat_media_api.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:simo_learn/presentation/screens/chat/attachments/attachment_views.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/chat_composer.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/chat_format.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/chat_notices.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/chat_room_bars.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/photo_editor.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/voice_recorder.dart';
import 'package:simo_learn/presentation/screens/chat/chat_models.dart';
import 'package:simo_learn/utils/colors.dart';

Finder _key(String value) => find.byKey(ValueKey(value));

class _FakeCapture implements VoiceCapture {
  _FakeCapture({this.allowed = true, this.permission});

  final bool allowed;

  /// When set, the permission answer waits for it (a dialog is open).
  final Completer<bool>? permission;
  final _levels = StreamController<double>.broadcast();
  int started = 0;
  int cancelled = 0;

  @override
  String get fileName => 'voice.m4a';

  @override
  Future<bool> hasPermission() async {
    final waiting = permission;
    if (waiting != null && !waiting.isCompleted) return waiting.future;
    return allowed;
  }

  @override
  Future<void> start() async => started++;

  @override
  Stream<double> get levels => _levels.stream;

  void level(double v) => _levels.add(v);

  @override
  Future<(Uint8List, String?)?> stop() async => (Uint8List.fromList([1, 2, 3]), 'file:///voice.m4a');

  @override
  Future<void> cancel() async => cancelled++;
}

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.binding.setSurfaceSize(const Size(390, 800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: Align(alignment: Alignment.bottomCenter, child: child)),
      ),
    ),
  );
  await tester.pump();
}

ChatAttachment _attachment(ChatAttachmentKind kind, {bool expired = false, String? url = 'https://x/y'}) =>
    ChatAttachment(
      id: 'a1',
      kind: kind,
      fileName: kind == ChatAttachmentKind.file ? 'برنامه-هفته.pdf' : 'voice.m4a',
      mime: 'application/pdf',
      size: 1258291,
      url: expired ? null : url,
      durationMs: 42000,
      waveform: const [10, 50, 90, 30],
      width: 400,
      height: 300,
      expired: expired,
    );

void main() {
  uploadTests();
  group('VoiceRecorderController', () {
    test('sliding left far enough marks the recording for cancel', () async {
      final capture = _FakeCapture();
      final c = VoiceRecorderController(capture: () => capture);
      expect(await c.start(), isTrue);
      expect(c.stage, VoiceStage.recording);
      c.drag(dx: 60, dy: 0);
      expect(c.cancelProgress, closeTo(0.5, 0.001));
      c.drag(dx: 130, dy: 0);
      expect(c.cancelProgress, 1);
      await c.cancel();
      expect(c.stage, VoiceStage.idle);
      expect(capture.cancelled, 1);
      c.dispose();
    });

    test('sliding up locks it', () async {
      final c = VoiceRecorderController(capture: _FakeCapture.new);
      await c.start();
      c.drag(dx: 0, dy: 95);
      expect(c.stage, VoiceStage.locked);
      await c.cancel();
      c.dispose();
    });

    test('no microphone permission does not start', () async {
      final c = VoiceRecorderController(capture: () => _FakeCapture(allowed: false));
      expect(await c.start(), isFalse);
      expect(c.stage, VoiceStage.idle);
      c.dispose();
    });

    test('a clip shorter than a second is thrown away', () async {
      final c = VoiceRecorderController(capture: _FakeCapture.new);
      await c.start();
      expect(await c.finish(), isNull);
      expect(c.stage, VoiceStage.idle);
      c.dispose();
    });

    test('a longer clip comes back with its waveform', () async {
      final capture = _FakeCapture();
      final c = VoiceRecorderController(capture: () => capture);
      await c.start();
      for (final v in [0.1, 0.5, 0.9, 0.3]) {
        capture.level(v);
      }
      await Future<void>.delayed(const Duration(milliseconds: 1150));
      final clip = await c.finish();
      expect(clip, isNotNull);
      expect(clip!.bytes, [1, 2, 3]);
      expect(clip.duration, greaterThanOrEqualTo(const Duration(seconds: 1)));
      expect(clip.waveform, [10, 50, 90, 30]);
      c.dispose();
    });

    test('downsample averages into at most count bars', () {
      expect(VoiceRecorderController.downsample([0, 1, 0, 1], 2), [50, 50]);
      expect(VoiceRecorderController.downsample([0.2], 48), [20]);
      expect(VoiceRecorderController.downsample([], 48), isEmpty);
    });
  });

  group('ChatComposer', () {
    testWidgets('mic when empty, send once there is text; typing is throttled', (tester) async {
      final controller = TextEditingController();
      var typing = 0, sent = 0;
      await _pump(
        tester,
        ChatComposer(
          controller: controller,
          onSendText: () => sent++,
          onAttach: () {},
          onVoice: (_) {},
          onTyping: () => typing++,
          recorder: VoiceRecorderController(capture: _FakeCapture.new),
        ),
      );
      expect(_key('chat-mic'), findsOneWidget);
      expect(_key('chat-attachment-button'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'سلام');
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'سلام خوبی');
      await tester.pump();
      expect(typing, 1);
      expect(_key('chat-send'), findsOneWidget);
      await tester.tap(_key('chat-send'));
      expect(sent, 1);
    });

    testWidgets('mic and send sit on the right, + on the left', (tester) async {
      await _pump(
        tester,
        ChatComposer(
          controller: TextEditingController(),
          onSendText: () {},
          onAttach: () {},
          onVoice: (_) {},
          recorder: VoiceRecorderController(capture: _FakeCapture.new),
        ),
      );
      final mic = tester.getCenter(_key('chat-mic'));
      final plus = tester.getCenter(_key('chat-attachment-button'));
      expect(mic.dx, greaterThan(300));
      expect(plus.dx, lessThan(90));
    });

    testWidgets('hold shows recording, slide up locks, trash throws it away', (tester) async {
      final capture = _FakeCapture();
      final recorder = VoiceRecorderController(capture: () => capture);
      await _pump(
        tester,
        ChatComposer(
          controller: TextEditingController(),
          onSendText: () {},
          onAttach: () {},
          onVoice: (_) {},
          recorder: recorder,
        ),
      );
      final gesture = await tester.startGesture(tester.getCenter(_key('chat-mic')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(recorder.stage, VoiceStage.recording);
      expect(_key('voice-cancel-hint'), findsOneWidget);
      expect(_key('voice-clock'), findsOneWidget);
      expect(_key('voice-lock'), findsOneWidget);
      expect(_key('chat-attachment-button'), findsNothing);

      await gesture.moveBy(const Offset(0, -50));
      await gesture.moveBy(const Offset(0, -50));
      await tester.pump();
      expect(recorder.stage, VoiceStage.locked);
      await gesture.up();
      await tester.pump();
      expect(recorder.stage, VoiceStage.locked);
      expect(_key('voice-stop'), findsOneWidget);
      expect(_key('chat-send'), findsOneWidget);

      await tester.tap(_key('voice-discard'));
      await tester.pump();
      expect(recorder.stage, VoiceStage.idle);
      expect(capture.cancelled, 1);
      expect(_key('chat-mic'), findsOneWidget);
    });

    testWidgets('the first hold only asks for the microphone; it never records with nobody holding', (tester) async {
      final dialog = Completer<bool>();
      final capture = _FakeCapture(permission: dialog);
      final recorder = VoiceRecorderController(capture: () => capture);
      await _pump(
        tester,
        ChatComposer(
          controller: TextEditingController(),
          onSendText: () {},
          onAttach: () {},
          onVoice: (_) {},
          recorder: recorder,
        ),
      );
      // Hold: the system dialog opens, the app leaves the foreground, and the
      // screen never hears the finger lift.
      await tester.startGesture(tester.getCenter(_key('chat-mic')));
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      dialog.complete(true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(recorder.stage, VoiceStage.idle);
      expect(capture.started, 0);
      expect(_key('chat-mic'), findsOneWidget);
      expect(find.text('حالا دکمهٔ میکروفون رو نگه دار و حرف بزن.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));

      // The next hold records as usual.
      final again = await tester.startGesture(tester.getCenter(_key('chat-mic')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(recorder.stage, VoiceStage.recording);
      await again.cancel();
      await tester.pump();
    });

    testWidgets('leaving the app mid-hold keeps the recording for listening', (tester) async {
      final capture = _FakeCapture();
      final recorder = VoiceRecorderController(capture: () => capture);
      VoiceClip? got;
      await _pump(
        tester,
        ChatComposer(
          controller: TextEditingController(),
          onSendText: () {},
          onAttach: () {},
          onVoice: (c) => got = c,
          recorder: recorder,
        ),
      );
      await tester.startGesture(tester.getCenter(_key('chat-mic')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(recorder.stage, VoiceStage.recording);
      await tester.runAsync(() async {
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(got, isNull);
      expect(recorder.stage, isNot(VoiceStage.recording));
    });

    testWidgets('sliding left past the line cancels', (tester) async {
      final capture = _FakeCapture();
      final recorder = VoiceRecorderController(capture: () => capture);
      VoiceClip? got;
      await _pump(
        tester,
        ChatComposer(
          controller: TextEditingController(),
          onSendText: () {},
          onAttach: () {},
          onVoice: (c) => got = c,
          recorder: recorder,
        ),
      );
      final gesture = await tester.startGesture(tester.getCenter(_key('chat-mic')));
      await tester.pump(const Duration(milliseconds: 200));
      await gesture.moveBy(const Offset(-70, 0));
      await gesture.moveBy(const Offset(-70, 0));
      await tester.pump();
      expect(recorder.stage, VoiceStage.idle);
      await gesture.up();
      await tester.pump();
      expect(got, isNull);
      expect(capture.cancelled, 1);
    });

    testWidgets('locked, then stop shows the preview with play and send', (tester) async {
      final recorder = VoiceRecorderController(capture: _FakeCapture.new);
      VoiceClip? got;
      await _pump(
        tester,
        ChatComposer(
          controller: TextEditingController(),
          onSendText: () {},
          onAttach: () {},
          onVoice: (c) => got = c,
          recorder: recorder,
        ),
      );
      await tester.runAsync(() async {
        await recorder.start();
        recorder.lock();
        await Future<void>.delayed(const Duration(milliseconds: 1150));
        await recorder.toPreview();
      });
      await tester.pump();
      expect(recorder.stage, VoiceStage.preview);
      expect(_key('voice-preview-play'), findsOneWidget);
      await tester.tap(_key('chat-send'));
      await tester.pump();
      expect(got, isNotNull);
      expect(recorder.stage, VoiceStage.idle);
    });
  });

  group('attachment views', () {
    testWidgets('voice note: play and time on one line; speed only while playing', (tester) async {
      await _pump(tester, ChatAttachmentContent(attachment: _attachment(ChatAttachmentKind.voice), isMine: true));
      expect(_key('voice-play'), findsOneWidget);
      expect(find.text('۰:۴۲'), findsOneWidget);
      expect(_key('voice-speed'), findsNothing);
      // My own notes never get the «not heard» dot.
      expect(_key('voice-unheard'), findsNothing);
    });

    testWidgets('a voice note not yet heard has a blue dot', (tester) async {
      await _pump(tester, ChatAttachmentContent(attachment: _attachment(ChatAttachmentKind.voice), isMine: false));
      await tester.pump();
      expect(_key('voice-unheard'), findsOneWidget);
    });

    testWidgets('file tiles are coloured by type', (tester) async {
      await _pump(tester, const ChatFileView(fileName: 'خلاصه.docx', size: 1000));
      final tile = tester.widget<Container>(
        find.ancestor(of: find.text('DOCX'), matching: find.byType(Container)).first,
      );
      expect((tile.decoration as BoxDecoration).color, const ThemeColor(0xFFE1E8FF, 0xFF212C53));
    });

    testWidgets('file shows its name and size', (tester) async {
      await _pump(tester, ChatAttachmentContent(attachment: _attachment(ChatAttachmentKind.file), isMine: false));
      expect(find.text('برنامه-هفته.pdf'), findsOneWidget);
      expect(find.text('PDF'), findsOneWidget);
      expect(find.textContaining('۱٫۲ مگابایت'), findsOneWidget);
    });

    testWidgets('a photo being sent shows a cancel ring', (tester) async {
      var cancelled = false;
      final png = Uint8List.fromList(img.encodePng(img.Image(width: 4, height: 3)));
      await _pump(
        tester,
        ChatAttachmentContent(
          attachment: _attachment(ChatAttachmentKind.image, url: null),
          isMine: true,
          localBytes: png,
          uploadProgress: 0.4,
          onCancelUpload: () => cancelled = true,
        ),
      );
      await tester.tap(_key('upload-cancel'));
      expect(cancelled, isTrue);
    });

    testWidgets('expired photo and voice say they are gone', (tester) async {
      await _pump(tester, ChatAttachmentContent(attachment: _attachment(ChatAttachmentKind.image, expired: true), isMine: true));
      expect(find.text('این عکس دیگه در دسترس نیست'), findsOneWidget);
      await _pump(tester, ChatAttachmentContent(attachment: _attachment(ChatAttachmentKind.voice, expired: true), isMine: true));
      expect(find.text('این پیام صوتی دیگه در دسترس نیست'), findsOneWidget);
    });
  });

  group('labels and search', () {
    test('sizes and times in Persian digits', () {
      expect(fileSizeLabel(840 * 1024), '۸۴۰ کیلوبایت');
      expect(fileSizeLabel(1258291), '۱٫۲ مگابایت');
      expect(voiceTimeLabel(const Duration(seconds: 65)), '۱:۰۵');
      expect(speedLabel(1.5), '۱٫۵×');
    });

    test('day labels use the local day on the phone, not UTC', () {
      final now = DateTime(2026, 12, 8, 0, 50);
      expect(chatDayLabel(DateTime(2026, 12, 8, 0, 10), now: now), 'امروز');
      // 21:10 UTC on 7 Dec can be past midnight in Tehran; toLocal decides.
      expect(chatDayLabel(DateTime(2026, 12, 7, 23, 0), now: now), 'دیروز');
      expect(chatDayLabel(DateTime(2026, 11, 20, 9), now: now), '۲۹ آبان');
    });

    test('highlightSpans marks every match, any case', () {
      const style = TextStyle(), mark = TextStyle(backgroundColor: Colors.yellow);
      final spans = highlightSpans('Test fizik test', 'test', style: style, mark: mark);
      expect([for (final s in spans) s.text], ['Test', ' fizik ', 'test']);
      expect(spans.first.style, mark);
      expect(spans[1].style, style);
    });

    test('preview line names what a message carries', () {
      ChatMessage msg(ChatAttachment? a, {String content = '🖼 عکس'}) => ChatMessage(
            id: 'm',
            content: content,
            type: 'TEXT',
            chatID: 'c',
            senderID: 's',
            isDeleted: false,
            createdAt: '',
            updatedAt: '',
            attachment: a,
          );
      expect(chatMessagePreview(msg(_attachment(ChatAttachmentKind.image))), 'عکس');
      expect(chatMessagePreview(msg(_attachment(ChatAttachmentKind.file))), 'برنامه-هفته.pdf');
      expect(chatMessagePreview(msg(null, content: 'سلام')), 'سلام');
    });
  });

  group('photo work', () {
    // Picture work runs in the engine: real async, outside the fake clock.
    Future<T> real<T>(WidgetTester tester, Future<T> Function() job) async => (await tester.runAsync(job)) as T;

    Uint8List png(img.Image image) => Uint8List.fromList(img.encodePng(image));

    testWidgets('a camera photo is read upright, at full size', (tester) async {
      final photo = img.Image(width: 40, height: 10)..clear(img.ColorRgb8(255, 0, 0));
      photo.exif.imageIfd.orientation = 6; // taken with the phone turned
      final image = await real(tester, () => decodeChatPhoto(Uint8List.fromList(img.encodeJpg(photo))));
      expect((image.width, image.height), (10, 40));
      image.dispose();
    });

    testWidgets('huge photos are read at 4096 on the long side', (tester) async {
      final image = await real(tester, () => decodeChatPhoto(png(img.Image(width: 6000, height: 3000))));
      expect((image.width, image.height), (4096, 2048));
      image.dispose();
    });

    testWidgets('rotate turns the picture a quarter left', (tester) async {
      final pic = img.Image(width: 30, height: 10)..clear(img.ColorRgb8(255, 255, 255));
      pic.setPixelRgb(0, 0, 255, 0, 0); // top left
      final out = await real(tester, () async {
        final image = await decodeChatPhoto(png(pic));
        final turned = await renderChatPhoto(image, rotateLeft: true);
        final bytes = (await turned.toByteData())!.buffer.asUint8List();
        return (turned.width, turned.height, bytes);
      });
      expect((out.$1, out.$2), (10, 30));
      // Top left goes to bottom left.
      const bottomLeft = (29 * 10) * 4;
      expect(out.$3.sublist(bottomLeft, bottomLeft + 3), [255, 0, 0]);
    });

    testWidgets('the photo sent has the pen lines, on white, at most 2048 wide', (tester) async {
      final pic = img.Image(width: 3000, height: 1500, numChannels: 4); // see-through PNG
      final (bytes, w, h) = await real(tester, () async {
        final image = await decodeChatPhoto(png(pic));
        final stroke = PenStroke(color: 0xFFE5383B, width: 0.06)
          ..points.addAll(const [Offset(0.1, 0.5), Offset(0.9, 0.5)]);
        return encodeChatPhoto(image, [stroke]);
      });
      expect((w, h), (2048, 1024));
      final out = img.decodeJpg(bytes)!;
      expect((out.width, out.height), (2048, 1024));
      final line = out.getPixel(1024, 512);
      expect(line.r, greaterThan(180));
      expect(line.g, lessThan(110));
      final corner = out.getPixel(4, 4);
      expect([corner.r, corner.g, corner.b], everyElement(greaterThan(240)));
    });

    testWidgets('small photos are not made bigger', (tester) async {
      final (_, w, h) = await real(tester, () async {
        final image = await decodeChatPhoto(png(img.Image(width: 300, height: 200)));
        return encodeChatPhoto(image, const []);
      });
      expect((w, h), (300, 200));
    });
  });
}

class _TokenGraphql extends GraphQLRepository {
  _TokenGraphql(TokenStorage storage)
      : super(
          Client(link: Link.function((request, [forward]) => const Stream.empty())),
          tokenStorage: storage,
          logger: GraphQLConsoleLogger(endpoint: 'https://example.invalid/graphql'),
        );

  @override
  Future<String?> ensureValidAccessToken({bool forceRefresh = false}) async => 'token';
}

void uploadTests() {
  test('an upload is a real multipart form the server can read', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = await TokenStorage.create();
    late String contentType;
    late String body;
    final api = ChatMediaApi(
      _TokenGraphql(storage),
      client: MockClient.streaming((request, stream) async {
        contentType = request.headers['content-type'] ?? '';
        body = latin1.decode(await stream.toBytes());
        return http.StreamedResponse(
          Stream.value(utf8.encode('{"success":true,"data":{"id":"att-1","kind":"VOICE"}}')),
          200,
        );
      }),
    );
    final upload = api.upload(
      chatID: 'chat-1',
      bytes: Uint8List.fromList([1, 2, 3, 4]),
      fileName: 'voice.m4a',
      kind: ChatAttachmentKind.voice,
      duration: const Duration(milliseconds: 4200),
      waveform: const [10, 60],
    );
    expect(await upload.done, 'att-1');
    final boundary = RegExp(r'^multipart/form-data; boundary=(.+)$').firstMatch(contentType)?.group(1);
    expect(boundary, isNotNull, reason: 'content-type must carry the boundary: $contentType');
    expect(body, contains('--$boundary'));
    expect(body, contains('name="kind"\r\n\r\nVOICE'));
    expect(body, contains('name="durationMs"\r\n\r\n4200'));
    expect(body, contains('name="waveform"\r\n\r\n10,60'));
    expect(body, contains('filename="voice.m4a"'));
  });

  test('a connection dropped before the answer is tried once more', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = await TokenStorage.create();
    var calls = 0;
    Future<String> send(int failures) async {
      calls = 0;
      final api = ChatMediaApi(
        _TokenGraphql(storage),
        client: MockClient((request) async {
          if (++calls <= failures) throw http.ClientException('Connection closed before full header was received');
          return http.Response('{"success":true,"data":{"id":"att-3","kind":"FILE"}}', 200);
        }),
      );
      return api.upload(chatID: 'chat-1', bytes: Uint8List(10), fileName: 'a.pdf', kind: ChatAttachmentKind.file).done;
    }

    expect(await send(1), 'att-3');
    expect(calls, 2);
    await expectLater(send(2), throwsA(isA<ChatUploadException>()));
    expect(calls, 2, reason: 'only one more try');
  });

  test('progress follows the bytes the connection has taken, not the ones queued', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = await TokenStorage.create();
    var latest = 0.0;
    final seenWhileSlow = <double>[];
    final api = ChatMediaApi(
      _TokenGraphql(storage),
      client: MockClient.streaming((request, stream) async {
        // A slow connection: each piece takes a while to leave.
        await for (final _ in stream) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
          seenWhileSlow.add(latest);
        }
        return http.StreamedResponse(
          Stream.value(utf8.encode('{"success":true,"data":{"id":"att-2","kind":"FILE"}}')),
          200,
        );
      }),
    );
    final upload = api.upload(
      chatID: 'chat-1',
      bytes: Uint8List(400 * 1024),
      fileName: 'notes.pdf',
      kind: ChatAttachmentKind.file,
    );
    upload.progress.listen((v) => latest = v);
    expect(await upload.done, 'att-2');
    expect(seenWhileSlow.length, greaterThan(5));
    // Halfway through the reading, the ring must not be full yet.
    expect(seenWhileSlow[seenWhileSlow.length ~/ 2], lessThan(0.8));
    expect(latest, .95, reason: 'the last part waits for the server');
  });
}

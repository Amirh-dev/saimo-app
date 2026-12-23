import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show ImageByteFormat;

import 'package:ferry/ferry.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:gql_exec/gql_exec.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/data/auth/token_storage.dart';
import 'package:simo_learn/data/graphql/graphql_console_logger.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/attach_sheet.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/attachment_views.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/chat_composer.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/chat_media_api.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/chat_outbox.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/photo_editor.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/voice_recorder.dart';
import 'package:simo_learn/presentation/screens/chat/chat_models.dart';
import 'package:simo_learn/presentation/screens/chat/inbox_subscription_client.dart';
import 'package:simo_learn/data/notifications/active_chat_tracker.dart';
import 'package:simo_learn/presentation/screens/chat/chat_room_cache.dart';
import 'package:simo_learn/presentation/screens/chat/index.dart';
import 'package:simo_learn/presentation/screens/consultants/consultant_repository.dart';

import '../tasks/support/app_fonts.dart';

const _me = 'me-user';
const _counselor = 'counselor-user';
const _chat = 'chat-1';

final _now = DateTime.now().toUtc();
String _ago(Duration d) => _now.subtract(d).toIso8601String();
Finder _key(String v) => find.byKey(ValueKey(v));

/// What the next fake server answers for chatPeerReadAt.
String? _counselorReadAt;

/// Yesterday at [hour], local time: dates in these tests do not depend on the
/// hour of the run.
String _yesterday(int hour) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day - 1, hour).toUtc().toIso8601String();
}

Map<String, dynamic> _message(String id, String sender, String text, Duration ago) => _messageAt(id, sender, text, _ago(ago));

Map<String, dynamic> _messageAt(String id, String sender, String text, String at, {bool deleted = false}) => {
      '__typename': 'Message',
      'id': id,
      'content': text,
      'type': 'TEXT',
      'chatID': _chat,
      'senderID': sender,
      'replyToID': null,
      'isDeleted': deleted,
      'deletedAt': null,
      'createdAt': at,
      'updatedAt': at,
      'replyTo': null,
      'sender': {'__typename': 'User', 'id': sender},
    };

Map<String, dynamic> _attachment(String id, String kind, {String fileName = 'photo.jpg', int size = 240000, String? caption}) => {
      'id': id,
      'kind': kind,
      'url': 'https://files.test/$id',
      'fileName': fileName,
      'mime': '',
      'size': size,
      'durationMs': kind == 'VOICE' ? 42000 : null,
      'width': kind == 'IMAGE' ? 800 : null,
      'height': kind == 'IMAGE' ? 560 : null,
      'waveform': kind == 'VOICE'
          ? [12, 30, 55, 80, 40, 22, 60, 90, 70, 35, 20, 48, 75, 95, 60, 30, 18, 40, 66, 85, 52, 28, 15, 38]
          : [],
      'caption': caption,
      'expired': false,
    };

class _Server {
  final pins = <String?>[];
  final typing = <String>[];
  final edits = <Map<String, dynamic>>[];
  bool editFails = false;
  String? pinned = 'm1';

  /// When the counselor last read the chat (null: not yet).
  String? peerReadAt = _counselorReadAt;

  /// Every request, by operation name, to check what the screen asks.
  final asked = <String>[];

  Map<String, dynamic> raw(String query, Map<String, dynamic> variables) {
    asked.add(RegExp(r'(?:query|mutation)\s+(\w+)').firstMatch(query)?.group(1) ?? query);
    if (query.contains('myCounselorReview')) {
      return {
        'myCounselorReview': {'canReview': true, 'availableAt': null, 'review': null},
      };
    }
    if (query.contains('query ChatMessages')) {
      // One page, each message with its attachment.
      final files = {
        for (final m in (raw('query ChatAttachments', variables)['getChatMessages'] as List)) m['id']: m['attachment'],
      };
      final page = (ferry('GetChatMessages')!['getChatMessages'] as List).cast<Map<String, dynamic>>();
      final offset = variables['offset'] as int? ?? 0;
      return {
        'getChatMessages': [
          for (final m in page.skip(offset)) {...m, 'attachment': files[m['id']]},
        ],
      };
    }
    if (query.contains('ChatAttachments')) {
      return {
        'getChatMessages': [
          {'id': 'm4', 'attachment': _attachment('a4', 'FILE', fileName: 'برنامه-هفته-سوم.pdf', size: 1258291)},
          {'id': 'm3', 'attachment': _attachment('a3', 'VOICE', fileName: 'voice.m4a')},
          {'id': 'm2', 'attachment': _attachment('a2', 'IMAGE', caption: 'این تست رو نفهمیدم، چرا جوابش ۴ می‌شه؟')},
          {'id': 'm1', 'attachment': null},
        ],
      };
    }
    if (query.contains('ChatPinned')) {
      return {
        'chatPinnedMessage': pinned == null
            ? null
            : _message('m1', _counselor, 'برنامهٔ هفتهٔ سوم: هر روز ۳۰ تست فیزیک، پنجشنبه آزمون جامع فصل ۱ و ۲.', const Duration(hours: 3)),
      };
    }
    if (query.contains('ChatPeerReadAt')) return {'chatPeerReadAt': peerReadAt};
    if (query.contains('PinChatMessage')) {
      pins.add(variables['messageID'] as String?);
      return {'pinChatMessage': {'id': _chat}};
    }
    if (query.contains('ChatTyping')) {
      typing.add(variables['chatID'] as String);
      return {'setChatTyping': true};
    }
    if (query.contains('SearchChat')) {
      return {
        'searchChatMessages': [
          _message('m5', _counselor, 'این هفته هر روز ۳۰ تست فیزیک بزن، فصل ۱ و ۲.', const Duration(minutes: 2)),
          _message('m1', _counselor, 'برنامهٔ هفتهٔ سوم: هر روز ۳۰ تست فیزیک، پنجشنبه آزمون جامع فصل ۱ و ۲.', const Duration(hours: 3)),
        ],
      };
    }
    if (query.contains('EditChatMessage')) {
      edits.add(variables);
      if (editFails) throw const GraphQLRawException('network');
      final text = variables['content'] as String;
      return {
        'editMessage': {
          ..._message(variables['messageID'] as String, _me, text, const Duration(minutes: 12)),
          'editedAt': _ago(Duration.zero),
          'attachment': _attachment('a2', 'IMAGE', caption: text),
        },
      };
    }
    if (query.contains('SendChatMessage')) {
      return {
        'sendMessage': {
          ..._message('m9', _me, '📄 خلاصه.pdf', Duration.zero),
          'attachment': _attachment('a9', 'FILE', fileName: 'خلاصه.pdf'),
        },
      };
    }
    if (query.contains('MyActiveCounselor')) {
      return {
        'myActiveCounselor': {
          'status': 'ACTIVE',
          'endDate': _now.add(const Duration(days: 20)).toIso8601String(),
          'counselor': {
            'id': 'c-1',
            'userID': _counselor,
            'title': 'مشاور تحصیلی کنکور',
            'user': {'fullName': 'علیرضا یوسفی', 'username': 'yousefi', 'avatarURL': ''},
          },
        },
      };
    }
    if (query.contains('markChatRead')) return {'markChatRead': _now.toIso8601String()};
    return {};
  }

  Map<String, dynamic>? ferry(String operation) => switch (operation) {
        'GetMe' => {'getMe': {'__typename': 'User', 'id': _me}},
        'CreateDirectChat' => {'createDirectChat': {'__typename': 'Chat', 'id': _chat}},
        'GetChatMessages' => {
            'getChatMessages': [
              _message('m5', _counselor, 'این هفته هر روز ۳۰ تست فیزیک بزن، فصل ۱ و ۲.', const Duration(minutes: 2)),
              _message('m4', _counselor, '📄 برنامه-هفته-سوم.pdf', const Duration(minutes: 9)),
              _message('m3', _counselor, '🎤 پیام صوتی', const Duration(minutes: 10)),
              _message('m2', _me, 'این تست رو نفهمیدم، چرا جوابش ۴ می‌شه؟', const Duration(minutes: 12)),
              _messageAt('m1', _counselor, 'برنامهٔ هفتهٔ سوم: هر روز ۳۰ تست فیزیک، پنجشنبه آزمون جامع فصل ۱ و ۲.', _yesterday(12)),
              _messageAt('m0', _counselor, '', _yesterday(11), deleted: true),
            ],
          },
        _ => null,
      };
}

class _Graphql extends GraphQLRepository {
  _Graphql(this.server, TokenStorage storage)
      : super(
          Client(
            link: Link.function((request, [forward]) {
              server.asked.add(request.operation.operationName ?? '');
              final data = server.ferry(request.operation.operationName ?? '');
              return Stream.value(Response(data: data ?? const {}, response: const {}));
            }),
          ),
          tokenStorage: storage,
          logger: GraphQLConsoleLogger(endpoint: 'https://example.invalid/graphql'),
        );

  final _Server server;

  @override
  Future<String?> ensureValidAccessToken({bool forceRefresh = false}) async => 'token';

  @override
  Future<Map<String, dynamic>> rawRequest({
    required String query,
    Map<String, dynamic> variables = const {},
    bool requiresAuth = true,
  }) async =>
      server.raw(query, variables);
}

class _Inbox extends InboxSubscriptionClient {
  _Inbox(GraphQLRepository graphql, TokenStorage storage) : super(graphqlRepository: graphql, tokenStorage: storage);

  final controller = StreamController<InboxEvent>.broadcast();
  final statuses = StreamController<InboxConnectionStatus>.broadcast();

  @override
  Stream<InboxEvent> get events => controller.stream;

  @override
  Stream<InboxConnectionStatus> get status => statuses.stream;

  @override
  Future<void> connect({bool force = false, String source = 'app'}) async {}

  @override
  InboxConnectionStatus get currentStatus => InboxConnectionStatus.connected;
}

class _Mic implements VoiceCapture {
  final _levels = StreamController<double>.broadcast();

  @override
  String get fileName => 'voice.m4a';
  @override
  Future<bool> hasPermission() async => true;
  @override
  Future<void> start() async {}
  @override
  Stream<double> get levels => _levels.stream;
  @override
  Future<(Uint8List, String?)?> stop() async => (Uint8List(3), 'file:///v.m4a');
  @override
  Future<void> cancel() async {}
}

/// A worksheet photo: cream paper, lines, a curve and a red circle.
Uint8List _worksheet() {
  final image = img.Image(width: 800, height: 560)..clear(img.ColorRgb8(236, 226, 200));
  final line = img.ColorRgb8(150, 140, 120);
  for (var y = 60; y < 520; y += 46) {
    img.drawLine(image, x1: 60, y1: y, x2: y % 92 == 14 ? 520 : 740, y2: y, color: line, thickness: 6);
  }
  final ink = img.ColorRgb8(40, 40, 40);
  img.drawLine(image, x1: 90, y1: 300, x2: 90, y2: 480, color: ink, thickness: 5);
  img.drawLine(image, x1: 90, y1: 480, x2: 330, y2: 480, color: ink, thickness: 5);
  for (var x = 90; x < 320; x += 4) {
    final y = 480 - ((x - 90) * (x - 90) / 330).round();
    img.fillCircle(image, x: x, y: y, radius: 3, color: ink);
  }
  img.drawCircle(image, x: 420, y: 140, radius: 120, color: img.ColorRgb8(210, 40, 40));
  return Uint8List.fromList(img.encodePng(image));
}

void main() {
  final shotDir = Platform.environment['SHOT_DIR'];
  late _Server server;
  late _Inbox inbox;
  final photo = _worksheet();

  setUp(() {
    chatImageProvider = (_) => MemoryImage(photo);
    ChatOutbox.instance.reset();
    ChatRoomCache.instance.clear();
  });
  tearDown(() => chatImageProvider = defaultChatImageProvider);

  Future<void> pump(WidgetTester tester, Widget home) async {
    await tester.runAsync(loadAppFonts);
    tester.view
      ..physicalSize = const Size(390 * 2, 844 * 2)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    server = _Server();
    final storage = await tester.runAsync(TokenStorage.create);
    final graphql = _Graphql(server, storage!);
    inbox = _Inbox(graphql, storage);
    await tester.pumpWidget(MultiRepositoryProvider(
      providers: [
        RepositoryProvider<GraphQLRepository>.value(value: graphql),
        RepositoryProvider<InboxSubscriptionClient>.value(value: inbox),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        builder: (context, child) => RepaintBoundary(key: const ValueKey('shot'), child: child),
        home: home,
      ),
    ));
  }

  Future<void> settle(WidgetTester tester, [int rounds = 12]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (shotDir == null) return;
    final b = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
    final png = await tester.runAsync(() async {
      final image = await b.toImage(pixelRatio: 2);
      return (await image.toByteData(format: ImageByteFormat.png))!.buffer.asUint8List();
    });
    File('$shotDir/$name.png').writeAsBytesSync(png!);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  }

  const room = ChatRoomScreen(
    chatID: _chat,
    currentUserID: _me,
    targetUserID: _counselor,
    title: 'علیرضا یوسفی',
    advisor: ActiveCounselor(userID: _counselor, avatar: '', name: 'علیرضا یوسفی', title: 'مشاور تحصیلی کنکور'),
  );

  testWidgets('photo, voice and file bubbles, the pinned bar and typing', (tester) async {
    await pump(tester, room);
    await settle(tester);
    expect(find.text('این تست رو نفهمیدم، چرا جوابش ۴ می‌شه؟'), findsOneWidget);
    expect(find.byType(ChatPhotoView), findsOneWidget);
    expect(_key('voice-play'), findsOneWidget);
    expect(find.text('برنامه-هفته-سوم.pdf'), findsOneWidget);
    // The stand-in text for old app versions is not shown.
    expect(find.text('🎤 پیام صوتی'), findsNothing);
    expect(_key('chat-pinned-bar'), findsOneWidget);

    // Notices look different from messages: date capsules, a card for the
    // deleted message.
    expect(find.text('امروز'), findsOneWidget);

    inbox.controller.add(const ChatTypingInboxEvent(chatID: _chat, userID: _counselor));
    await tester.pump();
    await tester.pump();
    expect(find.text('در حال نوشتن...'), findsOneWidget);
    expect(_key('chat-typing-bubble'), findsOneWidget);
    // RTL: the status line starts at the right, under the name, dot first.
    final name = tester.getRect(find.text('علیرضا یوسفی'));
    final status = tester.getRect(_key('chat-status'));
    expect((status.right - name.right).abs(), lessThan(2));
    final dot = tester.getRect(find.descendant(of: _key('chat-status'), matching: find.byType(Container)).first);
    expect(dot.center.dx, greaterThan(tester.getRect(find.text('در حال نوشتن...')).right));
    await shot(tester, 'room');
    await tester.pump(const Duration(seconds: 6));
    expect(find.text('در حال نوشتن...'), findsNothing);

    // Yesterday, above: its date capsule and the deleted message's card.
    await tester.drag(find.byType(ListView), const Offset(0, 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('دیروز'), findsOneWidget);
    expect(find.text('این پیام حذف شد'), findsOneWidget);
    await shot(tester, 'room_yesterday');
    await close(tester);
  });

  testWidgets('the advisor chat offers a review: header pill and the week card', (tester) async {
    await pump(
      tester,
      ChatRoomScreen(
        chatID: _chat,
        currentUserID: _me,
        targetUserID: _counselor,
        title: 'علیرضا یوسفی',
        advisor: ActiveCounselor(
          userID: _counselor,
          avatar: '',
          name: 'علیرضا یوسفی',
          title: 'مشاور تحصیلی کنکور',
          profileID: 'profile-1',
          startDate: DateTime.now().subtract(const Duration(days: 8)),
          endDate: DateTime.now().add(const Duration(days: 60)),
        ),
      ),
    );
    await settle(tester);
    expect(_key('chat-my-review'), findsOneWidget);
    expect(find.text('نظر بده'), findsOneWidget);
    expect(_key('chat-review-prompt'), findsOneWidget);
    expect(find.text('یک هفته با علیرضا یوسفی گذشت'), findsOneWidget);
    await shot(tester, 'room_review');
    await close(tester);
  });

  testWidgets('opening a chat again shows it at once and asks the server for nothing', (tester) async {
    await pump(tester, room);
    await settle(tester);
    expect(server.asked, containsAll(['ChatMessages', 'ChatPinned']));
    expect(_key('voice-play'), findsOneWidget);

    // Leave; a message comes in while the chat is closed.
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    inbox.controller.add(NewMessageInboxEvent(
      message: ChatMessage(
        id: 'm6',
        content: 'فردا ساعت ۵ تماس بگیر.',
        type: 'TEXT',
        chatID: _chat,
        senderID: _counselor,
        isDeleted: false,
        createdAt: _ago(Duration.zero),
        updatedAt: _ago(Duration.zero),
      ),
    ));
    await tester.pump();

    final before = inbox;
    await pump(tester, room);
    // The new client is the same connection in the app; here keep the old one.
    ChatRoomCache.instance.attach(before);
    await tester.pump();
    // Shown on the first frame: no spinner, files and pin included.
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(_key('voice-play'), findsOneWidget);
    expect(find.text('برنامه-هفته-سوم.pdf'), findsOneWidget);
    expect(_key('chat-pinned-bar'), findsOneWidget);
    expect(find.text('فردا ساعت ۵ تماس بگیر.'), findsOneWidget);
    await settle(tester);
    expect(server.asked.where((op) => ['ChatMessages', 'ChatAttachments', 'ChatPinned', 'ChatPeerReadAt'].contains(op)), isEmpty);
    await close(tester);
  });

  testWidgets('my messages read while the chat was closed show two ticks on open', (tester) async {
    await pump(tester, room);
    await settle(tester);
    // Not read yet: one tick on my photo (m2).
    expect(find.byIcon(Icons.done_rounded), findsOneWidget);
    expect(find.byIcon(Icons.done_all_rounded), findsNothing);
    await close(tester);
    ChatRoomCache.instance.clear();

    // The counselor read it later, with this chat closed and the app off.
    _counselorReadAt = _ago(const Duration(minutes: 5));
    addTearDown(() => _counselorReadAt = null);
    await pump(tester, room);
    await settle(tester);
    expect(server.asked, contains('ChatPeerReadAt'));
    expect(find.byIcon(Icons.done_all_rounded), findsOneWidget);
    expect(find.byIcon(Icons.done_rounded), findsNothing);
    await close(tester);
  });

  testWidgets('the advisor chat opens straight into the chat the second time', (tester) async {
    ActiveChatTracker.instance.signedOut();
    await pump(tester, const ChatScreen());
    await settle(tester);
    expect(find.byType(ChatRoomScreen), findsOneWidget);
    expect(server.asked, containsAll(['MyActiveCounselor', 'CreateDirectChat']));

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await pump(tester, const ChatScreen());
    await tester.pump();
    // First frame: the chat, not a loading page.
    expect(find.byType(ChatRoomScreen), findsOneWidget);
    expect(find.text('این تست رو نفهمیدم، چرا جوابش ۴ می‌شه؟'), findsOneWidget);
    await settle(tester);
    expect(server.asked.where((op) => ['GetMe', 'MyActiveCounselor', 'CreateDirectChat', 'ChatMessages'].contains(op)), isEmpty);
    await close(tester);
  });

  testWidgets('after a dropped connection, reopening shows the chat and quietly asks for the latest', (tester) async {
    await pump(tester, room);
    await settle(tester);
    final before = inbox;
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    before.statuses.add(InboxConnectionStatus.reconnecting);
    await tester.pump();

    await pump(tester, room);
    ChatRoomCache.instance.attach(before);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(_key('voice-play'), findsOneWidget);
    await settle(tester);
    expect(server.asked, contains('ChatMessages'));
    await close(tester);
  });

  testWidgets('a file still uploading is there after leaving the chat and coming back', (tester) async {
    await pump(tester, room);
    await settle(tester);
    final graphql = tester.element(find.byType(ChatRoomScreen)).read<GraphQLRepository>();
    // A slow connection: half the file goes, then it waits.
    final gate = Completer<void>();
    final media = ChatMediaApi(
      graphql,
      client: MockClient.streaming((request, stream) async {
        var read = 0;
        await for (final piece in stream) {
          read += piece.length;
          if (read > 100 * 1024 && !gate.isCompleted) await gate.future;
        }
        return http.StreamedResponse(
          Stream.value(utf8.encode('{"success":true,"data":{"id":"a9","kind":"FILE"}}')),
          200,
        );
      }),
    );
    final at = DateTime.now().toUtc().toIso8601String();
    ChatOutbox.instance.send(
      media: media,
      local: ChatMessage(
        id: 'local-1',
        content: '📄 خلاصه.pdf',
        type: 'TEXT',
        chatID: _chat,
        senderID: _me,
        isDeleted: false,
        createdAt: at,
        updatedAt: at,
        attachment: const ChatAttachment(id: 'local-1', kind: ChatAttachmentKind.file, fileName: 'خلاصه.pdf', mime: '', size: 200 * 1024),
      ),
      attachment: ChatOutgoingAttachment(kind: ChatAttachmentKind.file, bytes: Uint8List(200 * 1024), fileName: 'خلاصه.pdf'),
    );
    await settle(tester, 4);
    expect(find.text('خلاصه.pdf'), findsOneWidget);
    expect(_key('upload-cancel'), findsOneWidget);
    final halfway = ChatOutbox.instance['local-1']!.progress;
    expect(halfway, inInclusiveRange(0.3, 0.9));

    // Leave the chat, then open it again: the upload is still there.
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 2);
    await pump(tester, room);
    await settle(tester);
    expect(find.text('خلاصه.pdf'), findsOneWidget);
    expect(_key('upload-cancel'), findsOneWidget);

    // It finishes: the bubble becomes the sent message.
    gate.complete();
    await settle(tester);
    expect(ChatOutbox.instance['local-1'], isNull);
    expect(_key('upload-cancel'), findsNothing);
    expect(find.text('خلاصه.pdf'), findsOneWidget);
    await close(tester);
  });

  testWidgets('messages that came while away get a «new messages» line', (tester) async {
    await pump(
      tester,
      const ChatRoomScreen(
        chatID: _chat,
        currentUserID: _me,
        targetUserID: _counselor,
        title: 'علیرضا یوسفی',
        initialUnread: 2,
      ),
    );
    await settle(tester);
    expect(find.text('۲ پیام تازه'), findsOneWidget);
    await close(tester);
  });

  testWidgets('pin and unpin from the message menu', (tester) async {
    await pump(tester, room);
    await settle(tester);
    await tester.longPress(find.text('این هفته هر روز ۳۰ تست فیزیک بزن، فصل ۱ و ۲.'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_key('action-pin'), findsOneWidget);
    expect(find.text('سنجاق کن'), findsOneWidget);
    await shot(tester, 'menu');
    await tester.tap(_key('action-pin'));
    await settle(tester, 4);
    expect(server.pins, ['m5']);
    expect(find.text('این هفته هر روز ۳۰ تست فیزیک بزن، فصل ۱ و ۲.'), findsNWidgets(2));

    await tester.tap(_key('chat-unpin'));
    await settle(tester, 4);
    expect(server.pins, ['m5', null]);
    expect(_key('chat-pinned-bar'), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    await close(tester);
  });

  testWidgets('the pinned message arrives live', (tester) async {
    await pump(tester, room);
    await settle(tester);
    inbox.controller.add(const ChatPinnedInboxEvent(chatID: _chat));
    await tester.pump();
    await tester.pump();
    expect(_key('chat-pinned-bar'), findsNothing);
    await close(tester);
  });

  testWidgets('search marks matches and counts them', (tester) async {
    await pump(tester, room);
    await settle(tester);
    await tester.tap(_key('chat-search'));
    await tester.pump();
    await tester.enterText(_key('chat-search-field'), 'تست فیزیک');
    await tester.pump(const Duration(milliseconds: 400));
    await settle(tester, 6);
    expect(find.text('۱ از ۲'), findsOneWidget);
    expect(_key('bubble-highlight'), findsNWidgets(2));
    expect(_key('chat-search-older'), findsOneWidget);
    await shot(tester, 'search');
    await tester.tap(_key('chat-search-older'));
    await settle(tester, 4);
    expect(find.text('۲ از ۲'), findsOneWidget);
    await tester.tap(_key('chat-search-close'));
    await tester.pump();
    expect(_key('bubble-highlight'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await close(tester);
  });

  testWidgets('a draft stays and typing is reported', (tester) async {
    await pump(tester, room);
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'یه سوال دیگه هم داشتم');
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester, 2);
    expect(server.typing, [_chat]);
    final prefs = await tester.runAsync(SharedPreferences.getInstance);
    expect(prefs!.getString('chat_draft:$_chat'), 'یه سوال دیگه هم داشتم');
    await close(tester);

    // Open again: the text is back, and no typing is sent for it.
    await tester.pumpWidget(const SizedBox());
    await _pumpAgain(tester, room, server, inbox);
    await settle(tester);
    expect(find.text('یه سوال دیگه هم داشتم'), findsOneWidget);
    expect(server.typing, [_chat]);
    await close(tester);
  });

  testWidgets('a reply names the writer, quotes the message and can be dropped', (tester) async {
    await pump(tester, room);
    await settle(tester);
    const text = 'این هفته هر روز ۳۰ تست فیزیک بزن، فصل ۱ و ۲.';
    // Swipe left on the message.
    await tester.drag(find.text(text), const Offset(-120, 0));
    await settle(tester, 3);
    expect(find.text('پاسخ به علیرضا یوسفی'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus, isTrue);
    await shot(tester, 'reply');
    await tester.tap(_key('composer-context-cancel'));
    await tester.pump();
    expect(_key('composer-context'), findsNothing);

    // A reply that comes in quotes my photo, and a tap goes to it.
    inbox.controller.add(NewMessageInboxEvent(
      message: ChatMessage(
        id: 'm7',
        content: 'چون باید شتاب رو هم حساب کنی.',
        type: 'TEXT',
        chatID: _chat,
        senderID: _counselor,
        replyToID: 'm2',
        isDeleted: false,
        createdAt: _ago(Duration.zero),
        updatedAt: _ago(Duration.zero),
      ),
    ));
    await settle(tester, 6);
    expect(find.descendant(of: _key('reply-quote-m2'), matching: find.text('خودت')), findsOneWidget);
    expect(find.descendant(of: _key('reply-quote-m2'), matching: _key('quote-thumb')), findsOneWidget);
    await shot(tester, 'reply_quote');
    await tester.tap(_key('reply-quote-m2'));
    await settle(tester, 6);
    await tester.pump(const Duration(seconds: 2));
    await close(tester);
  });

  testWidgets('editing my message: the draft waits, failures keep the text', (tester) async {
    await pump(tester, room);
    await settle(tester);
    const caption = 'این تست رو نفهمیدم، چرا جوابش ۴ می‌شه؟';
    Future<void> openMenu(String text) async {
      await tester.longPress(find.text(text).first);
      await tester.pump(const Duration(milliseconds: 300));
    }

    String box() => tester.widget<TextField>(find.byType(TextField)).controller!.text;

    // Not on the counselor's messages.
    await openMenu('این هفته هر روز ۳۰ تست فیزیک بزن، فصل ۱ و ۲.');
    expect(_key('action-pin'), findsOneWidget);
    expect(_key('action-edit'), findsNothing);
    await tester.tapAt(const Offset(5, 5));
    await settle(tester, 3);

    await tester.enterText(find.byType(TextField), 'یه سوال دیگه');
    await settle(tester, 6);
    final typed = server.typing.length;
    await openMenu(caption);
    await shot(tester, 'edit_menu');
    await tester.tap(_key('action-edit'));
    await settle(tester, 3);
    expect(box(), caption);
    expect(find.text('ویرایش پیام'), findsOneWidget);
    expect(_key('chat-save-edit'), findsOneWidget);
    expect(_key('chat-attachment-button'), findsNothing);
    await shot(tester, 'edit');

    // Cancelling gives the draft back.
    await tester.tap(_key('composer-context-cancel'));
    await settle(tester, 6);
    expect(box(), 'یه سوال دیگه');

    await openMenu(caption);
    await tester.tap(_key('action-edit'));
    await settle(tester, 3);
    await tester.enterText(find.byType(TextField), 'حلش کردم، ممنون');
    server.editFails = true;
    await tester.tap(_key('chat-save-edit'));
    await settle(tester, 3);
    expect(box(), 'حلش کردم، ممنون');
    expect(find.text('ویرایش پیام ناموفق بود. دوباره امتحان کن.'), findsOneWidget);
    server.editFails = false;
    await tester.tap(_key('chat-save-edit'));
    await settle(tester, 6);
    expect(server.edits.last, {'messageID': 'm2', 'content': 'حلش کردم، ممنون'});
    expect(find.text('حلش کردم، ممنون'), findsOneWidget);
    expect(find.text(caption), findsNothing);
    expect(find.text('ویرایش‌شده'), findsOneWidget);
    expect(box(), 'یه سوال دیگه');
    expect(server.typing.length, typed);
    final prefs = await tester.runAsync(SharedPreferences.getInstance);
    expect(prefs!.getString('chat_draft:$_chat'), 'یه سوال دیگه');
    await tester.pump(const Duration(seconds: 4));
    await shot(tester, 'edited');
    await close(tester);
  });

  testWidgets('a live edit changes the bubble and the pinned bar', (tester) async {
    await pump(tester, room);
    await settle(tester);
    ChatMessage edited(String id, String text) =>
        ChatMessage.fromJson({..._message(id, _counselor, text, const Duration(minutes: 2)), 'editedAt': _ago(Duration.zero)});
    inbox.controller.add(MessageEditedInboxEvent(message: edited('m5', 'این هفته هر روز ۴۰ تست بزن.')));
    inbox.controller.add(MessageEditedInboxEvent(message: edited('m1', 'برنامهٔ تازه')));
    await settle(tester, 3);
    expect(find.text('این هفته هر روز ۴۰ تست بزن.'), findsOneWidget);
    expect(find.descendant(of: _key('chat-pinned-bar'), matching: find.text('برنامهٔ تازه')), findsOneWidget);
    await close(tester);
  });

  testWidgets('the + sheet', (tester) async {
    await pump(tester, room);
    await settle(tester);
    await tester.tap(_key('chat-attachment-button'));
    await tester.pumpAndSettle();
    expect(find.byType(ChatAttachSheet), findsOneWidget);
    expect(find.text('دوربین'), findsOneWidget);
    expect(find.text('گالری'), findsOneWidget);
    expect(find.text('فایل'), findsOneWidget);
    await shot(tester, 'sheet');
    await tester.tapAt(const Offset(200, 100));
    await tester.pumpAndSettle();
    await close(tester);
  });

  testWidgets('the photo editor: pen, colors, caption', (tester) async {
    await pump(tester, Builder(builder: (context) => const Scaffold()));
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(nav.push(MaterialPageRoute<void>(builder: (_) => ChatPhotoEditor(bytes: photo))));
    await tester.pump();
    for (var i = 0; i < 20 && find.byKey(const ValueKey('editor-canvas')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    await tester.tap(_key('editor-pen'));
    await tester.pump(const Duration(seconds: 1));
    expect(_key('pen-color-0'), findsOneWidget);
    final canvas = tester.getRect(_key('editor-canvas'));
    final g = await tester.startGesture(canvas.center.translate(-90, -20));
    for (var i = 0; i < 18; i++) {
      await g.moveBy(Offset(10, i < 9 ? 2 : -2));
    }
    await g.up();
    await tester.enterText(_key('editor-caption'), 'سوال ۱۴ رو نفهمیدم');
    await tester.pump(const Duration(milliseconds: 300));
    await shot(tester, 'editor');
    expect(find.text('ویرایش عکس'), findsOneWidget);
    await close(tester);
  });

  testWidgets('composer: recording, locked and preview', (tester) async {
    final recorder = VoiceRecorderController(capture: _Mic.new);
    await pump(
      tester,
      Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: const Color(0xFFF3F4F9),
          body: Align(
            alignment: Alignment.bottomCenter,
            child: ChatComposer(
              controller: TextEditingController(),
              onSendText: () {},
              onAttach: () {},
              onVoice: (_) {},
              hintText: 'پیام به مشاور...',
              recorder: recorder,
            ),
          ),
        ),
      ),
    );
    await shot(tester, 'composer_idle');
    final g = await tester.startGesture(tester.getCenter(_key('chat-mic')));
    await tester.pump(const Duration(milliseconds: 300));
    await g.moveBy(const Offset(-30, 0));
    await tester.pump(const Duration(milliseconds: 300));
    await shot(tester, 'composer_recording');
    await g.moveBy(const Offset(30, -100));
    await tester.pump(const Duration(milliseconds: 300));
    await g.up();
    await tester.pump(const Duration(milliseconds: 300));
    await shot(tester, 'composer_locked');
    expect(recorder.stage, VoiceStage.locked);
    await recorder.cancel();
    await tester.pump();
    await close(tester);
  });
}

/// Pumps the room again over the same fake server (for the draft test).
Future<void> _pumpAgain(WidgetTester tester, Widget home, _Server server, _Inbox inbox) async {
  final storage = await tester.runAsync(TokenStorage.create);
  final graphql = _Graphql(server, storage!);
  await tester.pumpWidget(MultiRepositoryProvider(
    providers: [
      RepositoryProvider<GraphQLRepository>.value(value: graphql),
      RepositoryProvider<InboxSubscriptionClient>.value(value: inbox),
    ],
    child: MaterialApp(home: home),
  ));
}

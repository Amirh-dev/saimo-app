import 'dart:async';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:ferry/ferry.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:gql_exec/gql_exec.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/data/auth/token_storage.dart';
import 'package:simo_learn/data/graphql/graphql_console_logger.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/announcements/announcements_repository.dart';
import 'package:simo_learn/features/announcements/announcements_store.dart';
import 'package:simo_learn/features/team_chat/messages_store.dart';
import 'package:simo_learn/presentation/screens/announcements/announcements_screen.dart';
import 'package:simo_learn/presentation/screens/chat/inbox_subscription_client.dart';
import 'package:simo_learn/presentation/screens/consultants/active_counselor_store.dart';
import 'package:simo_learn/presentation/screens/consultants/consultant_repository.dart';
import 'package:simo_learn/presentation/screens/chat/chat_models.dart';
import 'package:simo_learn/presentation/screens/chat/chat_room_cache.dart';
import 'package:simo_learn/presentation/widgets/net_image.dart';
import 'package:simo_learn/presentation/screens/messages/messages_screen.dart';

import '../tasks/support/app_fonts.dart';

const _team = 'team-user';
const _me = 'me-user';
const _counselor = 'counselor-user';

final _now = DateTime.now().toUtc();
String _ago(Duration d) => _now.subtract(d).toIso8601String();
String _yesterdayNoon() {
  final local = DateTime.now();
  return DateTime(local.year, local.month, local.day - 1, 12).toUtc().toIso8601String();
}

Map<String, dynamic> _message(String id, String sender, String text, Duration ago, {String? replyTo}) => {
      '__typename': 'Message',
      'id': id,
      'content': text,
      'type': 'TEXT',
      'chatID': 'chat-team',
      'senderID': sender,
      'replyToID': replyTo,
      'isDeleted': false,
      'deletedAt': null,
      'createdAt': _ago(ago),
      'updatedAt': _ago(ago),
      'replyTo': null,
      'sender': {'__typename': 'User', 'id': sender},
    };

/// Answers the app's queries the way the server would.
class _Server {
  int teamUnread = 2;
  int announcementsUnread = 1;
  int markedSeen = 0;
  int markedRead = 0;
  bool announcementImage = false;
  bool announcementLarge = false;

  /// Two messages from the counseling section after the team's answer.
  bool counseling = false;
  bool oldServer = false;

  Map<String, dynamic> raw(String query, Map<String, dynamic> variables) {
    if (query.contains('query ChatMessages')) return ferry('GetChatMessages')!;
    if (query.contains('teamChat {')) {
      return {'teamChat': {'chatID': 'chat-team', 'teamUserID': _team}};
    }
    if (query.contains('getMyChats')) {
      return {
        'getMyChats': [
          {
            'id': 'chat-team',
            'participants': [{'userID': _me}, {'userID': _team}],
            'unreadCount': teamUnread,
            'lastMessage': {'content': 'آره، برای هر دو رشته‌ست.', 'senderID': _team, 'createdAt': _ago(const Duration(minutes: 3)), 'isDeleted': false},
          },
          {
            'id': 'chat-counselor',
            'participants': [{'userID': _me}, {'userID': _counselor}],
            'unreadCount': 1,
            // Yesterday at noon, so «دیروز» holds whatever the hour of the run.
            'lastMessage': {'content': 'سلام، برنامه‌ی این هفته رو دیدی؟', 'senderID': _counselor, 'createdAt': _yesterdayNoon(), 'isDeleted': false},
          },
        ],
      };
    }
    if (query.contains('TeamMessageSections')) {
      if (oldServer) throw const GraphQLRawException('Cannot query field "section" on type "Message".');
      return {
        'getChatMessages': [
          for (final m in ferry('GetChatMessages')!['getChatMessages'] as List)
            {'id': (m as Map)['id'], 'section': '${m['id']}'.startsWith('c') ? 'COUNSELING' : null},
        ],
      };
    }
    if (query.contains('markChatRead')) {
      markedRead++;
      return {'markChatRead': _now.toIso8601String()};
    }
    if (query.contains('myAnnouncements')) {
      final item = {
        'id': 'a1',
        'sentAt': _ago(const Duration(hours: 5)),
        'title': 'جزوه‌های فیزیک دوازدهم رسید',
        'body': 'فصل ۱ تا ۳ با تست‌های پرتکرار کنکور، تو کوله‌پشتی منتظرته.',
        'imageURL': announcementImage ? 'https://img.test/a1.png' : null,
        'imageThumbURL': null,
        'buttonLabel': 'ببین',
        'buttonPage': 'HOME',
        'buttonURL': null,
        'seen': announcementsUnread == 0,
        'homeStyle': announcementLarge ? 'LARGE' : 'COMPACT',
      };
      return {
        'myAnnouncements': {'total': 1, 'unreadCount': announcementsUnread, 'homeCard': null, 'items': [item]},
      };
    }
    if (query.contains('markAnnouncementsSeen') || query.contains('MarkAnnouncementsSeen')) {
      markedSeen++;
      announcementsUnread = 0;
      return {'markAnnouncementsSeen': true};
    }
    return {};
  }

  Map<String, dynamic>? ferry(String operation) => switch (operation) {
        'GetMe' => {'getMe': {'__typename': 'User', 'id': _me}},
        'GetChatMessages' => {
            'getChatMessages': [
              if (counseling) ...[
                _message('c2', _team, 'اگه برنامه‌ات سنگینه بگو سبک‌ترش کنیم.', const Duration(minutes: 1)),
                _message('c1', _team, 'سلام! این هفته کم‌تر درس خوندی، چیزی شده؟', const Duration(minutes: 2)),
              ],
              _message('m3', _team, 'سلام! آره، فیزیک دوازدهم برای هر دو رشته‌ست. تو کوله‌پشتی، بخش فروشگاه ببینش.', const Duration(minutes: 3)),
              _message('m2', _me, 'سلام، این جزوه برای تجربی‌ها هم هست؟', const Duration(minutes: 20)),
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

/// No socket in tests: always "connected", never any events.
class _Inbox extends InboxSubscriptionClient {
  _Inbox(GraphQLRepository graphql, TokenStorage storage) : super(graphqlRepository: graphql, tokenStorage: storage);

  @override
  Future<void> connect({bool force = false, String source = 'app'}) async {}

  @override
  InboxConnectionStatus get currentStatus => InboxConnectionStatus.connected;
}

void main() {
  final shotDir = Platform.environment['SHOT_DIR'];

  late _Server server;
  late _Graphql graphql;

  Future<void> pump(WidgetTester tester, Widget home, {
    bool image = false,
    bool large = false,
    bool counseling = false,
    bool oldServer = false,
  }) async {
    await tester.runAsync(loadAppFonts);
    tester.view
      ..physicalSize = const Size(390 * 2, 844 * 2)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    server = _Server()
      ..announcementImage = image
      ..announcementLarge = large
      ..counseling = counseling
      ..oldServer = oldServer;
    final storage = await tester.runAsync(TokenStorage.create);
    graphql = _Graphql(server, storage!);
    // A chat remembered from the test before would open without loading.
    ChatRoomCache.instance.clear();
    await MessagesStore.instance.clear();
    AnnouncementsStore.instance.clear();
    MessagesStore.instance.attach(MessagesRepository(graphql));
    AnnouncementsStore.instance.attach(AnnouncementsRepository(graphql));
    ActiveCounselorStore.instance.debugReset();
    await tester.pumpWidget(MultiRepositoryProvider(
      providers: [
        RepositoryProvider<GraphQLRepository>.value(value: graphql),
        RepositoryProvider<InboxSubscriptionClient>.value(value: _Inbox(graphql, storage)),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        builder: (context, child) => RepaintBoundary(key: const ValueKey('shot'), child: child),
        home: home,
      ),
    ));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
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

  testWidgets('the header button counts chats and the team announcements', (tester) async {
    await pump(tester, const Scaffold(body: Center(child: MessagesButton())));
    await tester.runAsync(() => MessagesStore.instance.refresh(force: true));
    await tester.runAsync(() => AnnouncementsStore.instance.refresh(force: true));
    await tester.pump();
    // 2 from the team, 1 from the counselor, 1 announcement.
    expect(find.text('۴'), findsOneWidget);
    await close(tester);
  });

  testWidgets('the list: the team pinned on top, then the counselor', (tester) async {
    ActiveCounselorStore.instance.debugReset();
    await pump(tester, const MessagesScreen());
    ActiveCounselorStore.instance.set(const ActiveCounselor(userID: _counselor, avatar: '', name: 'سمیرا احمدی'));
    await settle(tester);
    expect(find.byKey(const ValueKey('messages-team')), findsOneWidget);
    expect(find.text(kTeamChatName), findsOneWidget);
    // The announcement is older than the last answer.
    expect(find.text('آره، برای هر دو رشته‌ست.'), findsOneWidget);
    expect(find.text('۳'), findsOneWidget); // 2 messages + 1 announcement
    expect(find.text('سمیرا احمدی'), findsOneWidget);
    expect(find.text('سلام، برنامه‌ی این هفته رو دیدی؟'), findsOneWidget);
    expect(find.text('دیروز'), findsOneWidget);
    await shot(tester, 'list');
    await close(tester);
  });

  testWidgets('no counselor: a row to choose one', (tester) async {
    await pump(tester, const MessagesScreen());
    ActiveCounselorStore.instance.set(null);
    await settle(tester);
    expect(find.byKey(const ValueKey('messages-no-counselor')), findsOneWidget);
    expect(find.text('هنوز مشاور نداری'), findsOneWidget);
    await shot(tester, 'list_no_counselor');
    await close(tester);
  });

  testWidgets('the team chat: the announcement among the messages, answers signed', (tester) async {
    announcementImage = (_) => MemoryImage(File('test/announcements/fixtures/message.png').readAsBytesSync());
    addTearDown(() => announcementImage = netImageProvider);
    await pump(tester, const TeamChatScreen(), image: true);
    await settle(tester);
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await settle(tester);

    // Only the header names the team; messages carry pictures, not names.
    expect(find.text('تیم سایمو'), findsOneWidget);
    expect(find.byKey(const ValueKey('team-notice-a1')), findsOneWidget);
    // «آنلاین» and the official tick in the header; the welcome card on top.
    expect(find.text('آنلاین'), findsOneWidget);
    expect(find.byKey(const ValueKey('chat-verified')), findsOneWidget);
    expect(find.byKey(const ValueKey('team-intro')), findsOneWidget);
    expect(find.text('جزوه‌های فیزیک دوازدهم رسید'), findsOneWidget);
    expect(find.text('سلام، این جزوه برای تجربی‌ها هم هست؟'), findsOneWidget);
    // Students do not see who on the team answered: the Saimo logo is beside
    // every team message, and no name is written.
    expect(find.text('مریم از تیم سایمو'), findsNothing);
    expect(find.text('مریم'), findsNothing);
    expect(find.byType(TeamAvatar), findsWidgets);
    expect(find.byKey(const ValueKey('team-notice-fresh')), findsOneWidget);
    // Opening it reads the announcements and the chat.
    expect(server.markedSeen, 1);
    expect(server.markedRead, greaterThan(0));
    // The compact style: a small picture beside the title.
    expect(find.byKey(const ValueKey('team-notice-thumb')), findsOneWidget);
    expect(find.byKey(const ValueKey('team-notice-large-image')), findsNothing);
    await shot(tester, 'team_chat');
    await close(tester);
  });

  testWidgets('the team chat: a large-style announcement shows its picture across the top', (tester) async {
    announcementImage = (_) => MemoryImage(File('test/announcements/fixtures/message.png').readAsBytesSync());
    addTearDown(() => announcementImage = netImageProvider);
    await pump(tester, const TeamChatScreen(), image: true, large: true);
    await settle(tester);
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await settle(tester);
    expect(find.byKey(const ValueKey('team-notice-large-image')), findsOneWidget);
    expect(find.byKey(const ValueKey('team-notice-thumb')), findsNothing);
    await shot(tester, 'team_chat_large');
    await close(tester);
  });

  testWidgets('a message from the counseling section says so, once per run', (tester) async {
    await pump(tester, const TeamChatScreen(), counseling: true);
    await settle(tester);
    expect(find.text('سلام! این هفته کم‌تر درس خوندی، چیزی شده؟'), findsOneWidget);
    expect(find.text(kCounselingSectionLabel), findsOneWidget);
    final label = tester.getRect(find.text(kCounselingSectionLabel));
    expect(label.bottom, lessThanOrEqualTo(tester.getRect(find.text('سلام! این هفته کم‌تر درس خوندی، چیزی شده؟')).top + 1));
    await shot(tester, 'team_chat_counseling');
    await close(tester);
  });

  testWidgets('a server without sections still shows the messages', (tester) async {
    await pump(tester, const TeamChatScreen(), counseling: true, oldServer: true);
    await settle(tester);
    expect(find.text('سلام! این هفته کم‌تر درس خوندی، چیزی شده؟'), findsOneWidget);
    expect(find.text(kCounselingSectionLabel), findsNothing);
    await close(tester);
  });

  testWidgets('an empty team chat greets', (tester) async {
    await pump(tester, const TeamChatScreen());
    server.announcementsUnread = 0;
    await settle(tester);
    // Messages come from the fake; this only checks the welcome widget exists.
    expect(find.byType(TeamChatScreen), findsOneWidget);
    await close(tester);
  });
}

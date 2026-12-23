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
import 'package:simo_learn/features/counselor_exam/counselor_exam.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/chat_outbox.dart';
import 'package:simo_learn/presentation/screens/chat/chat_models.dart';
import 'package:simo_learn/presentation/screens/chat/chat_room_cache.dart';
import 'package:simo_learn/presentation/screens/chat/inbox_subscription_client.dart';
import 'package:simo_learn/presentation/screens/chat/index.dart';
import 'package:simo_learn/presentation/screens/consultants/consultant_repository.dart';
import 'package:simo_learn/presentation/screens/counselor_exam/chat_exam_screen.dart';

import '../tasks/support/app_fonts.dart';

const _me = 'me-user';
const _counselor = 'counselor-user';
const _chat = 'chat-1';
const _examMessage = 'm-exam';

final _now = DateTime.now().toUtc();
String _ago(Duration d) => _now.subtract(d).toIso8601String();

const _label = '📝 آزمون: حرکت با شتاب ثابت\nبرای شرکت در آزمون، سایمو رو به‌روز کن.';

Map<String, dynamic> _message(String id, String sender, String text, Duration ago) => {
      '__typename': 'Message',
      'id': id,
      'content': text,
      'type': 'TEXT',
      'chatID': _chat,
      'senderID': sender,
      'replyToID': null,
      'isDeleted': false,
      'deletedAt': null,
      'createdAt': _ago(ago),
      'updatedAt': _ago(ago),
      'replyTo': null,
      'sender': {'__typename': 'User', 'id': sender},
    };

const _questions = [
  ('متحرکی از حال سکون با شتاب ثابت ۲ متر بر مجذور ثانیه شروع به حرکت می‌کند. سرعت آن پس از ۵ ثانیه چند متر بر ثانیه است؟', ['۵', '۱۰', '۲۰', '۲۵'], 2),
  ('جسمی از ارتفاع ۴۵ متری رها می‌شود. پس از چند ثانیه به زمین می‌رسد؟ (g = ۱۰)', ['۲', '۳', '۴٫۵', '۹'], 2),
  ('خودرویی با سرعت ۲۰ متر بر ثانیه ترمز می‌کند و پس از ۴ ثانیه می‌ایستد. شتاب متوسط آن چند متر بر مجذور ثانیه است؟', ['۵−', '۴−', '۵', '۸۰'], 1),
  ('در نمودار سرعت–زمان، مساحت زیر نمودار چه کمیتی را نشان می‌دهد؟', ['شتاب', 'جابه‌جایی', 'تندی', 'نیرو'], 2),
];

/// A fake server for the exam and the chat around it.
class _Server {
  String state = 'NOT_STARTED';
  List<int> answers = List.filled(_questions.length, 0);
  final saves = <List<int>>[];
  final asked = <String>[];

  Map<String, dynamic> exam() {
    final finished = state == 'FINISHED';
    var right = 0, wrong = 0, blank = 0;
    for (var i = 0; i < _questions.length; i++) {
      if (answers[i] == 0) {
        blank++;
      } else if (answers[i] == _questions[i].$3) {
        right++;
      } else {
        wrong++;
      }
    }
    final n = _questions.length;
    return {
      'attemptID': 'att-1',
      'messageID': _examMessage,
      'title': 'حرکت با شتاب ثابت',
      'questionCount': n,
      'durationMinutes': 12,
      'state': state,
      'startedAt': state == 'NOT_STARTED' ? null : _ago(const Duration(minutes: 3)),
      'deadline': state == 'NOT_STARTED' ? null : _now.add(const Duration(minutes: 9)).toIso8601String(),
      'finishedAt': finished ? _ago(Duration.zero) : null,
      'correct': finished ? right : 0,
      'wrong': finished ? wrong : 0,
      'blank': finished ? blank : 0,
      'percent': finished ? ((3 * right - wrong) * 100 / (3 * n)).round() : null,
      'percentWithoutNegative': finished ? (right * 100 / n).round() : null,
    };
  }

  Map<String, dynamic> run() {
    final finished = state == 'FINISHED';
    return {
      'exam': exam(),
      'counselorName': 'علیرضا یوسفی',
      'questions': [
        for (var i = 0; i < _questions.length; i++)
          {
            'id': 'q$i',
            'text': _questions[i].$1,
            'imageURL': null,
            'options': _questions[i].$2,
            'answer': finished ? _questions[i].$3 : null,
            'explanation': finished && i == 1 ? 'h = ½gt² پس ۴۵ = ۵t² و t = ۳ ثانیه.' : null,
            'chosen': finished ? answers[i] : null,
          },
      ],
      'answers': answers,
      'serverNow': _now.toIso8601String(),
    };
  }

  Map<String, dynamic> raw(String query, Map<String, dynamic> variables) {
    final op = RegExp(r'(?:query|mutation)\s+(\w+)').firstMatch(query)?.group(1) ?? '';
    asked.add(op);
    switch (op) {
      case 'ChatMessages':
        return {
          'getChatMessages': [
            {..._message(_examMessage, _counselor, _label, const Duration(minutes: 1)), 'counselorExam': exam()},
            _message('m1', _counselor, 'این آزمون رو تا امشب بده، بعد با هم غلط‌هات رو مرور می‌کنیم.', const Duration(minutes: 2)),
            _message('m0', _me, 'سلام، فصل ۱ رو تموم کردم.', const Duration(minutes: 20)),
          ],
        };
      case 'ChatExamRun':
        return {'result': run()};
      case 'StartChatExam':
        state = 'IN_PROGRESS';
        return {'result': run()};
      case 'SaveChatExamAnswers':
        answers = List.of((variables['a'] as List).cast<int>());
        saves.add(answers);
        return {'saveChatExamAnswers': true};
      case 'SubmitChatExam':
        answers = List.of((variables['a'] as List).cast<int>());
        state = 'FINISHED';
        return {'result': run()};
      case 'ChatPeerReadAt':
        return {'chatPeerReadAt': null};
      case 'ChatPinned':
        return {'chatPinnedMessage': null};
      case 'MyActiveCounselor':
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

class _Inbox extends InboxSubscriptionClient {
  _Inbox(GraphQLRepository graphql, TokenStorage storage) : super(graphqlRepository: graphql, tokenStorage: storage);

  final controller = StreamController<InboxEvent>.broadcast();

  @override
  Stream<InboxEvent> get events => controller.stream;

  @override
  Stream<InboxConnectionStatus> get status => const Stream.empty();

  @override
  Future<void> connect({bool force = false, String source = 'app'}) async {}

  @override
  InboxConnectionStatus get currentStatus => InboxConnectionStatus.connected;
}

void main() {
  final shotDir = Platform.environment['SHOT_DIR'];
  late _Server server;

  setUp(() {
    ChatOutbox.instance.reset();
    ChatRoomCache.instance.clear();
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.runAsync(loadAppFonts);
    tester.view
      ..physicalSize = const Size(390 * 2, 844 * 2)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    server = _Server();
    final storage = await tester.runAsync(TokenStorage.create);
    final graphql = _Graphql(server, storage!);
    await tester.pumpWidget(MultiRepositoryProvider(
      providers: [
        RepositoryProvider<GraphQLRepository>.value(value: graphql),
        RepositoryProvider<InboxSubscriptionClient>.value(value: _Inbox(graphql, storage)),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        builder: (context, child) => RepaintBoundary(key: const ValueKey('shot'), child: child),
        home: const ChatRoomScreen(
          chatID: _chat,
          currentUserID: _me,
          targetUserID: _counselor,
          title: 'علیرضا یوسفی',
          advisor: ActiveCounselor(userID: _counselor, avatar: '', name: 'علیرضا یوسفی', title: 'مشاور تحصیلی کنکور'),
        ),
      ),
    ));
  }

  Future<void> settle(WidgetTester tester, [int rounds = 10]) async {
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

  test('percent and preview text', () {
    expect(chatExamPercent(42), '۴۲٪');
    expect(chatExamPercent(-4), '\u2066٪۴−\u2069');
    expect(chatExamPreview(_label), '📝 آزمون: حرکت با شتاب ثابت');
    expect(chatExamPreview('سلام'), 'سلام');
    final exam = ChatExam.fromJson(_Server().exam())!;
    expect(exam.state, ChatExamState.notStarted);
    expect(ChatExam.fromJson(exam.toJson())!.title, exam.title);
    final message = ChatMessage.fromJson({..._message('x', _counselor, _label, Duration.zero), 'counselorExam': exam.toJson()});
    expect(message.isEditable, isFalse);
    expect(message.displayText, '📝 آزمون: حرکت با شتاب ثابت');
  });

  testWidgets('student opens the exam from the chat, takes it and sees the result', (tester) async {
    await pump(tester);
    await settle(tester);

    // The card replaces the stand-in text for old app builds.
    expect(find.byType(ChatExamCard), findsOneWidget);
    expect(find.text('حرکت با شتاب ثابت'), findsOneWidget);
    expect(find.textContaining('سایمو رو به‌روز کن'), findsNothing);
    expect(find.text('شروع آزمون'), findsOneWidget);
    await shot(tester, 'app-1-chat-card');

    // Intro: the rules, then start.
    await tester.tap(find.text('شروع آزمون'));
    await settle(tester, 6);
    expect(find.textContaining('نمرهٔ منفی داره'), findsOneWidget);
    await shot(tester, 'app-2-intro');
    await tester.tap(find.text('شروع کن'));
    await settle(tester, 6);
    expect(server.state, 'IN_PROGRESS');
    expect(find.text('۱ از ۴'), findsOneWidget);

    // Q1 right, Q2 wrong, Q3 chosen then cleared (blank), Q4 right.
    await tester.tap(find.text('۱۰'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await shot(tester, 'app-3-question');
    await tester.tap(find.text('بعدی'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('۴٫۵'));
    await tester.tap(find.text('بعدی'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('۵−').first);
    await tester.pump();
    await tester.tap(find.text('۵−').first);
    await tester.tap(find.text('بعدی'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('جابه‌جایی'));
    await settle(tester, 16);
    // The choices were kept on the server on the way.
    expect(server.saves, isNotEmpty);
    expect(server.saves.last, [2, 3, 0, 2]);

    // Last question: finish, confirm.
    await tester.tap(find.text('تمومش کن').first);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('۱ سؤال رو نزدی'), findsOneWidget);
    await tester.tap(find.text('آره، ثبت کن'));
    await settle(tester, 6);
    expect(server.state, 'FINISHED');
    // (3·2 − 1)·100 ÷ 12 = 42; without negative marking 50.
    expect(find.text('۴۲٪'), findsOneWidget);
    expect(find.text('بدون نمرهٔ منفی ۵۰٪ می‌شد'), findsOneWidget);
    expect(find.text('نتیجه برای مشاورت فرستاده شد'), findsOneWidget);
    await shot(tester, 'app-4-result');
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pump(const Duration(milliseconds: 400));
    await shot(tester, 'app-5-review');

    // Back in the chat the card shows the result.
    await tester.tap(find.text('برگرد به گفتگو'));
    await settle(tester, 6);
    expect(find.text('جواب‌ها رو ببین'), findsOneWidget);
    expect(find.text('۲ درست، ۱ غلط، ۱ نزده'), findsOneWidget);
    await shot(tester, 'app-6-chat-done');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}

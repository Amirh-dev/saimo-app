import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/call_message.dart';
import 'package:simo_learn/presentation/screens/chat/attachments/voice_player.dart';
import 'package:simo_learn/presentation/screens/chat/chat_models.dart';

Finder _key(String value) => find.byKey(ValueKey(value));

ChatMessage _message(String content, String status, {Map<String, dynamic>? recording}) => ChatMessage.fromJson({
      'id': 'm1',
      'content': content,
      'type': 'TEXT',
      'chatID': 'c1',
      'senderID': 'u1',
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'updatedAt': '',
      'attachment': recording,
      'call': {'status': status},
    });

ChatMessage _recorded({bool expired = false}) => _message('📞 تماس ضبط شده', 'ENDED', recording: {
      'id': 'a1',
      'kind': 'VOICE',
      'url': expired ? null : 'https://files.test/a1',
      'fileName': 'call.m4a',
      'durationMs': 384000,
      'caption': '📞 تماس ضبط شده',
      'expired': expired,
    });

void main() {
  tearDown(ChatVoicePlayer.resetForTest);

  Future<List<Offset>> pump(WidgetTester tester, ChatMessage message) async {
    final held = <Offset>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: CallMessage(message: message, time: '۱۶:۳۳', highlighted: false, onLongPress: held.add),
      ),
    ));
    return held;
  }

  testWidgets('a recorded call is a card with its length, not a voice note', (tester) async {
    final held = await pump(tester, _recorded());
    expect(find.text('تماس ضبط شده'), findsOneWidget);
    expect(find.text('۶:۲۴'), findsOneWidget);
    expect(find.text('۱۶:۳۳'), findsOneWidget);
    expect(_key('voice-play'), findsOneWidget);
    expect(_key('call-seek'), findsNothing);
    expect(find.byType(VoiceNoteView), findsNothing);

    await tester.longPress(find.text('تماس ضبط شده'));
    expect(held, hasLength(1));
  });

  testWidgets('while it plays it can be moved through and sped up', (tester) async {
    ChatVoicePlayer.instance
      ..currentID = 'a1'
      ..playing = true
      ..position = const Duration(seconds: 96)
      ..duration = const Duration(seconds: 384);
    await pump(tester, _recorded());
    expect(find.text('۱:۳۶'), findsOneWidget);
    expect(_key('call-seek'), findsOneWidget);
    expect(find.text('۱×'), findsOneWidget);
    await tester.tap(_key('voice-speed'));
    await tester.pump();
    expect(find.text('۱٫۵×'), findsOneWidget);
  });

  testWidgets('an old recording says it is gone', (tester) async {
    await pump(tester, _recorded(expired: true));
    expect(find.text('دیگه در دسترس نیست'), findsOneWidget);
    expect(_key('voice-play'), findsNothing);
  });

  testWidgets('a call without a recording is a small line without an emoji', (tester) async {
    await pump(tester, _message('📞 تماس بی‌پاسخ از طرف مشاور', 'MISSED'));
    expect(find.text('تماس بی‌پاسخ از طرف مشاور'), findsOneWidget);
    expect(find.byIcon(IconsaxPlusBold.call_slash), findsOneWidget);

    await pump(tester, _message('📞 تماس صوتی، ۵ دقیقه', 'ENDED'));
    expect(find.text('تماس صوتی، ۵ دقیقه'), findsOneWidget);
    expect(find.byIcon(IconsaxPlusBold.call), findsOneWidget);
  });

  test('messages about calls cannot be edited', () {
    expect(_recorded().isEditable, isFalse);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/team_chat/messages_store.dart';
import 'package:simo_learn/presentation/screens/chat/chat_message_store.dart';
import 'package:simo_learn/presentation/screens/chat/chat_models.dart';

ChatMessage _m(String id, String text, {String? replyTo, Duration ago = Duration.zero, bool deleted = false}) {
  final at = DateTime.now().toUtc().subtract(ago).toIso8601String();
  return ChatMessage(
    id: id,
    content: text,
    type: 'TEXT',
    chatID: 'c',
    senderID: 'me',
    isDeleted: deleted,
    createdAt: at,
    updatedAt: at,
    replyToID: replyTo,
    replyTo: replyTo == null ? null : ChatReplyMessage(id: replyTo, content: 'old', senderID: 'me', createdAt: at),
  );
}

void main() {
  test('an edit event changes the message and the replies quoting it, and adds nothing', () {
    final event = InboxEvent.fromJson({
      '__typename': 'MessageEditedEvent',
      'message': {..._m('a', 'new').toJson(), 'editedAt': '2026-12-20T10:00:00Z'},
    });
    List<ChatMessage> apply(List<ChatMessage> messages) => applyInboxEventToRoom(
          messages: messages,
          activityByUserID: const {},
          event: event,
          chatID: 'c',
        ).messages;
    final next = apply([_m('a', 'old'), _m('b', 'ok', replyTo: 'a')]);
    expect(next.map((m) => m.content), unorderedEquals(['new', 'ok']));
    final edited = next.firstWhere((m) => m.id == 'a'), reply = next.firstWhere((m) => m.id == 'b');
    expect(edited.editedAt, isNotNull);
    expect(reply.replyTo!.content, 'new');
    expect(reply.editedAt, isNull);
    expect([for (final m in apply([_m('b', 'ok')])) m.id], ['b']);
    // A deleted message does not come back.
    expect(apply([_m('a', '', deleted: true)]).single.content, '');
  });

  test('editing is open for 48 hours', () {
    expect(_m('a', 'x', ago: const Duration(hours: 47)).isEditable, isTrue);
    expect(_m('a', 'x', ago: const Duration(hours: 49)).isEditable, isFalse);
    expect(_m('local-1', 'x').isEditable, isFalse);
    expect(_m('a', 'x', deleted: true).isEditable, isFalse);
  });

  test('the messages list follows an edit of the last message only', () {
    final store = MessagesStore.instance;
    addTearDown(() => store.debugChats = const []);
    store.debugChats = const [
      ChatPeek(chatID: 'c', userIDs: ['me', 'x'], unread: 2, lastText: 'old', lastID: 'a'),
    ];
    store.applyEdit(chatID: 'c', messageID: 'z', text: 'other');
    expect(store.chats.single.lastText, 'old');
    store.applyEdit(chatID: 'c', messageID: 'a', text: 'new');
    expect(store.chats.single.lastText, 'new');
    expect(store.chats.single.unread, 2);
  });
}

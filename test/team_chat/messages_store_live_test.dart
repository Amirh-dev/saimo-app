import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/team_chat/messages_store.dart';

void main() {
  final store = MessagesStore.instance;
  final at = DateTime(2026, 12, 8, 10);

  setUp(() => store.debugChats = [
        ChatPeek(chatID: 'c1', userIDs: const ['me', 'coach'], unread: 0, lastText: 'سلام', lastSenderID: 'coach', lastAt: at),
      ]);

  test('a live message updates its chat in the list without asking the server', () {
    final applied = store.applyNewMessage(
      chatID: 'c1',
      senderID: 'coach',
      text: 'برنامهٔ فردا آماده است.',
      at: at.add(const Duration(minutes: 5)),
      fromMe: false,
      viewing: false,
    );
    expect(applied, isTrue);
    final chat = store.chats.single;
    expect(chat.unread, 1);
    expect(chat.lastText, 'برنامهٔ فردا آماده است.');

    // My own message, or one in the chat on screen, is not unread.
    store.applyNewMessage(chatID: 'c1', senderID: 'me', text: 'ممنون', at: at, fromMe: true, viewing: false);
    store.applyNewMessage(chatID: 'c1', senderID: 'coach', text: 'خواهش', at: at, fromMe: false, viewing: true);
    expect(store.chats.single.unread, 1);

    store.markRead('c1');
    expect(store.chats.single.unread, 0);
  });

  test('a chat the list does not have yet asks for the list', () {
    expect(
      store.applyNewMessage(chatID: 'new', senderID: 'x', text: 'سلام', at: at, fromMe: false, viewing: false),
      isFalse,
    );
  });
}

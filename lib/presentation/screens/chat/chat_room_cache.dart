import 'dart:async';

import 'chat_message_store.dart';
import 'chat_models.dart';
import 'inbox_subscription_client.dart';

/// What a chat showed when it was closed, kept so opening it again shows it
/// at once instead of loading everything from the server.
class ChatRoomSnapshot {
  ChatRoomSnapshot({
    required this.myUserID,
    required this.messages,
    required this.pinned,
    required this.messageLabels,
    required this.offset,
    required this.hasMore,
    required this.outgoingSeenReadAt,
    required this.fetchedAt,
    required this.current,
  });

  final String myUserID;
  /// Complete messages, each with its attachment.
  List<ChatMessage> messages;
  ChatMessage? pinned;
  Map<String, String> messageLabels;
  int offset;
  bool hasMore;
  String? outgoingSeenReadAt;

  /// When the newest messages were last fetched from the server (their
  /// file links last 12 hours).
  DateTime fetchedAt;

  /// True while live events have kept it complete since it was saved: the
  /// connection never dropped. Then opening the chat needs no request.
  bool current;

  /// Messages from the other side that arrived while the chat was closed.
  int incoming = 0;
}

/// The chats closed in this app run, kept up to date by the live events
/// (new, edited, deleted, seen, pinned) until they are opened again.
class ChatRoomCache {
  ChatRoomCache._();

  static final ChatRoomCache instance = ChatRoomCache._();

  /// Chats remembered at most; the oldest one goes first.
  static const int keep = 20;

  final _rooms = <String, ChatRoomSnapshot>{};

  /// The chat with each user, by their ID: it never changes, so it is asked
  /// for once per app run.
  final directChats = <String, String>{};
  InboxSubscriptionClient? _client;
  StreamSubscription<InboxEvent>? _events;
  StreamSubscription<InboxConnectionStatus>? _status;

  /// Listens to [client]'s live events (once; again only for a new client).
  void attach(InboxSubscriptionClient client) {
    if (identical(client, _client)) return;
    _client = client;
    unawaited(_events?.cancel());
    unawaited(_status?.cancel());
    _events = client.events.listen(_apply);
    _status = client.status.listen((status) {
      // A gap in the connection may have lost events: the next open asks the
      // server for the latest messages.
      if (status != InboxConnectionStatus.connected) {
        for (final room in _rooms.values) {
          room.current = false;
        }
      }
    });
  }

  ChatRoomSnapshot? operator [](String chatID) => _rooms[chatID];

  void save(String chatID, ChatRoomSnapshot snapshot) {
    snapshot.current = snapshot.current && _client?.currentStatus == InboxConnectionStatus.connected;
    _rooms.remove(chatID);
    _rooms[chatID] = snapshot;
    while (_rooms.length > keep) {
      _rooms.remove(_rooms.keys.first);
    }
  }

  /// Signed out: nothing of this account stays.
  void clear() {
    _rooms.clear();
    directChats.clear();
  }

  void _apply(InboxEvent event) {
    switch (event) {
      case NewMessageInboxEvent(:final message):
        final room = _rooms[message.chatID];
        if (room == null) return;
        room.messages = upsertMessages(room.messages, [message]);
        if (message.senderID != room.myUserID) room.incoming += 1;
      case MessageSeenInboxEvent(:final chatID, :final userID, :final readAt):
        final room = _rooms[chatID];
        if (room == null || userID == room.myUserID) return;
        room.outgoingSeenReadAt = readAt;
        room.messages = markMessagesSeenForSender(room.messages, chatID: chatID, senderID: room.myUserID, readAt: readAt);
      case ChatPinnedInboxEvent(:final chatID, :final message):
        _rooms[chatID]?.pinned = message;
      case MessageEditedInboxEvent(:final message):
        final room = _rooms[message.chatID];
        if (room == null) return;
        room.messages = applyMessageEdit(room.messages, message);
        if (room.pinned?.id == message.id) room.pinned = message;
      case MessageDeletedInboxEvent(:final chatID):
        final room = _rooms[chatID];
        if (room == null) return;
        room.messages = applyInboxEventToRoom(
          messages: room.messages,
          activityByUserID: const {},
          event: event,
          chatID: chatID,
        ).messages;
      default:
        break;
    }
  }
}

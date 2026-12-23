import 'package:simo_learn/features/counselor_exam/counselor_exam.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/data/notifications/active_chat_tracker.dart';
import 'package:simo_learn/features/announcements/announcements_store.dart';

/// The name the team writes under, as the server's team account is called.
const String kTeamChatName = 'تیم سایمو';

/// Above the messages of the team's counseling section.
const String kCounselingSectionLabel = 'پشتیبانی بخش مشاوره';

/// The signed-in user's chat with the Saimo team.
class TeamChatInfo {
  const TeamChatInfo({required this.chatID, required this.teamUserID});

  final String chatID;

  /// The team account; its messages and pushes carry this sender.
  final String teamUserID;
}

/// One of the user's chats, as the message list shows it.
class ChatPeek {
  const ChatPeek({
    required this.chatID,
    required this.userIDs,
    required this.unread,
    this.lastText,
    this.lastSenderID,
    this.lastAt,
    this.lastID,
  });

  final String chatID;

  /// Everyone in it, the user included.
  final List<String> userIDs;
  final int unread;
  final String? lastText;
  final String? lastSenderID;
  final DateTime? lastAt;

  /// The last message's ID, to follow its edits.
  final String? lastID;

  factory ChatPeek.fromJson(Map<String, dynamic> json) {
    final last = json['lastMessage'];
    final lastMap = last is Map<String, dynamic> ? last : null;
    final deleted = lastMap?['isDeleted'] == true;
    return ChatPeek(
      chatID: json['id']?.toString() ?? '',
      userIDs: [
        for (final p in (json['participants'] as List? ?? const []))
          if (p is Map && p['userID'] != null) p['userID'].toString(),
      ],
      unread: (json['unreadCount'] as num?)?.toInt() ?? 0,
      lastText: lastMap == null ? null : (deleted ? 'این پیام حذف شده' : chatExamPreview(lastMap['content']?.toString() ?? '')),
      lastSenderID: lastMap?['senderID']?.toString(),
      lastAt: DateTime.tryParse(lastMap?['createdAt']?.toString() ?? '')?.toLocal(),
      lastID: lastMap?['id']?.toString(),
    );
  }
}

class MessagesRepository {
  MessagesRepository(this._graphql);

  final GraphQLRepository _graphql;

  Future<TeamChatInfo> teamChat() async {
    final data = await _graphql.rawRequest(query: r'''
query TeamChat { teamChat { chatID teamUserID } }
''');
    final team = data['teamChat'] as Map<String, dynamic>;
    return TeamChatInfo(
      chatID: team['chatID'].toString(),
      teamUserID: team['teamUserID'].toString(),
    );
  }

  Future<List<ChatPeek>> chats() async {
    final data = await _graphql.rawRequest(query: r'''
query MessagesList {
  getMyChats(limit: 20) {
    id
    participants { userID }
    unreadCount
    lastMessage { id content senderID createdAt isDeleted }
  }
}
''');
    return [
      for (final chat in (data['getMyChats'] as List? ?? const []))
        if (chat is Map<String, dynamic>) ChatPeek.fromJson(chat),
    ];
  }

  /// What to write above the chat's messages that a part of the team wrote,
  /// by message ID, for one page of them. Students never see which person.
  Future<Map<String, String>> sectionLabels(String chatID, {int limit = 30, int offset = 0}) async {
    final data = await _graphql.rawRequest(
      query: r'''
query TeamMessageSections($chatID: UUID!, $limit: Int, $offset: Int) {
  getChatMessages(chatID: $chatID, limit: $limit, offset: $offset) { id section }
}
''',
      variables: {'chatID': chatID, 'limit': limit, 'offset': offset},
    );
    return {
      for (final m in (data['getChatMessages'] as List? ?? const []))
        if (m is Map && m['section'] == 'COUNSELING') m['id'].toString(): kCounselingSectionLabel,
    };
  }
}

/// The message list's state: the team chat, the user's chats and what is
/// unread, for the header button and «پیام‌ها». Announcements count as team
/// messages.
class MessagesStore extends ChangeNotifier {
  MessagesStore._();

  static final MessagesStore instance = MessagesStore._();

  static const _teamKey = 'team_chat';
  static const _freshFor = Duration(seconds: 30);

  MessagesRepository? _repository;
  TeamChatInfo? _team;
  List<ChatPeek> _chats = const [];
  DateTime? _checkedAt;
  Future<void>? _refreshing;
  bool _restored = false;
  int _session = 0;

  MessagesRepository? get repository => _repository;
  TeamChatInfo? get team => _team;
  List<ChatPeek> get chats => _chats;

  void attach(MessagesRepository repository) {
    _repository ??= repository;
  }

  /// The chat the user has with [userID], if any.
  ChatPeek? chatWith(String? userID) {
    if (userID == null || userID.isEmpty) return null;
    for (final chat in _chats) {
      if (chat.userIDs.contains(userID)) return chat;
    }
    return null;
  }

  ChatPeek? get teamChat => chatWith(_team?.teamUserID);

  /// Unread team messages and announcements.
  int get teamUnread => (teamChat?.unread ?? 0) + AnnouncementsStore.instance.unreadCount;

  /// Everything unread, for the header button.
  int get totalUnread =>
      _chats.fold<int>(0, (sum, chat) => sum + chat.unread) + AnnouncementsStore.instance.unreadCount;

  /// Whether a push or message came from the team.
  Future<bool> isTeam(String? userID) async {
    if (userID == null || userID.isEmpty) return false;
    await _restore();
    return _team?.teamUserID == userID;
  }

  Future<void> refresh({bool force = false}) {
    final repository = _repository;
    if (repository == null) return Future.value();
    final checkedAt = _checkedAt;
    if (!force && checkedAt != null && DateTime.now().difference(checkedAt) < _freshFor) {
      return Future.value();
    }
    return _refreshing ??= _refresh(repository).whenComplete(() => _refreshing = null);
  }

  Future<void> _refresh(MessagesRepository repository) async {
    final session = _session;
    await _restore();
    try {
      final team = _team ?? await repository.teamChat();
      final chats = await repository.chats();
      if (session != _session) return;
      _checkedAt = DateTime.now();
      _chats = chats;
      _setTeam(team);
      notifyListeners();
    } catch (error) {
      debugPrint('Messages lookup failed: $error');
    }
  }

  /// The team chat, asked of the server the first time.
  Future<TeamChatInfo> ensureTeam() async {
    await _restore();
    final known = _team;
    if (known != null) return known;
    final repository = _repository;
    if (repository == null) throw StateError('MessagesStore is not attached');
    final team = await repository.teamChat();
    _setTeam(team);
    notifyListeners();
    return team;
  }

  /// Marks the team chat read here at once (the room tells the server).
  void markTeamRead() {
    final chat = teamChat;
    if (chat != null) markRead(chat.chatID);
  }

  @visibleForTesting
  set debugChats(List<ChatPeek> chats) => _chats = chats;

  /// Marks a chat read here at once (the room tells the server).
  void markRead(String chatID) {
    final chat = _chats.where((c) => c.chatID == chatID).firstOrNull;
    if (chat == null || chat.unread == 0) return;
    _replace(chat, unread: 0);
  }

  /// A live message: its chat's last line and unread count change here,
  /// without asking the server for the whole list. False when the chat is
  /// not in the list yet (then the list has to be fetched).
  bool applyNewMessage({
    required String chatID,
    required String senderID,
    required String text,
    required DateTime at,
    required bool fromMe,
    required bool viewing,
    String? messageID,
  }) {
    final chat = _chats.where((c) => c.chatID == chatID).firstOrNull;
    if (chat == null) return false;
    _replace(
      chat,
      unread: fromMe || viewing ? chat.unread : chat.unread + 1,
      lastText: chatExamPreview(text),
      lastSenderID: senderID,
      lastAt: at,
      lastID: messageID,
    );
    return true;
  }

  /// A live edit: the list shows the new text when it was the last message.
  void applyEdit({required String chatID, required String messageID, required String text}) {
    final chat = _chats.where((c) => c.chatID == chatID).firstOrNull;
    if (chat == null || chat.lastID != messageID) return;
    _replace(chat, lastText: text);
  }

  void _replace(ChatPeek chat, {int? unread, String? lastText, String? lastSenderID, DateTime? lastAt, String? lastID}) {
    _chats = [
      for (final c in _chats)
        c.chatID == chat.chatID
            ? ChatPeek(
                chatID: c.chatID,
                userIDs: c.userIDs,
                unread: unread ?? c.unread,
                lastText: lastText ?? c.lastText,
                lastSenderID: lastSenderID ?? c.lastSenderID,
                lastAt: lastAt ?? c.lastAt,
                lastID: lastID ?? c.lastID,
              )
            : c,
    ];
    notifyListeners();
  }

  void _setTeam(TeamChatInfo team) {
    // Message notifications from the team carry its name.
    ActiveChatTracker.instance.cacheDisplayNames({team.teamUserID: kTeamChatName});
    if (_team?.chatID == team.chatID && _team?.teamUserID == team.teamUserID) return;
    _team = team;
    unawaited(SharedPreferences.getInstance()
        .then((prefs) => prefs.setString(_teamKey, '${team.chatID}|${team.teamUserID}'))
        .catchError((Object _) => false));
  }

  Future<void> _restore() async {
    if (_restored) return;
    _restored = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final parts = prefs.getString(_teamKey)?.split('|');
      if (_team == null && parts != null && parts.length == 2) {
        _team = TeamChatInfo(chatID: parts[0], teamUserID: parts[1]);
        ActiveChatTracker.instance.cacheDisplayNames({parts[1]: kTeamChatName});
      }
    } catch (_) {}
  }

  /// Forgets everything, as on logout.
  Future<void> clear() async {
    _session++;
    // Attached again on the next sign-in.
    _repository = null;
    _team = null;
    _chats = const [];
    _checkedAt = null;
    _refreshing = null;
    _restored = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_teamKey);
    } catch (_) {}
  }
}

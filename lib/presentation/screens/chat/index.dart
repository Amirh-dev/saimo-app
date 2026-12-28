// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:simo_learn/presentation/screens/consultants/active_counselor_store.dart';
import 'package:simo_learn/features/team_chat/messages_store.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/data/notifications/active_chat_tracker.dart';
import 'package:simo_learn/data/notifications/notification_service.dart';
import 'package:simo_learn/presentation/screens/chat/advisor_widgets.dart';
import 'package:simo_learn/presentation/screens/consultants/consultant_models.dart';
import 'package:simo_learn/presentation/screens/consultants/consultant_repository.dart';
import 'package:simo_learn/presentation/screens/consultants/counseling_screen.dart';
import 'package:simo_learn/presentation/screens/consultants/my_review.dart';
import 'package:simo_learn/features/calls/call_store.dart';
import 'package:simo_learn/presentation/screens/calls/call_actions.dart';
import 'package:simo_learn/presentation/screens/calls/call_host.dart';
import 'package:simo_learn/presentation/screens/calls/call_peer.dart';
import 'package:simo_learn/presentation/widgets/_widgets.dart';
import 'package:simo_learn/presentation/widgets/app_page_transitions.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_icons/solar_icons.dart';

import 'package:simo_learn/presentation/screens/counselor_exam/chat_exam_screen.dart';
import 'attachments/attach_sheet.dart';
import 'attachments/attachment_views.dart';
import 'attachments/call_message.dart';
import 'attachments/chat_composer.dart';
import 'attachments/chat_media_api.dart';
import 'attachments/chat_notices.dart';
import 'attachments/chat_outbox.dart';
import 'attachments/chat_room_bars.dart';
import 'attachments/photo_editor.dart';
import 'attachments/voice_player.dart';
import 'attachments/voice_recorder.dart';
import 'chat_message_store.dart';
import 'chat_models.dart';
import 'chat_repository.dart';
import 'chat_room_cache.dart';
import 'inbox_subscription_client.dart';

/// The chat is, for now, a direct line to the student's advisor. It opens
/// straight into that conversation; before an advisor is chosen it explains
/// what the chat is for and offers to choose one.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, this.initialChatUserID});

  /// When set (e.g. opened from a message notification tap) and the student
  /// has no active advisor any more, the conversation with this user opens
  /// instead, so the tap still leads to the message.
  final String? initialChatUserID;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

enum _AdvisorChatPhase { loading, error, noAccess, noAdvisor, ready }

/// The advisor chat as it was last shown, so opening it again shows the
/// chat at once instead of asking three questions first.
({
  String me,
  ActiveCounselor? advisor,
  String target,
  String chatID,
  DateTime at
})? _lastAdvisorChat;

class _ChatScreenState extends State<ChatScreen> {
  late final ChatRepository _chatRepository;
  late final ConsultantRepository _consultantRepository;

  var _phase = _AdvisorChatPhase.loading;
  ActiveCounselor? _advisor;
  String? _currentUserID;
  String? _targetUserID;
  String? _chatID;
  String? _error;
  Future<void>? _loading;

  @override
  void initState() {
    super.initState();
    final graphql = context.read<GraphQLRepository>();
    _chatRepository = ChatRepository(graphql);
    _consultantRepository = ConsultantRepository(graphql);
    final last = _lastAdvisorChat;
    if (last != null && last.me == ActiveChatTracker.instance.currentUserID) {
      _currentUserID = last.me;
      _advisor = last.advisor;
      _targetUserID = last.target;
      _chatID = last.chatID;
      _phase = _AdvisorChatPhase.ready;
      ActiveChatTracker.instance.openConversation(last.target);
      // A changed advisor shows up after a while; check quietly then.
      if (DateTime.now().difference(last.at) > const Duration(minutes: 5)) {
        WidgetsBinding.instance
            .addPostFrameCallback((_) => _load(silent: true));
      }
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    if (_phase == _AdvisorChatPhase.ready) {
      ActiveChatTracker.instance.closeConversation();
    }
    super.dispose();
  }

  /// Finds the advisor and their conversation. [silent] keeps what is shown
  /// while it loads, and only switches when the answer changed.
  Future<void> _load({bool silent = false}) {
    return _loading ??=
        _loadOnce(silent: silent).whenComplete(() => _loading = null);
  }

  Future<void> _loadOnce({required bool silent}) async {
    if (!silent) {
      setState(() {
        _phase = _AdvisorChatPhase.loading;
        _error = null;
      });
    }

    try {
      final currentUserID =
          _currentUserID ?? await _chatRepository.getCurrentUserID();
      final advisor = await _consultantRepository.fetchMyActiveCounselor();
      ActiveCounselorStore.instance.set(advisor);
      final fallback = widget.initialChatUserID;
      final targetUserID = advisor?.userID ??
          (fallback != null && fallback.isNotEmpty ? fallback : null);

      if (targetUserID == null) {
        if (!mounted) return;
        _leaveConversation();
        setState(() {
          _currentUserID = currentUserID;
          _advisor = null;
          _phase = _AdvisorChatPhase.noAdvisor;
        });
        return;
      }

      _cacheForNotifications(currentUserID, targetUserID, advisor);
      final chatID = targetUserID == _targetUserID && _chatID != null
          ? _chatID!
          : await _chatRepository.createDirectChat(targetUserID);
      if (!mounted) return;
      // Message notifications from the advisor pause while they are on screen.
      ActiveChatTracker.instance.openConversation(targetUserID);
      _lastAdvisorChat = (
        me: currentUserID,
        advisor: advisor,
        target: targetUserID,
        chatID: chatID,
        at: DateTime.now()
      );
      setState(() {
        _currentUserID = currentUserID;
        _advisor = advisor;
        _targetUserID = targetUserID;
        _chatID = chatID;
        _phase = _AdvisorChatPhase.ready;
      });
    } catch (error) {
      if (!mounted || silent) return;
      setState(() {
        _error = _friendlyError(error);
        _phase = isCounselingAccessDenied(error)
            ? _AdvisorChatPhase.noAccess
            : _AdvisorChatPhase.error;
      });
    }
  }

  void _leaveConversation() {
    if (_phase == _AdvisorChatPhase.ready) {
      ActiveChatTracker.instance.closeConversation();
    }
  }

  /// Feeds the global notification tracker so message notifications can name
  /// the advisor.
  void _cacheForNotifications(
    String currentUserID,
    String targetUserID,
    ActiveCounselor? advisor,
  ) {
    ActiveChatTracker.instance.currentUserID = currentUserID;
    final name = advisor?.name ?? advisor?.username;
    if (name != null) {
      ActiveChatTracker.instance.cacheDisplayNames({targetUserID: name});
    }
  }

  Future<void> _browseAdvisors() async {
    final wasReady = _phase == _AdvisorChatPhase.ready;
    if (wasReady) ActiveChatTracker.instance.closeConversation();
    await context.to(const CounselingScreen());
    if (!mounted) return;
    if (wasReady && _targetUserID != null) {
      ActiveChatTracker.instance.openConversation(_targetUserID!);
    }
    unawaited(_load(silent: true));
  }

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (_phase == _AdvisorChatPhase.ready) {
      child = ChatRoomScreen(
        key: ValueKey(_chatID),
        chatID: _chatID!,
        currentUserID: _currentUserID,
        targetUserID: _targetUserID,
        title: _advisor?.name ?? _advisor?.username,
        advisor: _advisor,
        onBrowseAdvisors: _browseAdvisors,
      );
    } else {
      child = Directionality(
        key: ValueKey(_phase),
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: AppColors.gray1,
          body: SafeArea(
            child: Column(
              children: [
                const _AdvisorTopBar(),
                Expanded(child: _buildBody()),
              ],
            ),
          ),
        ),
      );
    }

    return AnimatedSwitcher(
      duration: AppMotion.push,
      switchInCurve: AppMotion.settle,
      switchOutCurve: Curves.easeIn,
      child: child,
    );
  }

  Widget _buildBody() {
    switch (_phase) {
      case _AdvisorChatPhase.error:
        return _ChatStateView(
          icon: SolarIconsOutline.dangerTriangle,
          title: 'اتصال برقرار نشد',
          subtitle: _error ?? '',
          actionText: 'تلاش دوباره',
          onAction: _load,
        );
      case _AdvisorChatPhase.noAccess:
        return const _ChatStateView(
          icon: SolarIconsOutline.lockKeyhole,
          title: kCounselingNoAccessTitle,
          subtitle: kCounselingNoAccessMessage,
        );
      case _AdvisorChatPhase.noAdvisor:
        return AdvisorIntroView(onChoose: _browseAdvisors);
      case _AdvisorChatPhase.loading:
      case _AdvisorChatPhase.ready:
        return const Center(child: CircularProgressIndicator.adaptive());
    }
  }
}

/// Something shown in a chat's timeline that is not a chat message (a team
/// announcement), placed by its time among the messages.
class ChatTimelineItem {
  const ChatTimelineItem(
      {required this.id, required this.at, required this.builder});

  final String id;
  final DateTime at;
  final WidgetBuilder builder;
}

/// What a chat with the Saimo team adds to a plain chat room.
class ChatRoomExtras {
  const ChatRoomExtras({
    this.avatar,
    this.subtitle,
    this.hintText,
    this.timeline = const [],
    this.messageLabels,
    this.empty,
    this.incomingAvatar,
    this.online = false,
    this.verified = false,
    this.intro,
  });

  /// Always shown as online (the team), with a green dot.
  final bool online;

  /// The official account's blue tick beside the name.
  final bool verified;

  /// At the very top of the conversation, above the oldest message.
  final Widget? intro;

  /// A picture beside incoming messages.
  final Widget Function()? incomingAvatar;

  /// In place of the advisor's photo.
  final Widget? avatar;

  /// Under the title while connected, in place of presence.
  final String? subtitle;
  final String? hintText;
  final List<ChatTimelineItem> timeline;

  /// A line above some incoming messages, by message ID (the part of the team
  /// that wrote it), for one page of messages; asked again as messages come.
  final Future<Map<String, String>> Function({int limit, int offset})?
      messageLabels;

  /// Shown with no messages and nothing in [timeline].
  final Widget? empty;
}

class ChatRoomScreen extends StatefulWidget {
  const ChatRoomScreen({
    super.key,
    required this.chatID,
    this.currentUserID,
    this.targetUserID,
    this.title,
    this.advisor,
    this.onBrowseAdvisors,
    this.extras,
    this.initialUnread,
  });

  final ChatRoomExtras? extras;

  /// Unread messages when opened; read from the messages list when null.
  final int? initialUnread;

  final String chatID;
  final String? currentUserID;
  final String? targetUserID;
  final String? title;

  /// The student's advisor, when this is their conversation.
  final ActiveCounselor? advisor;

  /// Opens the list of advisors, offered from the advisor's sheet.
  final VoidCallback? onBrowseAdvisors;

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen>
    with WidgetsBindingObserver {
  static const int _pageSize = 30;

  late final ChatRepository _chatRepository;
  late final InboxSubscriptionClient _inboxClient;
  late final ScrollController _scrollController;
  late final TextEditingController _messageController;
  StreamSubscription<InboxEvent>? _eventSubscription;
  StreamSubscription<InboxConnectionStatus>? _statusSubscription;

  var _messages = <ChatMessage>[];
  var _activityByUserID = <String, UserActivity>{};
  var _connectionStatus = InboxConnectionStatus.idle;
  // What the UI actually shows. Stays optimistic ("connected") until a real
  // disconnection persists, so routine/transient reconnects never flash the
  // "در حال اتصال" message.
  var _displayConnectionStatus = InboxConnectionStatus.connected;
  Timer? _connectionDebounce;
  Timer? _targetViewingChatTimer;
  ChatMessage? _replyingTo;

  /// My message whose text is in the box to be changed.
  ChatMessage? _editing;

  /// What was being typed when the edit began; back in the box after it.
  String _draftBeforeEdit = '';
  bool _savingEdit = false;
  final _composerFocus = FocusNode();
  String? _selectedMessageID;
  String? _currentUserID;
  String? _error;
  int _offset = 0;
  bool _isLoading = true;
  bool _isLoadingOlder = false;
  bool _isSyncingLatest = false;
  bool _isTargetViewingChat = false;
  bool _hasMore = true;
  bool _isSending = false;
  String? _outgoingSeenReadAt;
  Future<void>? _markReadFuture;
  bool _markReadAgain = false;
  var _messageLabels = <String, String>{};
  Timer? _messageLabelsDebounce;

  // Photos, voice notes and files.
  late final ChatMediaApi _media;

  /// The outbox items whose bubbles this screen shows, as last shown.
  final _outboxShown = <String, ChatMessage>{};

  ChatMessage? _pinned;
  Timer? _typingTimer;
  bool _otherTyping = false;

  bool _searching = false;
  late final TextEditingController _searchController;
  Timer? _searchDebounce;
  bool _searchLoading = false;
  String _searchQuery = '';
  var _searchHits = <String>[];
  int _searchIndex = 0;

  final _messageKeys = <String, GlobalKey>{};
  String? _flashID;
  Timer? _flashTimer;
  int _jumpToken = 0;

  Timer? _draftDebounce;
  bool _restoringDraft = false;

  /// Unread messages when the chat opened, for the «پیام تازه» line.
  int _initialUnread = 0;

  /// When the newest messages were last fetched from the server; their file
  /// links last 12 hours. Null until a fetch succeeded.
  DateTime? _fetchedAt;
  DateTime? _pausedAt;
  bool _unreadPlaced = false;
  String? _unreadAnchorID;

  static const Duration _connectionGrace = Duration(seconds: 3);
  static const Duration _typingShownFor = Duration(seconds: 5);

  /// The student's review of their advisor (advisor chat only).
  MyReviewController? _myReview;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _chatRepository = ChatRepository(context.read<GraphQLRepository>());
    final advisorProfileID = widget.advisor?.profileID;
    if (advisorProfileID != null) {
      _myReview = MyReviewController(
        repository: ConsultantRepository(context.read<GraphQLRepository>()),
        counselorProfileID: advisorProfileID,
      )..load();
    }
    _inboxClient = context.read<InboxSubscriptionClient>();
    _connectionStatus = _inboxClient.currentStatus;
    _scrollController = ScrollController()..addListener(_handleScroll);
    _messageController = TextEditingController()..addListener(_saveDraftSoon);
    _searchController = TextEditingController()..addListener(_onSearchChanged);
    _media = ChatMediaApi(context.read<GraphQLRepository>());
    // Uploads started before the chat was last closed are still going.
    _messages = _mergeOutbox(_messages, failures: []);
    ChatOutbox.instance.addListener(_onOutbox);
    _currentUserID = widget.currentUserID;
    _initialUnread = widget.initialUnread ??
        MessagesStore.instance.chatWith(widget.targetUserID)?.unread ??
        0;
    ChatRoomCache.instance.attach(_inboxClient);
    final restored = _restore();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startInboxSubscription();
      _loadDraft();
      // Reads made while the chat was closed: a remembered chat followed them
      // by event unless the connection dropped; otherwise ask the server.
      if (restored == null || !restored.current) _loadPeerReadAt();
      if (restored == null) {
        _loadInitial();
        _loadPinned();
        return;
      }
      // Shown from memory. Ask the server only when the copy may be missing
      // something: the connection dropped, or the file links are getting old.
      if (!restored.current) _loadPinned();
      if (!restored.current || _linksOld) _syncLatestMessages(all: true);
      if (_initialUnread > 0 || restored.incoming > 0 || !restored.current) {
        _markChatRead(source: 'reopen');
        _refreshMessageLabels(soon: false);
      }
    });
    // While this chat is on screen its messages don't notify, and the ones
    // already in the tray are read now.
    if (widget.targetUserID != null) {
      ActiveChatTracker.instance.openConversation(widget.targetUserID);
    }
    _clearNotifications();
  }

  void _clearNotifications() {
    unawaited(NotificationService.instance.clearConversation(
      otherUserID: widget.targetUserID,
      chatID: widget.chatID,
    ));
  }

  /// The chat as it was last closed, if this app run has it.
  ChatRoomSnapshot? _restore() {
    final snap = ChatRoomCache.instance[widget.chatID];
    if (snap == null) return null;
    if (_currentUserID != null && _currentUserID != snap.myUserID) return null;
    _currentUserID = snap.myUserID;
    _messages = upsertMessages(_messages, snap.messages);
    _pinned = snap.pinned;
    _messageLabels = snap.messageLabels;
    _offset = snap.offset;
    _hasMore = snap.hasMore;
    _outgoingSeenReadAt = snap.outgoingSeenReadAt;
    _messages = _applyOutgoingSeenWatermark(_messages);
    _fetchedAt = snap.fetchedAt;
    _isLoading = false;
    return snap;
  }

  /// Keeps what the chat shows for the next time it opens.
  void _remember() {
    final me = _currentUserID;
    if (me == null || _fetchedAt == null) return;
    ChatRoomCache.instance.save(
      widget.chatID,
      ChatRoomSnapshot(
        myUserID: me,
        messages: [
          for (final m in _messages)
            if (!m.isLocal) m
        ],
        pinned: _pinned,
        messageLabels: _messageLabels,
        offset: _offset,
        hasMore: _hasMore,
        outgoingSeenReadAt: _outgoingSeenReadAt,
        fetchedAt: _fetchedAt!,
        current: _error == null,
      ),
    );
  }

  @override
  void dispose() {
    _myReview?.dispose();
    _remember();
    // Read while it was open: the chats list shows it read without asking.
    MessagesStore.instance.markRead(widget.chatID);
    WidgetsBinding.instance.removeObserver(this);
    ChatOutbox.instance.removeListener(_onOutbox);
    if (widget.targetUserID != null) {
      ActiveChatTracker.instance.closeConversation(widget.targetUserID);
    }
    _logChatLive('room listener disposed chatID=${widget.chatID}');
    _eventSubscription?.cancel();
    _statusSubscription?.cancel();
    _connectionDebounce?.cancel();
    _targetViewingChatTimer?.cancel();
    _messageLabelsDebounce?.cancel();
    _typingTimer?.cancel();
    _searchDebounce?.cancel();
    _flashTimer?.cancel();
    _draftDebounce?.cancel();
    unawaited(_saveDraft(
        _editing == null ? _messageController.text : _draftBeforeEdit));
    unawaited(ChatVoicePlayer.instance.stop());
    _scrollController.dispose();
    _messageController.dispose();
    _composerFocus.dispose();
    _searchController.dispose();
    super.dispose();
  }

  /// Applies a raw connection status with a grace period before surfacing a
  /// disconnection to the user, and triggers a resync when the link recovers.
  void _applyConnectionStatus(InboxConnectionStatus status) {
    final wasConnected = _connectionStatus == InboxConnectionStatus.connected;
    _connectionStatus = status;

    if (status == InboxConnectionStatus.connected) {
      _connectionDebounce?.cancel();
      if (_displayConnectionStatus != status) {
        setState(() => _displayConnectionStatus = status);
      }
      if (!wasConnected) {
        _syncLatestMessages();
        _loadPeerReadAt();
      }
      return;
    }

    if (_displayConnectionStatus == InboxConnectionStatus.connected) {
      // Was healthy: wait out the grace period before showing a warning.
      _connectionDebounce?.cancel();
      _connectionDebounce = Timer(_connectionGrace, () {
        if (!mounted) return;
        if (_connectionStatus != InboxConnectionStatus.connected) {
          setState(() => _displayConnectionStatus = _connectionStatus);
        }
      });
    } else if (_displayConnectionStatus != status) {
      // Already showing an issue: keep the detail in sync immediately.
      setState(() => _displayConnectionStatus = status);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _pausedAt ??= DateTime.now();
      return;
    }
    final away = _pausedAt == null
        ? Duration.zero
        : DateTime.now().difference(_pausedAt!);
    _pausedAt = null;
    // The app-level connector forces one socket reconnect on resume. Its next
    // connected status triggers the single NetworkOnly catch-up below.
    _inboxClient.connect(source: 'chat_room');
    _markChatRead(source: 'resume');
    _clearNotifications();
    // A short look at another app changes nothing; after a long pause the
    // pinned message may have changed and file links run out (12 hours).
    if (away < const Duration(minutes: 2)) return;
    if (_linksOld) _syncLatestMessages(all: true);
    _loadPinned();
  }

  Future<void> _loadInitial() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final userID = _currentUserID ?? await _chatRepository.getCurrentUserID();
      if (!mounted) return;
      _currentUserID = userID;
      final page =
          await _media.messages(chatID: widget.chatID, limit: _pageSize);
      if (!mounted) return;
      _fetchedAt = DateTime.now();
      setState(() {
        _messages =
            _applyOutgoingSeenWatermark(upsertMessages(_messages, page));
        _offset = page.length;
        _hasMore = page.length == _pageSize;
        _error = null;
        _isLoading = false;
      });
      _markChatRead(source: 'initial_load');
      _scrollToBottomSoon();
      _refreshMessageLabels(soon: false);
    } catch (error) {
      _handleInitialMessageError(error);
    }
  }

  /// File links last 12 hours: past 6, the shown messages are fetched again.
  bool get _linksOld {
    final at = _fetchedAt;
    return at == null ||
        DateTime.now().difference(at) > const Duration(hours: 6);
  }

  ChatAttachment? _attachmentOf(ChatMessage m) =>
      m.isDeleted ? null : m.attachment;

  /// Opens the exam a counselor sent; the card follows what happens there.
  void _openExam(ChatMessage message) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ChatExamScreen(
        messageID: message.id,
        onChanged: (exam) {
          if (!mounted) return;
          setState(() {
            _messages = [
              for (final m in _messages)
                m.id == message.id ? m.copyWith(counselorExam: exam) : m,
            ];
          });
        },
      ),
    ));
  }

  Future<void> _loadPinned() async {
    try {
      final pinned = await _media.pinnedMessage(widget.chatID);
      if (mounted) setState(() => _pinned = pinned);
    } catch (_) {
      // Older servers have no pinned messages.
    }
  }

  /// Two ticks on what the other side has read, even when that happened
  /// while this chat was closed or the app was off; live reads then come by
  /// MessageSeenEvent.
  Future<void> _loadPeerReadAt() async {
    try {
      final readAt = await _media.peerReadAt(widget.chatID);
      if (!mounted || readAt == null) return;
      final next = _latestReadAt(_outgoingSeenReadAt, readAt);
      if (next == _outgoingSeenReadAt) return;
      setState(() {
        _outgoingSeenReadAt = next;
        _messages = _applyOutgoingSeenWatermark(_messages);
      });
    } catch (_) {
      // Older servers lack chatPeerReadAt: ticks then follow live events only.
    }
  }

  // Drafts: what was typed and not sent stays for the next visit.

  String get _draftKey => 'chat_draft:${widget.chatID}';

  Future<void> _loadDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final draft = prefs.getString(_draftKey);
      if (draft == null || draft.trim().isEmpty || !mounted) return;
      if (_messageController.text.isNotEmpty || _editing != null) return;
      _restoringDraft = true;
      _messageController
        ..text = draft
        ..selection = TextSelection.collapsed(offset: draft.length);
      _restoringDraft = false;
    } catch (_) {}
  }

  void _saveDraftSoon() {
    // An edit is not the chat's draft.
    if (_restoringDraft || _editing != null) return;
    _draftDebounce?.cancel();
    final text = _messageController.text;
    _draftDebounce =
        Timer(const Duration(milliseconds: 400), () => _saveDraft(text));
  }

  Future<void> _saveDraft(String text) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (text.trim().isEmpty) {
        await prefs.remove(_draftKey);
      } else {
        await prefs.setString(_draftKey, text);
      }
    } catch (_) {}
  }

  // Typing.

  void _sendTyping() {
    if (_restoringDraft || _editing != null) return;
    unawaited(_media.typing(widget.chatID).catchError((Object _) {}));
  }

  void _showOtherTyping() {
    _typingTimer?.cancel();
    if (!_otherTyping) setState(() => _otherTyping = true);
    _typingTimer = Timer(_typingShownFor, () {
      if (mounted) setState(() => _otherTyping = false);
    });
  }

  void _hideOtherTyping() {
    _typingTimer?.cancel();
    if (_otherTyping) setState(() => _otherTyping = false);
  }

  /// Asks for the lines above the team's messages (live events lack them).
  void _refreshMessageLabels({bool soon = true, int offset = 0}) {
    final load = widget.extras?.messageLabels;
    if (load == null) return;
    _messageLabelsDebounce?.cancel();
    _messageLabelsDebounce = Timer(
        soon ? const Duration(milliseconds: 600) : Duration.zero, () async {
      try {
        final labels = await load(limit: _pageSize, offset: offset);
        if (mounted)
          setState(() => _messageLabels = {..._messageLabels, ...labels});
      } catch (_) {
        // Labels are a nicety; the messages show without them. Servers before
        // Dec 2026 have none.
      }
    });
  }

  void _handleInitialMessageError(Object error) {
    if (!mounted) return;
    setState(() {
      if (_messages.isEmpty) {
        _error = _friendlyError(error);
      }
      _isLoading = false;
    });
  }

  Future<void> _loadOlderMessages() async {
    if (_isLoadingOlder || !_hasMore || _isLoading) return;
    setState(() => _isLoadingOlder = true);

    try {
      final pageOffset = _offset;
      final olderMessages = await _media.messages(
        chatID: widget.chatID,
        limit: _pageSize,
        offset: pageOffset,
      );
      if (!mounted) return;
      setState(() {
        _messages = _applyOutgoingSeenWatermark(
          upsertMessages(_messages, olderMessages),
        );
        _offset += olderMessages.length;
        _hasMore = olderMessages.length == _pageSize;
        _isLoadingOlder = false;
      });
      _refreshMessageLabels(soon: false, offset: pageOffset);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoadingOlder = false);
      showReToast(context, _friendlyError(error), ReToastType.failed);
    }
  }

  void _startInboxSubscription() {
    _logChatLive('room listener started chatID=${widget.chatID}');
    _eventSubscription = _inboxClient.events.listen((event) {
      if (!mounted) return;
      if (event case NewMessageInboxEvent(:final message)) {
        _logChatLive(
          'event received typename=NewMessageEvent '
          'eventChatID=${message.chatID} currentChatID=${widget.chatID}',
        );
        if (message.chatID != widget.chatID) {
          _logChatLive('ignored event for other chat');
          return;
        }
        if (message.senderID != _currentUserID) {
          _markTargetViewingChat();
          _hideOtherTyping();
        }

        final matchingLocal = findMatchingPendingLocalMessage(
          _messages,
          message,
        );
        final alreadyExists = _messages.any(
          (existingMessage) => existingMessage.id == message.id,
        );
        final beforeCount = _messages.length;
        _logChatLive(
          'applying NewMessageEvent messageId=${message.id} '
          'senderID=${message.senderID}',
        );
        _logChatLive('before count=$beforeCount');
        final shouldScroll = _isNearBottom;
        final result = applyInboxEventToRoom(
          messages: _messages,
          activityByUserID: _activityByUserID,
          event: event,
          chatID: widget.chatID,
        );
        final nextMessages = _applyOutgoingSeenWatermark(result.messages);
        setState(() {
          _messages = nextMessages;
          _activityByUserID = result.activityByUserID;
        });
        _logChatLive('after count=${nextMessages.length}');
        _logChatLive('setState called');
        if (matchingLocal != null) {
          _logChatLive(
            'replaced optimistic localId=${matchingLocal.id} '
            'serverId=${message.id}',
          );
        } else if (alreadyExists) {
          _logChatLive('duplicate serverId=${message.id} updated');
        } else {
          _logChatLive('inserted messageId=${message.id}');
        }
        if (message.senderID != _currentUserID) {
          _markChatRead(source: 'incoming_message');
          _refreshMessageLabels();
        }
        if (shouldScroll) _scrollToBottomSoon();
        return;
      }

      if (event
          case MessageSeenInboxEvent(
            chatID: final eventChatID,
            :final userID,
            :final readAt,
          )) {
        _logChatLive(
          'MessageSeenEvent eventChatID=$eventChatID '
          'currentChatID=${widget.chatID} userID=$userID readAt=$readAt',
        );
        if (eventChatID != widget.chatID) {
          _logChatLive('ignored MessageSeenEvent for other chat');
          return;
        }
        if (userID == widget.targetUserID) {
          _markTargetViewingChat();
        }

        final currentUserID = _currentUserID;
        if (currentUserID == null || currentUserID.isEmpty) {
          _logChatLive(
            'no matching message for MessageSeenEvent '
            'reason=missing_current_user userID=$userID readAt=$readAt',
          );
          return;
        }
        final beforeMessages = _messages;
        final nextReadAt = _latestReadAt(_outgoingSeenReadAt, readAt);
        final nextMessages = markMessagesSeenForSender(
          _messages,
          chatID: widget.chatID,
          senderID: currentUserID,
          readAt: nextReadAt,
        );
        final updatedSeenMessageIDs = _updatedSeenMessageIDs(
          beforeMessages,
          nextMessages,
        );
        setState(() {
          _outgoingSeenReadAt = nextReadAt;
          _messages = nextMessages;
        });
        if (updatedSeenMessageIDs.isEmpty) {
          _logChatLive(
            'no matching message for MessageSeenEvent '
            'userID=$userID readAt=$readAt storedReadAt=$nextReadAt',
          );
        } else {
          for (final messageID in updatedSeenMessageIDs) {
            _logChatLive('updated seen messageId=$messageID');
          }
        }
        return;
      }

      if (event
          case ChatTypingInboxEvent(
            chatID: final typingChatID,
            :final userID
          )) {
        if (typingChatID == widget.chatID && userID != _currentUserID) {
          _showOtherTyping();
        }
        return;
      }

      if (event
          case ChatPinnedInboxEvent(
            chatID: final pinnedChatID,
            :final message
          )) {
        if (pinnedChatID == widget.chatID) setState(() => _pinned = message);
        return;
      }

      if (event case MessageEditedInboxEvent(:final message)) {
        if (message.chatID == widget.chatID) _applyEdited(message);
        return;
      }

      if (event case MessageDeletedInboxEvent(:final messageID)) {
        if (_editing?.id == messageID) _cancelEdit();
        if (_replyingTo?.id == messageID) _replyingTo = null;
      }

      final result = applyInboxEventToRoom(
        messages: _messages,
        activityByUserID: _activityByUserID,
        event: event,
        chatID: widget.chatID,
      );
      setState(() {
        _messages = result.messages;
        _activityByUserID = result.activityByUserID;
      });
    });
    _statusSubscription = _inboxClient.status.listen((status) {
      if (!mounted) return;
      _applyConnectionStatus(status);
    });
    _applyConnectionStatus(_inboxClient.currentStatus);
    _inboxClient.connect(source: 'chat_room');
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 120) {
      _loadOlderMessages();
    }
  }

  Future<void> _sendMessage({ChatMessage? retryMessage}) async {
    final userID = _currentUserID;
    final rawContent = retryMessage?.content ?? _messageController.text;
    final content = rawContent.trim();
    if (userID == null || content.isEmpty || _isSending) return;

    final localID =
        retryMessage?.id ?? 'local-${DateTime.now().microsecondsSinceEpoch}';
    final composingReply = _replyingTo;
    final replyToID = retryMessage?.replyToID ?? composingReply?.id;
    final replyPreview = retryMessage?.replyTo ??
        (composingReply == null
            ? null
            : ChatReplyMessage(
                id: composingReply.id,
                content: composingReply.content,
                senderID: composingReply.senderID,
                createdAt: composingReply.createdAt,
              ));
    final localMessage = retryMessage ??
        ChatMessage(
          id: localID,
          content: content,
          type: 'TEXT',
          chatID: widget.chatID,
          senderID: userID,
          replyToID: replyToID,
          isDeleted: false,
          createdAt: DateTime.now().toUtc().toIso8601String(),
          updatedAt: DateTime.now().toUtc().toIso8601String(),
          replyTo: replyPreview,
          sender: ChatUser(id: userID),
          isSending: true,
        );

    setState(() {
      _isSending = true;
      _messages = upsertMessages(removeLocalMessage(_messages, localID), [
        localMessage.copyWith(isSending: true, isFailed: false),
      ]);
      if (retryMessage == null) {
        _messageController.clear();
        _replyingTo = null;
      }
    });
    _scrollToBottomSoon();

    try {
      final sentMessage = await _chatRepository.sendMessage(
        chatID: widget.chatID,
        content: content,
        replyToID: replyToID,
      );
      if (!mounted) return;
      setState(() {
        _messages = _applyOutgoingSeenWatermark(replaceLocalMessage(
          _messages,
          localID: localID,
          serverMessage: sentMessage,
        ));
        _isSending = false;
      });
      _scrollToBottomSoon();
    } catch (error) {
      if (!mounted) return;
      if (_isCommittedTransactionError(error)) {
        await Future<void>.delayed(const Duration(milliseconds: 450));
        if (!mounted) return;
        final isStillPending = _messages.any(
          (message) => message.id == localID && message.isSending,
        );
        setState(() {
          if (isStillPending) {
            _messages = markMessageFailed(_messages, localID);
          }
          _isSending = false;
        });
        if (isStillPending) {
          showReToast(
            context,
            'تأیید ارسال پیام دریافت نشد.',
            ReToastType.failed,
          );
        }
        return;
      }
      setState(() {
        _messages = markMessageFailed(_messages, localID);
        _isSending = false;
      });
      showReToast(context, _friendlyError(error), ReToastType.failed);
    }
  }

  /// Fetches the newest messages again, quietly; with [all], every message
  /// shown (up to 100), so their file links are fresh too.
  Future<void> _syncLatestMessages({bool all = false}) async {
    if (_isLoading || _isSyncingLatest) return;
    _isSyncingLatest = true;
    final shouldScroll = _isNearBottom;
    try {
      final latestMessages = await _media.messages(
        chatID: widget.chatID,
        limit: all ? math.min(math.max(_offset, _pageSize), 100) : _pageSize,
      );
      if (!mounted) return;
      _fetchedAt = DateTime.now();
      setState(() {
        _messages = _applyOutgoingSeenWatermark(
          upsertMessages(_messages, latestMessages),
        );
        _offset = math.max(_offset, latestMessages.length);
        _hasMore = latestMessages.length >= _pageSize || _hasMore;
      });
      if (shouldScroll) _scrollToBottomSoon();
    } catch (_) {
      // The foreground subscription will retry separately; this sync is best effort.
    } finally {
      _isSyncingLatest = false;
    }
  }

  List<ChatMessage> _applyOutgoingSeenWatermark(
    List<ChatMessage> messages,
  ) {
    final currentUserID = _currentUserID;
    final readAt = _outgoingSeenReadAt;
    if (currentUserID == null || currentUserID.isEmpty || readAt == null) {
      return messages;
    }
    return markMessagesSeenForSender(
      messages,
      chatID: widget.chatID,
      senderID: currentUserID,
      readAt: readAt,
    );
  }

  void _markTargetViewingChat() {
    if (widget.targetUserID == null || widget.targetUserID!.isEmpty) return;
    _targetViewingChatTimer?.cancel();
    if (!_isTargetViewingChat) {
      setState(() => _isTargetViewingChat = true);
    }
    _targetViewingChatTimer = Timer(const Duration(seconds: 45), () {
      if (!mounted) return;
      setState(() => _isTargetViewingChat = false);
    });
  }

  void _markChatRead({required String source}) {
    if (!mounted || _currentUserID == null) return;
    if (_markReadFuture != null) {
      _markReadAgain = true;
      _logChatLive('markChatRead queued source=$source');
      return;
    }

    _logChatLive('markChatRead started source=$source chatID=${widget.chatID}');
    late final Future<void> future;
    future = _chatRepository.markChatRead(chatID: widget.chatID).then((readAt) {
      _logChatLive('markChatRead completed source=$source readAt=$readAt');
    }).catchError((Object error) {
      _logChatLive(
        'markChatRead failed source=$source '
        'error=${error.runtimeType}',
      );
    }).whenComplete(() {
      if (_markReadFuture == future) {
        _markReadFuture = null;
      }
      if (!mounted || !_markReadAgain) return;
      _markReadAgain = false;
      _markChatRead(source: 'queued');
    });
    _markReadFuture = future;
  }

  // Replying and editing, as in Telegram.

  void _focusComposer() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _composerFocus.requestFocus();
    });
  }

  void _startReply(ChatMessage message) {
    if (_savingEdit) return;
    _cancelEdit();
    setState(() => _replyingTo = message);
    _focusComposer();
  }

  void _startEdit(ChatMessage message) {
    if (_savingEdit) return;
    if (_editing == null) {
      _draftBeforeEdit = _messageController.text;
      // Typed less than a moment ago: keep it before the box changes.
      _draftDebounce?.cancel();
      unawaited(_saveDraft(_draftBeforeEdit));
    }
    final text = _displayTextOf(message);
    setState(() {
      _editing = message;
      _replyingTo = null;
    });
    _messageController.value = TextEditingValue(
        text: text, selection: TextSelection.collapsed(offset: text.length));
    _focusComposer();
  }

  void _cancelEdit() {
    if (_editing == null) return;
    final draft = _draftBeforeEdit;
    _draftBeforeEdit = '';
    // Still marked as restoring: the draft coming back is not typing.
    _restoringDraft = true;
    setState(() => _editing = null);
    _messageController.value = TextEditingValue(
        text: draft, selection: TextSelection.collapsed(offset: draft.length));
    _restoringDraft = false;
  }

  Future<void> _saveEdit() async {
    final target = _editing;
    final text = _messageController.text.trim();
    if (target == null || _savingEdit) return;
    if (text.isEmpty && target.attachment == null) return;
    if (text == _displayTextOf(target).trim()) return _cancelEdit();
    _savingEdit = true;
    try {
      final edited = await _media.edit(target.id, text);
      if (!mounted) return;
      _applyEdited(edited);
      if (_editing?.id == target.id) _cancelEdit();
    } catch (error) {
      if (!mounted) return;
      // The text stays in the box for another try.
      showReToast(
        context,
        error.toString().contains('too old')
            ? 'بیشتر از ۴۸ ساعت از این پیام گذشته و دیگه نمی‌شه ویرایشش کرد.'
            : 'ویرایش پیام ناموفق بود. دوباره امتحان کن.',
        ReToastType.failed,
      );
    } finally {
      _savingEdit = false;
    }
  }

  void _applyEdited(ChatMessage edited) {
    setState(() {
      _messages = applyMessageEdit(_messages, edited);
      if (_pinned?.id == edited.id) _pinned = edited;
    });
  }

  /// Whose words a reply quotes.
  String _nameOf(String senderID) =>
      senderID == _currentUserID ? 'خودت' : (widget.title ?? 'مشاورت');

  /// The photo of a quoted message, when the message is loaded.
  ChatAttachment? _quotedPhoto(String id) {
    for (final m in _messages) {
      if (m.id == id) return _attachmentOf(m);
    }
    return null;
  }

  Future<void> _deleteMessage(ChatMessage message) async {
    try {
      final deletedMessage = await _chatRepository.deleteMessage(message.id);
      if (!mounted) return;
      setState(() {
        _messages = upsertMessages(_messages, [deletedMessage]);
      });
    } catch (error) {
      if (!mounted) return;
      showReToast(context, _friendlyError(error), ReToastType.failed);
    }
  }

  Future<void> _confirmDeleteMessage(ChatMessage message) async {
    final shouldDelete = await showReModalBottomSheet<bool>(
      context: context,
      builder: (context) => _DeleteMessageSheet(message: message),
    );
    if (shouldDelete == true) {
      await _deleteMessage(message);
    }
  }

  Future<void> _copyMessage(ChatMessage message) async {
    if (message.isDeleted) return;
    final text = _displayTextOf(message);
    if (text.trim().isEmpty) return;

    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    showReToast(context, 'پیام کپی شد', ReToastType.success);
  }

  void _openMessageActions(ChatMessage message, Offset globalPosition) {
    if (message.isDeleted) return;

    setState(() => _selectedMessageID = message.id);
    final isPinned = _pinned?.id == message.id;
    unawaited(showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: AppColors.black.withOpacity(0.06),
      transitionDuration: const Duration(milliseconds: 120),
      pageBuilder: (dialogContext, _, __) => _MessageActionsDialog(
        anchor: globalPosition,
        canDelete: message.senderID == _currentUserID &&
            (!message.isLocal || message.isFailed),
        canRetry: message.isFailed,
        canCopy: _displayTextOf(message).trim().isNotEmpty,
        canPin: !message.isLocal,
        isPinned: isPinned,
        onPin: () {
          Navigator.of(dialogContext).pop();
          _setPinned(isPinned ? null : message);
        },
        onReply: () {
          Navigator.of(dialogContext).pop();
          _startReply(message);
        },
        onEdit: message.senderID == _currentUserID && message.isEditable
            ? () {
                Navigator.of(dialogContext).pop();
                _startEdit(message);
              }
            : null,
        onCopy: () {
          Navigator.of(dialogContext).pop();
          _copyMessage(message);
        },
        onDelete: () {
          Navigator.of(dialogContext).pop();
          if (message.isLocal) {
            ChatOutbox.instance.discard(message.id);
            _outboxShown.remove(message.id);
            setState(
                () => _messages = removeLocalMessage(_messages, message.id));
            return;
          }
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _confirmDeleteMessage(message);
          });
        },
        onRetry: () {
          Navigator.of(dialogContext).pop();
          if (ChatOutbox.instance[message.id] != null) {
            ChatOutbox.instance.retry(_media, message.id);
          } else {
            _sendMessage(retryMessage: message);
          }
        },
      ),
    ).whenComplete(() {
      if (mounted && _selectedMessageID == message.id) {
        setState(() => _selectedMessageID = null);
      }
    }));
  }

  /// The advisor's name in the review card and sheet.
  String get _advisorShortName =>
      widget.advisor?.name ?? widget.advisor?.username ?? 'مشاورت';

  void _openAdvisorSheet() {
    final advisor = widget.advisor;
    if (advisor == null) return;
    showAdvisorSheet(
      context,
      advisor: advisor,
      onBrowseAdvisors: widget.onBrowseAdvisors,
    );
  }

  /// Sends one of the empty conversation's ready-made first messages.
  void _sendStarter(String text) {
    if (_isSending) return;
    _messageController
      ..text = text
      ..selection = TextSelection.collapsed(offset: text.length);
    _sendMessage();
  }

  /// The words of a message without its attachment's stand-in text.
  String _displayTextOf(ChatMessage m) {
    final a = _attachmentOf(m);
    return a == null ? m.content : (a.caption ?? '');
  }

  ChatMessage _withAttachment(ChatMessage m) {
    final a = _attachmentOf(m);
    return a == null || m.attachment == a ? m : m.copyWith(attachment: a);
  }

  // Pinning.

  Future<void> _setPinned(ChatMessage? message) async {
    final before = _pinned;
    setState(() => _pinned = message == null ? null : _withAttachment(message));
    try {
      await _media.pin(widget.chatID, message?.id);
      if (!mounted) return;
      showReToast(
        context,
        message == null ? 'سنجاق برداشته شد' : 'پیام سنجاق شد',
        ReToastType.success,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _pinned = before);
      showReToast(context, _friendlyError(error), ReToastType.failed);
    }
  }

  // Photos, voice notes and files.

  ChatMessage? _takeReply() {
    final reply = _replyingTo;
    if (reply != null) setState(() => _replyingTo = null);
    return reply;
  }

  Future<void> _openAttachSheet() async {
    final source = await showChatAttachSheet(context);
    if (source == null || !mounted) return;
    try {
      if (source == ChatAttachSource.file) {
        final file = await pickChatFile();
        if (file == null || !mounted) return;
        _startAttachmentSend(
          ChatOutgoingAttachment(
              kind: ChatAttachmentKind.file,
              bytes: file.bytes,
              fileName: file.name),
          replyTo: _takeReply(),
        );
        return;
      }
      await _sendPhotoFrom(source);
    } on ChatUploadException catch (error) {
      if (mounted) showReToast(context, error.message, ReToastType.failed);
    } catch (_) {
      if (mounted) {
        showReToast(context, 'باز کردن فایل ناموفق بود. دوباره امتحان کن.',
            ReToastType.failed);
      }
    }
  }

  /// The camera button inside the message box.
  Future<void> _openCamera() async {
    try {
      await _sendPhotoFrom(ChatAttachSource.camera);
    } catch (_) {
      if (mounted)
        showReToast(
            context, 'دوربین باز نشد. دوباره امتحان کن.', ReToastType.failed);
    }
  }

  /// Picks a photo, opens the editor, then sends what comes back.
  Future<void> _sendPhotoFrom(ChatAttachSource source) async {
    {
      final picked = await pickChatPhoto(source);
      if (picked == null || !mounted) return;
      final edited = await openChatPhotoEditor(context, picked);
      if (edited == null || !mounted) return;
      _startAttachmentSend(
        ChatOutgoingAttachment(
          kind: ChatAttachmentKind.image,
          bytes: edited.bytes,
          fileName: 'photo.jpg',
          width: edited.width,
          height: edited.height,
          caption: edited.caption,
        ),
        replyTo: _takeReply(),
      );
    }
  }

  void _sendVoice(VoiceClip clip) {
    _startAttachmentSend(
      ChatOutgoingAttachment(
        kind: ChatAttachmentKind.voice,
        bytes: clip.bytes,
        fileName: clip.fileName,
        duration: clip.duration,
        waveform: clip.waveform,
      ),
      replyTo: _takeReply(),
    );
  }

  /// Shows the attachment at once with a progress ring; the outbox uploads
  /// it and sends the message, even if the chat is closed meanwhile.
  void _startAttachmentSend(ChatOutgoingAttachment p, {ChatMessage? replyTo}) {
    final userID = _currentUserID;
    if (userID == null) return;
    final id = 'local-${DateTime.now().microsecondsSinceEpoch}';
    final now = DateTime.now().toUtc().toIso8601String();
    final reply = replyTo;
    final local = ChatMessage(
      id: id,
      content: p.fallbackText,
      type: 'TEXT',
      chatID: widget.chatID,
      senderID: userID,
      replyToID: reply?.id,
      isDeleted: false,
      createdAt: now,
      updatedAt: now,
      replyTo: reply == null
          ? null
          : ChatReplyMessage(
              id: reply.id,
              content: reply.content,
              senderID: reply.senderID,
              createdAt: reply.createdAt,
            ),
      sender: ChatUser(id: userID),
      isSending: true,
      attachment: ChatAttachment(
        id: id,
        kind: p.kind,
        fileName: p.fileName,
        mime: '',
        size: p.bytes.length,
        durationMs: p.duration?.inMilliseconds,
        width: p.width,
        height: p.height,
        waveform: p.waveform,
        caption: p.caption,
      ),
    );
    ChatOutbox.instance.send(media: _media, local: local, attachment: p);
    _scrollToBottomSoon();
  }

  void _onOutbox() {
    if (!mounted) return;
    final failures = <Object>[];
    final next = _mergeOutbox(_messages, failures: failures);
    setState(() => _messages = next);
    for (final error in failures) {
      showReToast(
        context,
        error is ChatUploadException ? error.message : _friendlyError(error),
        ReToastType.failed,
      );
    }
  }

  /// Brings the outbox's bubbles for this chat into [messages]: new or
  /// changed ones in, sent ones swapped for the server's, dropped ones out.
  /// New failures go into [failures], to be told.
  List<ChatMessage> _mergeOutbox(List<ChatMessage> messages,
      {required List<Object> failures}) {
    final box = ChatOutbox.instance;
    var next = messages;
    for (final item in box.itemsFor(widget.chatID)) {
      final shown = _outboxShown[item.localID];
      if (identical(shown, item.message)) continue;
      if (shown != null &&
          item.message.isFailed &&
          !shown.isFailed &&
          item.error != null) {
        failures.add(item.error!);
      }
      _outboxShown[item.localID] = item.message;
      next = upsertMessages(
          removeLocalMessage(next, item.localID), [item.message]);
    }
    for (final id in _outboxShown.keys.toList()) {
      if (box[id] != null) continue;
      _outboxShown.remove(id);
      final sent = box.sentFor(id);
      if (sent == null) {
        next = removeLocalMessage(next, id);
        continue;
      }
      next = _applyOutgoingSeenWatermark(
          replaceLocalMessage(next, localID: id, serverMessage: sent));
    }
    return next;
  }

  // Search.

  void _openSearch() {
    setState(() {
      _searching = true;
      _replyingTo = null;
    });
  }

  void _closeSearch() {
    _searchDebounce?.cancel();
    setState(() {
      _searching = false;
      _searchLoading = false;
      _searchQuery = '';
      _searchHits = [];
      _searchIndex = 0;
    });
    _searchController.clear();
  }

  void _onSearchChanged() {
    _searchDebounce?.cancel();
    final query = _searchController.text.trim();
    if (query == _searchQuery) return;
    if (query.length < 2) {
      if (_searchHits.isNotEmpty || _searchQuery.isNotEmpty || _searchLoading) {
        setState(() {
          _searchQuery = '';
          _searchHits = [];
          _searchLoading = false;
        });
      }
      return;
    }
    _searchDebounce =
        Timer(const Duration(milliseconds: 350), () => _runSearch(query));
  }

  Future<void> _runSearch(String query) async {
    setState(() => _searchLoading = true);
    try {
      final found = await _media.search(widget.chatID, query);
      if (!mounted || _searchController.text.trim() != query) return;
      setState(() {
        _searchLoading = false;
        _searchQuery = query;
        _searchHits = [for (final m in found) m.id];
        _searchIndex = 0;
      });
      if (_searchHits.isNotEmpty) unawaited(_jumpToMessage(_searchHits.first));
    } catch (error) {
      if (!mounted) return;
      setState(() => _searchLoading = false);
      showReToast(context, _friendlyError(error), ReToastType.failed);
    }
  }

  /// Hits are newest first: older moves forward through the list.
  void _stepSearch(int delta) {
    final next = _searchIndex + delta;
    if (next < 0 || next >= _searchHits.length) return;
    setState(() => _searchIndex = next);
    unawaited(_jumpToMessage(_searchHits[next]));
  }

  // Jumping to a message (pinned or found), loading older pages as needed.

  GlobalKey _keyFor(String id) => _messageKeys.putIfAbsent(id, GlobalKey.new);

  Future<void> _jumpToMessage(String id) async {
    final token = ++_jumpToken;
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    var fromBottom = false;
    while (
        mounted && token == _jumpToken && DateTime.now().isBefore(deadline)) {
      final target = _messageKeys[id]?.currentContext;
      if (target != null && target.mounted) {
        // ignore: use_build_context_synchronously
        await Scrollable.ensureVisible(
          target,
          alignment: 0.5,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
        _flash(id);
        return;
      }
      if (!_scrollController.hasClients) return;
      final position = _scrollController.position;
      if (!fromBottom) {
        // Walk up from the newest message so nothing is skipped.
        fromBottom = true;
        position.jumpTo(position.minScrollExtent);
        await WidgetsBinding.instance.endOfFrame;
        continue;
      }
      if (_isLoadingOlder) {
        await Future<void>.delayed(const Duration(milliseconds: 120));
        continue;
      }
      if (position.pixels >= position.maxScrollExtent - 1) {
        if (!_hasMore) break;
        await _loadOlderMessages();
        await WidgetsBinding.instance.endOfFrame;
        continue;
      }
      position.jumpTo(math.min(
        position.pixels + position.viewportDimension * 0.8,
        position.maxScrollExtent,
      ));
      await WidgetsBinding.instance.endOfFrame;
    }
    if (mounted && token == _jumpToken) {
      showReToast(context, 'این پیام پیدا نشد.', ReToastType.info);
    }
  }

  void _flash(String id) {
    _flashTimer?.cancel();
    setState(() => _flashID = id);
    _flashTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _flashID = null);
    });
  }

  bool get _isNearBottom {
    if (!_scrollController.hasClients) return true;
    return _scrollController.position.pixels < 120;
  }

  void _scrollToBottomSoon() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.minScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
  }

  /// During a call with this advisor, the header is where the call lives.
  Widget _buildHeader(UserActivity? targetActivity) {
    return ListenableBuilder(
      listenable: CallStore.instance,
      builder: (context, _) {
        final inCall = CallStore.instance.isWith(widget.targetUserID);
        final header = _ChatRoomHeader(
          call: inCall ? CallStore.instance : null,
          title: widget.title ?? 'گفتگو',
          subtitle: _otherTyping &&
                  _displayConnectionStatus ==
                      InboxConnectionStatus.connected
              ? 'در حال نوشتن...'
              : _roomSubtitle(
                  targetActivity,
                  isTargetViewingChat: _isTargetViewingChat,
                ),
          isTyping: _otherTyping,
          isOnline: _isTargetViewingChat ||
              (widget.extras?.online ?? false),
          verified: widget.extras?.verified ?? false,
          avatar: widget.advisor?.avatar,
          avatarWidget: widget.extras?.avatar,
          onBack: () => Navigator.of(context).pop(),
          onAdvisor:
              widget.advisor == null ? null : _openAdvisorSheet,
          onSearch: _openSearch,
          connectionStatus: _displayConnectionStatus,
          action: _myReview == null
              ? null
              : MyReviewHeaderButton(
                  controller: _myReview!,
                  counselorName: _advisorShortName,
                ),
        );
        return inCall ? CallHost(child: header) : header;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final targetActivity = widget.targetUserID == null
        ? null
        : _activityByUserID[widget.targetUserID!];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: AppColors.white,
        body: SafeArea(
          child: Stack(
            children: [
              const Positioned.fill(child: _ChatPatternBackground()),
              Column(
                children: [
                  if (_searching)
                    ChatSearchHeader(
                      controller: _searchController,
                      onClose: _closeSearch,
                      position: _searchHits.isEmpty ? 0 : _searchIndex + 1,
                      total: _searchHits.length,
                      loading: _searchLoading,
                      onOlder: _searchIndex < _searchHits.length - 1
                          ? () => _stepSearch(1)
                          : null,
                      onNewer: _searchIndex > 0 ? () => _stepSearch(-1) : null,
                    )
                  else
                    _buildHeader(targetActivity),
                  if (_pinned != null && !_searching)
                    ChatPinnedBar(
                      message: _withAttachment(_pinned!),
                      onTap: () => _jumpToMessage(_pinned!.id),
                      onUnpin: () => _setPinned(null),
                    ),
                  Expanded(child: _buildMessagesBody()),
                  if (_myReview != null && !_searching)
                    MyReviewPromptCard(
                      controller: _myReview!,
                      counselorName: _advisorShortName,
                      startDate: widget.advisor?.startDate,
                      endDate: widget.advisor?.endDate,
                    ),
                  ChatComposer(
                    controller: _messageController,
                    onSendText: _editing == null ? _sendMessage : _saveEdit,
                    editing: _editing != null,
                    focusNode: _composerFocus,
                    onAttach: _openAttachSheet,
                    onCamera: _openCamera,
                    onVoice: _sendVoice,
                    onTyping: _sendTyping,
                    top: switch ((_editing, _replyingTo)) {
                      (final ChatMessage m, _) => _ComposerContextBar(
                          icon: SolarIconsOutline.pen,
                          title: 'ویرایش پیام',
                          message: m,
                          onTap: () => _jumpToMessage(m.id),
                          onCancel: _cancelEdit,
                        ),
                      (_, final ChatMessage m) => _ComposerContextBar(
                          icon: SolarIconsOutline.reply,
                          title: 'پاسخ به ${_nameOf(m.senderID)}',
                          message: _withAttachment(m),
                          onTap: () => _jumpToMessage(m.id),
                          onCancel: () => setState(() => _replyingTo = null),
                        ),
                      _ => null,
                    },
                    hintText: widget.extras?.hintText ??
                        (widget.advisor == null
                            ? 'پیام...'
                            : 'پیام به مشاور...'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessagesBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator.adaptive());
    }

    if (_error != null) {
      return _ChatStateView(
        icon: SolarIconsOutline.dangerTriangle,
        title: 'پیام‌ها دریافت نشد',
        subtitle: _error!,
        actionText: 'تلاش دوباره',
        onAction: _loadInitial,
      );
    }

    final timeline = widget.extras?.timeline ?? const <ChatTimelineItem>[];
    if (_messages.isEmpty && timeline.isEmpty) {
      return widget.extras?.empty ??
          AdvisorWelcome(advisor: widget.advisor, onStarter: _sendStarter);
    }

    // Oldest first, like _messages; the list shows it from the bottom.
    final List<Object> entries = timeline.isEmpty
        ? _messages
        : ([..._messages, ...timeline]
          ..sort((a, b) => _entryTime(a).compareTo(_entryTime(b))));

    // The typing bubble sits below the newest message (index 0, reversed list).
    final typingRow = _otherTyping ? 1 : 0;
    final introRow =
        widget.extras?.intro != null && !_hasMore && !_isLoadingOlder;
    _placeUnreadDivider();

    return ListView.builder(
      controller: _scrollController,
      reverse: true,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(0, 18, 0, 18),
      itemCount: entries.length +
          typingRow +
          (_isLoadingOlder ? 1 : 0) +
          (introRow ? 1 : 0),
      itemBuilder: (context, rawIndex) {
        if (typingRow == 1 && rawIndex == 0) return const ChatTypingBubble();
        final index = rawIndex - typingRow;
        if (introRow && index == entries.length) return widget.extras!.intro!;
        if (_isLoadingOlder && index == entries.length) {
          return const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Center(child: CircularProgressIndicator.adaptive()),
          );
        }
        final position = entries.length - index - 1;
        final entry = entries[position];
        final older = position > 0 ? entries[position - 1] : null;
        final newer =
            position < entries.length - 1 ? entries[position + 1] : null;
        // A date capsule above the first entry of each day.
        final at = _entryTime(entry);
        final day = older == null || !DateUtils.isSameDay(_entryTime(older), at)
            ? ChatDayChip(label: chatDayLabel(at))
            : null;
        Widget withHeaders(Widget child, {String? id}) =>
            day == null && (id == null || id != _unreadAnchorID)
                ? child
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (day != null) day,
                      if (id != null && id == _unreadAnchorID)
                        ChatUnreadDivider(count: _initialUnread),
                      child,
                    ],
                  );
        if (entry is ChatTimelineItem) {
          return KeyedSubtree(
              key: ValueKey('timeline-${entry.id}'),
              child: withHeaders(entry.builder(context)));
        }
        final message = entry as ChatMessage;
        final isMine = message.senderID == _currentUserID;
        if (message.isDeleted) {
          // A deleted message is an event in the chat, not a message any more.
          return KeyedSubtree(
            key: _keyFor(message.id),
            child: withHeaders(
              ChatEventCard(
                icon: SolarIconsOutline.trashBinMinimalistic,
                color: AppColors.gray,
                title: isMine ? 'پیامت رو حذف کردی' : 'این پیام حذف شد',
                subtitle: _formatMessageTime(message.createdAt),
              ),
              id: message.id,
            ),
          );
        }
        if (message.callStatus != null) {
          return KeyedSubtree(
            key: _keyFor(message.id),
            child: withHeaders(
              CallMessage(
                message: message,
                time: _formatMessageTime(message.createdAt),
                highlighted: message.id == _selectedMessageID ||
                    message.id == _flashID,
                onLongPress: (position) =>
                    _openMessageActions(message, position),
              ),
              id: message.id,
            ),
          );
        }
        // Messages in a row from one sender form a group: the tail only on the
        // last, less space between them.
        bool sameRun(Object? other) =>
            other is ChatMessage &&
            !other.isDeleted &&
            other.callStatus == null &&
            other.senderID == message.senderID &&
            DateUtils.isSameDay(_entryTime(other), at) &&
            _entryTime(other).difference(at).inMinutes.abs() < 5;
        final outgoing = ChatOutbox.instance[message.id];
        final uploading = outgoing != null && outgoing.uploading;
        return KeyedSubtree(
          key: _keyFor(message.id),
          child: withHeaders(
              id: message.id,
              _MessageBubble(
                groupedWithOlder: sameRun(older) &&
                    day == null &&
                    message.id != _unreadAnchorID,
                groupedWithNewer: sameRun(newer) &&
                    newer is ChatMessage &&
                    newer.id != _unreadAnchorID,
                avatarSlot: !isMine && widget.extras?.incomingAvatar != null,
                avatar: !isMine &&
                        !(sameRun(newer) &&
                            newer is ChatMessage &&
                            newer.id != _unreadAnchorID)
                    ? widget.extras?.incomingAvatar?.call()
                    : null,
                message: message,
                isMine: isMine,
                // Once at the top of a run of messages with the same line.
                label: isMine ||
                        (sameRun(older) &&
                            day == null &&
                            message.id != _unreadAnchorID &&
                            _messageLabels[(older as ChatMessage).id] ==
                                _messageLabels[message.id])
                    ? null
                    : _messageLabels[message.id],
                isSelected: message.id == _selectedMessageID,
                isFlashing: message.id == _flashID,
                attachment: _attachmentOf(message),
                localBytes:
                    outgoing?.attachment.kind == ChatAttachmentKind.image
                        ? outgoing!.attachment.bytes
                        : ChatOutbox.instance.sentImage(message.id),
                uploadProgress: uploading ? outgoing.progress : null,
                onCancelUpload: uploading ? outgoing.cancel : null,
                highlight: _searching ? _searchQuery : '',
                onReply: () => _startReply(message),
                replyName: message.replyTo == null
                    ? ''
                    : _nameOf(message.replyTo!.senderID),
                replyPhoto: message.replyTo == null
                    ? null
                    : _quotedPhoto(message.replyTo!.id),
                onOpenReply: message.replyTo == null
                    ? null
                    : () => _jumpToMessage(message.replyTo!.id),
                onOpenExam: message.counselorExam == null
                    ? null
                    : () => _openExam(message),
                onLongPress: (position) =>
                    _openMessageActions(message, position),
              )),
        );
      },
    );
  }

  /// Puts «n پیام تازه» above the first of the messages that came while the
  /// chat was closed, once, when they have loaded.
  void _placeUnreadDivider() {
    if (_unreadPlaced || _initialUnread <= 0 || _messages.isEmpty) return;
    final incoming = [
      for (final m in _messages)
        if (m.senderID != _currentUserID && !m.isLocal) m
    ];
    if (incoming.isEmpty) return;
    _unreadPlaced = true;
    final first = incoming.length >= _initialUnread
        ? incoming[incoming.length - _initialUnread]
        : incoming.first;
    _unreadAnchorID = first.id;
  }

  static DateTime _entryTime(Object entry) => entry is ChatTimelineItem
      ? entry.at
      : DateTime.tryParse((entry as ChatMessage).createdAt)?.toLocal() ??
          DateTime.now();

  String _roomSubtitle(
    UserActivity? activity, {
    required bool isTargetViewingChat,
  }) {
    if (_displayConnectionStatus == InboxConnectionStatus.connecting ||
        _displayConnectionStatus == InboxConnectionStatus.reconnecting) {
      return 'در حال اتصال...';
    }
    if (_displayConnectionStatus == InboxConnectionStatus.error ||
        _displayConnectionStatus == InboxConnectionStatus.disconnected) {
      return 'اتصال زنده قطع است';
    }
    final custom = widget.extras?.subtitle;
    if (custom != null) return custom;
    if (isTargetViewingChat) return 'آنلاین';
    final taskName = activity?.currentTaskName?.trim();
    if (taskName != null && taskName.isNotEmpty) {
      return 'در حال انجام $taskName';
    }
    return widget.advisor?.title ?? 'مشاورت';
  }
}

/// Top bar of the chat while no conversation is open.
class _AdvisorTopBar extends StatelessWidget {
  const _AdvisorTopBar();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 24, 14),
      child: Row(
        children: [
          _CircleIconButton(
            icon: SolarIconsOutline.altArrowRight,
            onTap: () => Navigator.of(context).maybePop(),
            backgroundColor: Colors.transparent,
            showShadow: false,
            size: 40,
          ),
          const SizedBox(width: 4),
          const ReText(
            'مشاور',
            color: AppColors.black1,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ],
      ),
    );
  }
}

class _ChatRoomHeader extends StatelessWidget {
  const _ChatRoomHeader({
    required this.title,
    required this.subtitle,
    required this.isOnline,
    required this.onBack,
    required this.connectionStatus,
    this.avatar,
    this.avatarWidget,
    this.onAdvisor,
    this.onSearch,
    this.isTyping = false,
    this.verified = false,
    this.action,
    this.call,
  });

  /// The call to show in place of presence and the header's buttons.
  final CallStore? call;

  /// A small pill at the header's left end (the advisor review button).
  final Widget? action;

  final VoidCallback? onSearch;
  final bool isTyping;

  /// The blue tick of the official Saimo account beside the name.
  final bool verified;

  /// Drawn in place of [avatar] (the team's logo).
  final Widget? avatarWidget;

  final String title;
  final String subtitle;
  final bool isOnline;
  final VoidCallback onBack;
  final InboxConnectionStatus connectionStatus;
  final String? avatar;

  /// Opens the advisor's sheet, from the info button and the name.
  final VoidCallback? onAdvisor;

  Widget get _picture => avatarWidget ?? AdvisorAvatar(path: avatar, size: 46);

  @override
  Widget build(BuildContext context) {
    final hasConnectionWarning =
        connectionStatus == InboxConnectionStatus.reconnecting ||
            connectionStatus == InboxConnectionStatus.error ||
            connectionStatus == InboxConnectionStatus.disconnected;

    // A floating, frosted header, apart from the screen's edges.
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: AppColors.white.withOpacity(0.92),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
              color: const Color(0xFF181C30).withOpacity(0.07),
              blurRadius: 24,
              offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            textDirection: TextDirection.ltr,
            children: [
              if (call != null)
                CallActions(store: call!, size: 40)
              else ...[
                if (action != null) ...[action!, const SizedBox(width: 4)],
                if (onSearch != null)
                  _CircleIconButton(
                    key: const ValueKey('chat-search'),
                    icon: SolarIconsOutline.magnifier,
                    onTap: onSearch!,
                    iconColor: AppColors.black1.withOpacity(0.78),
                    backgroundColor: AppColors.gray1,
                    showShadow: false,
                    size: 38,
                  ),
                // With the review pill the name alone opens the advisor sheet.
                if (onAdvisor != null && action == null)
                  _CircleIconButton(
                    key: const ValueKey('chat-advisor-info'),
                    icon: SolarIconsOutline.infoCircle,
                    onTap: onAdvisor!,
                    iconColor: AppColors.black1.withOpacity(0.78),
                    backgroundColor: Colors.transparent,
                    showShadow: false,
                    size: 38,
                  )
                else if (onSearch == null)
                  const SizedBox(width: 38),
              ],
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  key: const ValueKey('chat-title'),
                  onTap: call?.open ?? onAdvisor,
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    textDirection: TextDirection.ltr,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Flexible(
                        child: Column(
                          // RTL: start is the right edge, next to the picture.
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: ReText(
                                    title,
                                    color: AppColors.black1,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w900,
                                    maxLines: 1,
                                  ),
                                ),
                                if (verified) ...[
                                  const SizedBox(width: 5),
                                  Container(
                                    key: const ValueKey('chat-verified'),
                                    width: 16,
                                    height: 16,
                                    decoration: const BoxDecoration(
                                        color: Color(0xFF3B82F6),
                                        shape: BoxShape.circle),
                                    child: const Icon(Icons.check_rounded,
                                        size: 11, color: AppColors.onDark),
                                  ),
                                ],
                                if (call != null)
                                  CallPeerMicrophone(store: call!, size: 16),
                              ],
                            ),
                            if (call != null &&
                                CallStateLine.hasContent(call!))
                              CallStateLine(
                                store: call!,
                                fontSize: 11.5,
                                color: AppColors.done,
                              )
                            else
                              Row(
                                key: const ValueKey('chat-status'),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // The dot first: at the right, before the word.
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: isOnline
                                          ? AppColors.done
                                          : AppColors.gray2,
                                      shape: BoxShape.circle,
                                    ),
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: ReText(
                                    subtitle,
                                    color: hasConnectionWarning
                                        ? AppColors.simoCoin
                                        : isTyping
                                            ? AppColors.secondaryInk
                                            : isOnline
                                                ? AppColors.done
                                                : AppColors.gray,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    maxLines: 1,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 9),
                      if (call != null)
                        CallPeerFade(store: call!, child: _picture)
                      else
                        _picture,
                      const SizedBox(width: 3),
                      _CircleIconButton(
                        icon: SolarIconsOutline.altArrowRight,
                        onTap: onBack,
                        iconColor: AppColors.black1.withOpacity(0.72),
                        backgroundColor: Colors.transparent,
                        showShadow: false,
                        size: 36,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (hasConnectionWarning)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.simoCoin.withOpacity(0.10),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const ReText(
                'پیام‌های جدید بعد از وصل شدن دوباره می‌رسن',
                color: AppColors.simoCoin,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatefulWidget {
  const _MessageBubble({
    required this.message,
    required this.isMine,
    this.label,
    required this.isSelected,
    required this.onReply,
    required this.onLongPress,
    this.isFlashing = false,
    this.attachment,
    this.localBytes,
    this.uploadProgress,
    this.onCancelUpload,
    this.highlight = '',
    this.groupedWithOlder = false,
    this.groupedWithNewer = false,
    this.avatarSlot = false,
    this.avatar,
    this.replyName = '',
    this.replyPhoto,
    this.onOpenReply,
    this.onOpenExam,
  });

  /// Opens the exam the message carries.
  final VoidCallback? onOpenExam;

  /// Who wrote the quoted message, its photo if any, and going to it.
  final String replyName;
  final ChatAttachment? replyPhoto;
  final VoidCallback? onOpenReply;

  /// Incoming bubbles in the team chat sit beside the sender's picture (no
  /// name inside the message); [avatar] is null on all but the newest of a run.
  final bool avatarSlot;
  final Widget? avatar;

  final ChatMessage message;
  final bool isMine;

  /// Part of a run from the same sender: less space, and the tail only on
  /// the newest of the run.
  final bool groupedWithOlder;
  final bool groupedWithNewer;

  /// Briefly tinted after jumping to it.
  final bool isFlashing;
  final ChatAttachment? attachment;

  /// A photo being sent (or sent from this phone), shown from memory.
  final Uint8List? localBytes;
  final double? uploadProgress;
  final VoidCallback? onCancelUpload;

  /// Search words to mark in the text.
  final String highlight;

  /// Who wrote it, above the text («مریم از تیم سایمو»).
  final String? label;
  final bool isSelected;
  final VoidCallback onReply;
  final ValueChanged<Offset> onLongPress;

  @override
  State<_MessageBubble> createState() => _MessageBubbleState();
}

class _MessageBubbleState extends State<_MessageBubble> {
  static const double _replySwipeThreshold = 58;
  static const double _replySwipeMaxOffset = 86;

  double _dragOffset = 0;
  bool _replyArmed = false;

  bool get _canSwipeReply => !widget.message.isDeleted;

  @override
  void didUpdateWidget(covariant _MessageBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message.id != widget.message.id) {
      _dragOffset = 0;
      _replyArmed = false;
    }
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (!_canSwipeReply) return;
    final nextOffset =
        (_dragOffset + details.delta.dx).clamp(-_replySwipeMaxOffset, 0.0);
    final isArmed = nextOffset.abs() >= _replySwipeThreshold;
    if (nextOffset == _dragOffset && isArmed == _replyArmed) return;
    // Felt at the point where letting go will reply.
    if (isArmed && !_replyArmed) HapticFeedback.mediumImpact();
    setState(() {
      _dragOffset = nextOffset.toDouble();
      _replyArmed = isArmed;
    });
  }

  void _handleDragEnd([DragEndDetails? _]) {
    final shouldReply = _canSwipeReply && _replyArmed;
    setState(() {
      _dragOffset = 0;
      _replyArmed = false;
    });
    if (!shouldReply) return;
    widget.onReply();
  }

  void _handleDragCancel() {
    if (_dragOffset == 0 && !_replyArmed) return;
    setState(() {
      _dragOffset = 0;
      _replyArmed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final message = widget.message;
    final isMine = widget.isMine;
    final isSelected = widget.isSelected;
    final attachment = message.isDeleted ? null : widget.attachment;
    final photo = attachment?.kind == ChatAttachmentKind.image &&
        (!attachment!.expired || widget.localBytes != null);
    final text =
        attachment == null ? message.content : (attachment.caption ?? '');
    // A photo with no caption is a rounded card of its own: no frame, no tail.
    final photoOnly = photo && text.isEmpty;
    final showLabel = widget.label != null && !message.isDeleted;
    final showReply = message.replyTo != null && !message.isDeleted;
    final maxBubble =
        math.min(MediaQuery.of(context).size.width * 0.72, 430.0) -
            (widget.avatarSlot ? 36 : 0);
    // The photo fills the bubble edge to edge; the caption wraps to its width.
    final photoWidth =
        math.min(264.0, maxBubble - _MessageBubbleClipper.tailWidth);
    final replyProgress =
        (_dragOffset.abs() / _replySwipeThreshold).clamp(0.0, 1.0);
    // My messages are solid blue with white text; a failed one stays light.
    final onBlue = isMine && !message.isFailed;
    final bubbleColor = message.isFailed
        ? const ThemeColor(0xFFF9F9FC, 0xFF141930)
        : isMine
            ? AppColors.secondary
            : const ThemeColor(0xFFFCFCFC, 0xFF242C4A);

    return GestureDetector(
      onHorizontalDragUpdate: _handleDragUpdate,
      onHorizontalDragEnd: _handleDragEnd,
      onHorizontalDragCancel: _handleDragCancel,
      onLongPressStart: (details) => widget.onLongPress(details.globalPosition),
      onSecondaryTapDown: (details) =>
          widget.onLongPress(details.globalPosition),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        color: isSelected || widget.isFlashing
            ? AppColors.secondary.withOpacity(0.10)
            : Colors.transparent,
        padding: EdgeInsets.fromLTRB(18, widget.groupedWithOlder ? 1 : 3, 18,
            widget.groupedWithNewer ? 1 : 3),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (_canSwipeReply && replyProgress > 0)
              Positioned(
                right: 24,
                child: Opacity(
                  opacity: replyProgress,
                  child: Transform.scale(
                    scale: 0.74 + replyProgress * 0.26,
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color:
                            _replyArmed ? AppColors.secondary : AppColors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.secondary.withOpacity(0.18),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.black.withOpacity(0.08),
                            blurRadius: 12,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Icon(
                        SolarIconsOutline.reply,
                        size: 18,
                        color:
                            _replyArmed ? AppColors.onDark : AppColors.secondaryInk,
                      ),
                    ),
                  ),
                ),
              ),
            Transform.translate(
              offset: Offset(_dragOffset, 0),
              child: Padding(
                padding: EdgeInsets.only(
                  right: isSelected && isMine ? 38 : 0,
                  left: isSelected && !isMine ? 38 : 0,
                ),
                child: Align(
                  alignment:
                      isMine ? Alignment.centerRight : Alignment.centerLeft,
                  child: _withAvatar(
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxBubble),
                      child: PhysicalShape(
                        clipper: _MessageBubbleClipper(
                            isMine: isMine,
                            tail: !widget.groupedWithNewer && !photoOnly),
                        clipBehavior: Clip.antiAlias,
                        color: bubbleColor,
                        shadowColor: AppColors.black.withOpacity(0.10),
                        elevation: 1,
                        child: Padding(
                          // A photo reaches the bubble's edges (the tail strip aside).
                          padding: photo
                              ? EdgeInsets.fromLTRB(
                                  isMine ? 0 : _MessageBubbleClipper.tailWidth,
                                  showLabel || showReply ? 8 : 0,
                                  isMine ? _MessageBubbleClipper.tailWidth : 0,
                                  photoOnly ? 0 : 8,
                                )
                              : EdgeInsets.fromLTRB(
                                  isMine ? 12 : 18, 11, isMine ? 18 : 12, 9),
                          child: SizedBox(
                            width: photo ? photoWidth : null,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                if (showLabel)
                                  Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: ReText(
                                      widget.label!,
                                      color: AppColors.secondaryInk,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  )
                                      .bMargin(photo && !showReply ? 7 : 3)
                                      .hPadding(photo ? 12 : 0),
                                if (showReply)
                                  _InlineReplyPreview(
                                    reply: message.replyTo!,
                                    name: widget.replyName,
                                    photo: widget.replyPhoto,
                                    onTap: widget.onOpenReply,
                                    onBlue: onBlue,
                                  ).bMargin(7).hPadding(photo ? 8 : 0),
                                if (attachment != null)
                                  Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: photoOnly
                                        ? Stack(
                                            children: [
                                              ChatAttachmentContent(
                                                attachment: attachment,
                                                isMine: isMine,
                                                localBytes: widget.localBytes,
                                                uploadProgress:
                                                    widget.uploadProgress,
                                                onCancelUpload:
                                                    widget.onCancelUpload,
                                                photoWidth: photoWidth,
                                                photoRadius: 0,
                                              ),
                                              // The time sits on the photo.
                                              Positioned(
                                                left: 8,
                                                bottom: 8,
                                                child: Container(
                                                  key: const ValueKey(
                                                      'photo-time'),
                                                  padding:
                                                      const EdgeInsets.fromLTRB(
                                                          7, 2, 8, 2),
                                                  decoration: BoxDecoration(
                                                    color: AppColors.inverse
                                                        .withOpacity(0.45),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            99),
                                                  ),
                                                  child: metaRow(onPhoto: true),
                                                ),
                                              ),
                                            ],
                                          )
                                        : ChatAttachmentContent(
                                            attachment: attachment,
                                            isMine: isMine,
                                            localBytes: widget.localBytes,
                                            uploadProgress:
                                                widget.uploadProgress,
                                            onCancelUpload:
                                                widget.onCancelUpload,
                                            photoWidth: photoWidth,
                                            photoRadius: 0,
                                          ),
                                  ),
                                if (message.isDeleted)
                                  const ReText(
                                    'این پیام حذف شده',
                                    color: AppColors.gray,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    lineHeight: 1.55,
                                  )
                                else if (message.counselorExam != null)
                                  Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: ChatExamCard(
                                        exam: message.counselorExam!,
                                        onOpen: widget.onOpenExam ?? () {}),
                                  )
                                else if (text.isNotEmpty)
                                  _BubbleText(
                                    text: text,
                                    highlight: widget.highlight,
                                    color: onBlue ? AppColors.onDark : null,
                                  )
                                      .tMargin(attachment != null
                                          ? (photo ? 9 : 7)
                                          : 0)
                                      .hPadding(photo ? 12 : 0),
                                if (!photoOnly)
                                  metaRow().tMargin(5).hPadding(photo ? 12 : 0),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (isSelected)
              Align(
                alignment:
                    isMine ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.secondary.withOpacity(0.16),
                      width: 3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.black.withOpacity(0.06),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: AppColors.secondaryInk,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// The sender's picture beside the newest bubble of a run (team chat);
  /// older bubbles of the run keep the space so they line up.
  Widget _withAvatar(Widget bubble) {
    if (!widget.avatarSlot) return bubble;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        bubble,
        const SizedBox(width: 6),
        widget.avatar ?? const SizedBox(width: 30),
      ],
    );
  }

  /// Seen ticks (or sending, or failed) and the time.
  Widget metaRow({bool onPhoto = false}) {
    final message = widget.message;
    final isMine = widget.isMine;
    final onBlue = isMine && !message.isFailed;
    final faint = onPhoto
        ? AppColors.onDark
        : onBlue
            ? AppColors.onDark.withOpacity(0.75)
            : AppColors.black1.withOpacity(0.40);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (message.isFailed)
          const Icon(SolarIconsOutline.dangerTriangle,
                  color: AppColors.errorColor, size: 15)
              .lMargin(4)
        else if (message.isSending)
          SizedBox(
            width: 11,
            height: 11,
            child: CircularProgressIndicator(strokeWidth: 1.5, color: faint),
          ).lMargin(4)
        else if (isMine)
          Icon(
            message.seenAt == null
                ? Icons.done_rounded
                : Icons.done_all_rounded,
            color: onPhoto || onBlue
                ? AppColors.onDark
                : (message.seenAt == null
                    ? AppColors.secondaryInk
                    : AppColors.done),
            size: onPhoto ? 14 : 16,
          ).lMargin(4),
        if (message.editedAt != null)
          ReText('ویرایش‌شده',
                  color: faint, fontSize: 10, fontWeight: FontWeight.w600)
              .lMargin(5),
        ReText(
          _formatMessageTime(message.createdAt),
          color: faint,
          fontSize: 10,
          fontWeight: FontWeight.w600,
          textDirection: TextDirection.ltr,
        ),
      ],
    );
  }
}

class _MessageBubbleClipper extends CustomClipper<Path> {
  const _MessageBubbleClipper({required this.isMine, this.tail = true});

  /// The strip at the tail's side that the bubble's body leaves free.
  static const double tailWidth = 9;

  final bool isMine;

  /// Only the newest bubble of a run has a tail.
  final bool tail;

  @override
  Path getClip(Size size) {
    const radius = Radius.circular(20);
    // The corner the tail leaves from is nearly square, so the tail flows
    // out of the bubble's bottom edge toward the sender.
    const tailCorner = Radius.circular(5);
    final w = size.width;
    final h = size.height;
    final bubble = Path()
      ..addRRect(RRect.fromLTRBAndCorners(
        isMine ? 0 : tailWidth,
        0,
        isMine ? w - tailWidth : w,
        h,
        topLeft: radius,
        topRight: radius,
        bottomLeft: tail && !isMine ? tailCorner : radius,
        bottomRight: tail && isMine ? tailCorner : radius,
      ));
    if (!tail) return bubble;

    // A curved tail whose tip sits at the bottom outer corner.
    final tailPath = isMine
        ? (Path()
          ..moveTo(w - tailWidth, h - 18)
          ..quadraticBezierTo(w - tailWidth, h - 3, w, h)
          ..quadraticBezierTo(
              w - tailWidth - 4, h + .5, w - tailWidth - 14, h - 2)
          ..lineTo(w - tailWidth - 14, h - 18)
          ..close())
        : (Path()
          ..moveTo(tailWidth, h - 18)
          ..quadraticBezierTo(tailWidth, h - 3, 0, h)
          ..quadraticBezierTo(tailWidth + 4, h + .5, tailWidth + 14, h - 2)
          ..lineTo(tailWidth + 14, h - 18)
          ..close());
    return Path.combine(PathOperation.union, bubble, tailPath);
  }

  @override
  bool shouldReclip(covariant _MessageBubbleClipper oldClipper) {
    return oldClipper.isMine != isMine || oldClipper.tail != tail;
  }
}

/// A message's words; search matches marked.
class _BubbleText extends StatelessWidget {
  const _BubbleText({required this.text, this.highlight = '', this.color});

  final String text;
  final String highlight;

  /// White on my blue bubbles.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final query = highlight.trim();
    if (query.isEmpty || !text.toLowerCase().contains(query.toLowerCase())) {
      return ReText(
        text,
        color: color ?? AppColors.black1.withOpacity(0.94),
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        lineHeight: 1.55,
        maxLines: 20,
        overflow: TextOverflow.fade,
      );
    }
    final style = TextStyle(
      fontFamily: AppFonts.iranSansVar,
      fontSize: 13.5,
      fontVariations: const [FontVariation.weight(700)],
      height: 1.55,
      color: color ?? AppColors.black1.withOpacity(0.94),
    );
    return Text.rich(
      TextSpan(
        children: highlightSpans(
          text,
          query,
          style: style,
          mark: style.copyWith(
              backgroundColor: const ThemeColor(0xFFFFE08A, 0xFF7A5A1E),
              color: AppColors.black1),
        ),
      ),
      key: const ValueKey('bubble-highlight'),
      textDirection: TextDirection.rtl,
      maxLines: 20,
      overflow: TextOverflow.fade,
    );
  }
}

class _MessageActionsDialog extends StatelessWidget {
  const _MessageActionsDialog({
    required this.anchor,
    required this.canDelete,
    required this.canRetry,
    required this.onReply,
    required this.onCopy,
    required this.onDelete,
    required this.onRetry,
    this.canCopy = true,
    this.canPin = false,
    this.isPinned = false,
    this.onPin,
    this.onEdit,
  });

  final Offset anchor;
  final bool canDelete;
  final bool canRetry;
  final bool canCopy;
  final bool canPin;
  final bool isPinned;
  final VoidCallback? onPin;

  /// Null when the message cannot be edited.
  final VoidCallback? onEdit;
  final VoidCallback onReply;
  final VoidCallback onCopy;
  final VoidCallback onDelete;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    const menuWidth = 140.0;
    final itemCount = 1 +
        (canCopy ? 1 : 0) +
        (canPin ? 1 : 0) +
        (onEdit != null ? 1 : 0) +
        (canRetry ? 1 : 0) +
        (canDelete ? 1 : 0);
    final menuHeight = 14.0 + itemCount * 39.0;
    final media = MediaQuery.of(context);
    final left = (anchor.dx - menuWidth / 2)
        .clamp(12.0, media.size.width - menuWidth - 12.0)
        .toDouble();
    final top = (anchor.dy - menuHeight - 10)
        .clamp(media.padding.top + 8.0, media.size.height - menuHeight - 12.0)
        .toDouble();

    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              behavior: HitTestBehavior.opaque,
              child: const SizedBox.expand(),
            ),
          ),
          Positioned(
            left: left,
            top: top,
            width: menuWidth,
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.black.withOpacity(0.10),
                      blurRadius: 24,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _CompactActionRow(
                        icon: SolarIconsOutline.reply,
                        title: 'پاسخ',
                        onTap: onReply,
                      ),
                      if (canCopy)
                        _CompactActionRow(
                          icon: SolarIconsOutline.copy,
                          title: 'کپی',
                          onTap: onCopy,
                        ),
                      if (canPin)
                        _CompactActionRow(
                          key: const ValueKey('action-pin'),
                          icon: SolarIconsOutline.pin,
                          title: isPinned ? 'برداشتن سنجاق' : 'سنجاق کن',
                          onTap: onPin ?? () {},
                        ),
                      if (onEdit != null)
                        _CompactActionRow(
                          key: const ValueKey('action-edit'),
                          icon: SolarIconsOutline.pen,
                          title: 'ویرایش',
                          onTap: onEdit!,
                        ),
                      if (canRetry)
                        _CompactActionRow(
                          icon: SolarIconsOutline.refresh,
                          title: 'ارسال دوباره',
                          onTap: onRetry,
                        ),
                      if (canDelete)
                        _CompactActionRow(
                          icon: SolarIconsOutline.trashBinTrash,
                          title: 'حذف',
                          onTap: onDelete,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactActionRow extends StatelessWidget {
  const _CompactActionRow({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: ColoredBox(
        color: Colors.transparent,
        child: SizedBox(
          height: 39,
          child: Row(
            children: [
              const SizedBox(width: 13),
              Icon(
                icon,
                color: AppColors.black1.withOpacity(0.62),
                size: 16,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: ReText(
                  title,
                  color: AppColors.black1,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  maxLines: 1,
                ),
              ),
              const SizedBox(width: 14),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeleteMessageSheet extends StatelessWidget {
  const _DeleteMessageSheet({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
        decoration: const BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(30),
            topRight: Radius.circular(30),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.gray2,
                  borderRadius: BorderRadius.circular(100),
                ),
              ).bMargin(18),
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.errorColor.withOpacity(0.08),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.errorColor.withOpacity(0.28),
                  ),
                ),
                child: const Icon(
                  SolarIconsOutline.trashBinTrash,
                  color: AppColors.errorColor,
                  size: 19,
                ),
              ),
              const ReText(
                'حذف پیام',
                color: AppColors.black1,
                fontSize: 15,
                fontWeight: FontWeight.w900,
                textAlign: TextAlign.center,
              ).tMargin(12),
              ReText(
                message.content,
                color: AppColors.black1.withOpacity(0.62),
                fontSize: 11,
                fontWeight: FontWeight.w600,
                textAlign: TextAlign.center,
                maxLines: 2,
                lineHeight: 1.6,
              ).tMargin(5),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).pop(false),
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(100),
                          border: Border.all(color: AppColors.gray2),
                        ),
                        child: const ReText(
                          'لغو',
                          color: AppColors.black1,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).pop(true),
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.errorColor,
                          borderRadius: BorderRadius.circular(100),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.errorColor.withOpacity(0.20),
                              blurRadius: 14,
                              offset: const Offset(0, 7),
                            ),
                          ],
                        ),
                        child: const ReText(
                          'حذف',
                          color: AppColors.onDark,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
                ],
              ).tMargin(20),
            ],
          ),
        ),
      ),
    );
  }
}

/// A quoted photo, small, beside the quote.
Widget? _quoteThumb(ChatAttachment? photo, double size) {
  final url = photo?.url;
  if (photo == null ||
      photo.kind != ChatAttachmentKind.image ||
      photo.expired ||
      url == null ||
      url.isEmpty) {
    return null;
  }
  return ClipRRect(
    key: const ValueKey('quote-thumb'),
    borderRadius: BorderRadius.circular(6),
    child: Image(
      image: chatImageProvider(photo),
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => SizedBox(width: size, height: size),
    ),
  );
}

/// The quoted message inside a reply; a tap goes to it.
class _InlineReplyPreview extends StatelessWidget {
  const _InlineReplyPreview(
      {required this.reply,
      required this.name,
      this.photo,
      this.onTap,
      this.onBlue = false});

  final ChatReplyMessage reply;
  final String name;
  final ChatAttachment? photo;
  final VoidCallback? onTap;
  final bool onBlue;

  @override
  Widget build(BuildContext context) {
    final accent = onBlue ? AppColors.onDark : AppColors.secondaryInk;
    final thumb = _quoteThumb(photo, 32);
    return GestureDetector(
      key: ValueKey('reply-quote-${reply.id}'),
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: onBlue
              ? AppColors.white.withOpacity(0.18)
              : AppColors.secondary.withOpacity(0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 5, 9, 6),
          decoration: BoxDecoration(
              border: Border(right: BorderSide(color: accent, width: 3))),
          child: Row(
            children: [
              if (thumb != null) ...[thumb, const SizedBox(width: 8)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ReText(
                      name,
                      color: accent,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      maxLines: 1,
                      textAlign: TextAlign.right,
                    ),
                    ReText(
                      reply.content,
                      color: onBlue
                          ? AppColors.onDark.withOpacity(0.88)
                          : AppColors.black1.withOpacity(0.62),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      maxLines: 1,
                      textAlign: TextAlign.right,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Above the message box: the message being answered or edited. A tap goes to
/// it.
class _ComposerContextBar extends StatelessWidget {
  const _ComposerContextBar({
    required this.icon,
    required this.title,
    required this.message,
    required this.onTap,
    required this.onCancel,
  });

  final IconData icon;
  final String title;
  final ChatMessage message;
  final VoidCallback onTap;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final thumb = _quoteThumb(message.attachment, 32);
    return Padding(
      key: const ValueKey('composer-context'),
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
      child: Row(
        children: [
          Icon(icon, size: 21, color: AppColors.secondaryInk),
          const SizedBox(width: 12),
          Container(
            width: 3,
            height: 32,
            decoration: BoxDecoration(
                color: AppColors.secondary,
                borderRadius: BorderRadius.circular(3)),
          ),
          const SizedBox(width: 9),
          if (thumb != null) ...[thumb, const SizedBox(width: 8)],
          Expanded(
            child: GestureDetector(
              onTap: onTap,
              behavior: HitTestBehavior.opaque,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ReText(
                    title,
                    color: AppColors.secondaryInk,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                    maxLines: 1,
                    textAlign: TextAlign.right,
                  ),
                  ReText(
                    chatMessagePreview(message),
                    color: AppColors.black1.withOpacity(0.65),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    maxLines: 1,
                    textAlign: TextAlign.right,
                  ),
                ],
              ),
            ),
          ),
          GestureDetector(
            key: const ValueKey('composer-context-cancel'),
            onTap: onCancel,
            behavior: HitTestBehavior.opaque,
            child: const SizedBox(
              width: 40,
              height: 40,
              child: Icon(Icons.close_rounded, size: 21, color: AppColors.gray),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatStateView extends StatelessWidget {
  const _ChatStateView({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionText,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionText;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(26),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.black.withOpacity(0.04),
                    blurRadius: 18,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Icon(icon, color: AppColors.primary, size: 28),
            ),
            ReText(
              title,
              color: AppColors.black1,
              fontSize: 17,
              fontWeight: FontWeight.w900,
              textAlign: TextAlign.center,
            ).tMargin(18),
            ReText(
              subtitle,
              color: AppColors.black1.withOpacity(0.55),
              fontSize: 12,
              fontWeight: FontWeight.w600,
              textAlign: TextAlign.center,
              lineHeight: 1.7,
              maxLines: 3,
            ).tMargin(5),
            if (actionText != null && onAction != null)
              SizedBox(
                width: 150,
                child: ReButton(
                  text: actionText,
                  onPressed: onAction,
                  height: 46,
                  borderRadius: 100,
                  fontSize: 13,
                ),
              ).tMargin(18),
          ],
        ),
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.iconColor = AppColors.black1,
    this.backgroundColor = AppColors.white,
    this.showShadow = true,
    this.size = 42,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color iconColor;
  final Color backgroundColor;
  final bool showShadow;
  final double size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: backgroundColor,
          shape: BoxShape.circle,
          boxShadow: showShadow
              ? [
                  BoxShadow(
                    color: AppColors.black.withOpacity(0.05),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Icon(icon, color: iconColor, size: 18),
      ),
    );
  }
}

class _ChatPatternBackground extends StatelessWidget {
  const _ChatPatternBackground();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const ThemeColor(0xFFF3F4F9, 0xFF0E1222),
      child: Image.asset(
        'assets/images/chat_background.png',
        width: double.infinity,
        height: double.infinity,
        alignment: Alignment.topCenter,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}

void _logChatLive(String message) {
  if (kDebugMode) debugPrint('[ChatLive] $message');
}

List<String> _updatedSeenMessageIDs(
  List<ChatMessage> before,
  List<ChatMessage> after,
) {
  final beforeSeenAtByID = {
    for (final message in before) message.id: message.seenAt,
  };
  return [
    for (final message in after)
      if (message.seenAt != null &&
          beforeSeenAtByID[message.id] != message.seenAt)
        message.id,
  ];
}

String _latestReadAt(String? current, String incoming) {
  final currentDate = DateTime.tryParse(current ?? '');
  final incomingDate = DateTime.tryParse(incoming);
  if (incomingDate == null) return current ?? incoming;
  if (currentDate == null || incomingDate.isAfter(currentDate)) return incoming;
  return current!;
}

String _formatMessageTime(String isoDate) {
  final parsed = DateTime.tryParse(isoDate)?.toLocal();
  if (parsed == null) return '';
  return '${parsed.hour.toString().padLeft(2, '0')}:${parsed.minute.toString().padLeft(2, '0')}';
}

String _friendlyError(Object error) {
  if (_isCommittedTransactionError(error)) {
    return 'پیام رفت و داره همگام می‌شه.';
  }
  final text = error.toString();
  if (text.contains('Unauthorized') || text.contains('Authentication')) {
    return 'برای ادامه دوباره وارد حسابت شو.';
  }
  if (text.trim().isEmpty) return 'خطای ناشناخته رخ داد.';
  return text.replaceFirst('Exception: ', '');
}

bool _isCommittedTransactionError(Object error) {
  final text = error.toString().toLowerCase();
  final isTransactionError =
      text.contains('transaction') && text.contains('already');
  final mentionsCommittedOrRolledBack = text.contains('committed') ||
      text.contains('rolled back') ||
      text.contains('rollback');
  return isTransactionError && mentionsCommittedOrRolledBack;
}

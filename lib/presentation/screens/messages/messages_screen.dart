import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/announcements/announcements_repository.dart';
import 'package:simo_learn/features/announcements/announcements_store.dart';
import 'package:simo_learn/features/team_chat/messages_store.dart';
import 'package:simo_learn/presentation/screens/announcements/announcements_screen.dart';
import 'package:simo_learn/presentation/screens/chat/advisor_widgets.dart';
import 'package:simo_learn/presentation/screens/chat/index.dart';
import 'package:simo_learn/presentation/screens/consultants/active_counselor_store.dart';
import 'package:simo_learn/presentation/screens/consultants/list_screen.dart';
import 'package:simo_learn/presentation/widgets/_widgets.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:simo_learn/utils/jalali_text.dart';
import 'package:solar_icons/solar_icons.dart';

/// The team's round logo, as an avatar.
class TeamAvatar extends StatelessWidget {
  const TeamAvatar({super.key, this.size = 50});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.18),
      decoration: const BoxDecoration(color: Color(0xFF232347), shape: BoxShape.circle),
      child: Image.asset('assets/images/app_logo.png'),
    );
  }
}

/// The chat button in every tab's header, where the bell was: everything
/// unread, chats and team messages together.
class MessagesButton extends StatelessWidget {
  const MessagesButton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([MessagesStore.instance, AnnouncementsStore.instance]),
      builder: (context, _) {
        final unread = MessagesStore.instance.totalUnread;
        return Semantics(
          button: true,
          label: unread > 0 ? 'پیام‌ها، ${faDigits(unread)} پیام نخونده' : 'پیام‌ها',
          excludeSemantics: true,
          child: GestureDetector(
            key: const ValueKey('messages-button'),
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              context.to<void>(const MessagesScreen());
            },
            child: SizedBox(
              width: 44,
              height: 44,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: const BoxDecoration(color: AppColors.gray1, shape: BoxShape.circle),
                    child: const Icon(SolarIconsOutline.chatRoundDots, size: 22, color: AppColors.black1),
                  ),
                  if (unread > 0) Positioned(top: 0, left: 1, child: _Badge(unread)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.count);

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 19),
      height: 19,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.white, width: 2),
      ),
      child: ReText(
        count > 9 ? '+۹' : faDigits(count),
        fontSize: 10,
        fontWeight: 1000,
        color: AppColors.white,
        textAlign: TextAlign.center,
        lineHeight: 1.1,
      ),
    );
  }
}

/// «پیام‌ها»: the team chat pinned on top, then the counselor's chat (or a
/// way to choose one).
class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  Announcement? _latestAnnouncement;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final repository = AnnouncementsStore.instance.repository;
    await Future.wait([
      MessagesStore.instance.refresh(force: true),
      AnnouncementsStore.instance.refresh(force: true),
      if (repository != null)
        repository.inbox(limit: 1).then((inbox) {
          if (mounted) setState(() => _latestAnnouncement = inbox.items.firstOrNull);
        }).catchError((Object _) {}),
    ]);
  }

  Future<void> _open(Widget page) async {
    await context.to<void>(page);
    if (mounted) unawaited(_refresh());
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.gray1,
        body: Column(
          children: [
            _header(context),
            Expanded(
              child: ListenableBuilder(
                listenable: Listenable.merge([
                  MessagesStore.instance,
                  AnnouncementsStore.instance,
                  ActiveCounselorStore.instance,
                ]),
                builder: (context, _) => RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: _refresh,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      _teamRow(),
                      const SizedBox(height: 10),
                      _counselorRow(),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _teamRow() {
    final store = MessagesStore.instance;
    final chat = store.teamChat;
    final announcement = _latestAnnouncement;
    // The newer of the last chat message and the last announcement.
    final useAnnouncement = announcement != null &&
        (chat?.lastAt == null || announcement.sentAt.toLocal().isAfter(chat!.lastAt!));
    final String text;
    DateTime? at;
    if (useAnnouncement) {
      text = announcement.title;
      at = announcement.sentAt.toLocal();
    } else if (chat?.lastText != null) {
      final mine = chat!.lastSenderID != null && chat.lastSenderID != store.team?.teamUserID;
      text = mine ? 'تو: ${chat.lastText}' : chat.lastText!;
      at = chat.lastAt;
    } else {
      text = 'سوالی داری یا چیزی درست کار نمی‌کنه؟ بنویس.';
    }
    return _ChatRow(
      key: const ValueKey('messages-team'),
      avatar: const TeamAvatar(),
      name: kTeamChatName,
      tag: 'پشتیبانی',
      text: text,
      leadingIcon: useAnnouncement ? SolarIconsOutline.dialog2 : null,
      time: _when(at),
      unread: store.teamUnread,
      pinned: true,
      onTap: () => _open(const TeamChatScreen()),
    );
  }

  Widget _counselorRow() {
    final counselor = ActiveCounselorStore.instance.counselor;
    if (counselor == null) {
      return GestureDetector(
        key: const ValueKey('messages-no-counselor'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _open(const ConsultantListScreen()),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: AppColors.gray2, width: 1.4),
          ),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: const BoxDecoration(color: AppColors.white, shape: BoxShape.circle),
                child: const Icon(SolarIconsOutline.userPlus, size: 22, color: AppColors.gray),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ReText('هنوز مشاور نداری', textAlign: TextAlign.right, fontSize: 14, fontWeight: FontWeight.w900),
                    SizedBox(height: 3),
                    ReText(
                      'یه مشاور انتخاب کن تا همین‌جا باهاش حرف بزنی',
                      textAlign: TextAlign.right,
                      fontSize: 11,
                      color: AppColors.gray,
                      maxLines: 1,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Forward, pointing left.
              const Icon(Icons.chevron_right_rounded, color: AppColors.gray),
            ],
          ),
        ),
      );
    }
    final chat = MessagesStore.instance.chatWith(counselor.userID);
    final mine = chat?.lastSenderID != null && chat!.lastSenderID != counselor.userID;
    return _ChatRow(
      key: const ValueKey('messages-counselor'),
      avatar: AdvisorAvatar(path: counselor.avatar, size: 50),
      name: counselor.name ?? counselor.username ?? 'مشاورت',
      tag: 'مشاورت',
      text: switch (chat?.lastText) {
        null => 'سلام کن و گفتگو رو شروع کن',
        final last => mine ? 'تو: $last' : last,
      },
      time: _when(chat?.lastAt),
      unread: chat?.unread ?? 0,
      onTap: () => _open(const ChatScreen()),
    );
  }

  static String _when(DateTime? at) {
    if (at == null) return '';
    final now = DateTime.now();
    final days = DateTime(now.year, now.month, now.day).difference(DateTime(at.year, at.month, at.day)).inDays;
    if (days <= 0) {
      return '${faDigits(at.hour).padLeft(2, '۰')}:${faDigits(at.minute).padLeft(2, '۰')}';
    }
    if (days == 1) return 'دیروز';
    return JalaliText.dayMonth(Jalali.fromDateTime(at));
  }

  Widget _header(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.only(bottomLeft: Radius.circular(48), bottomRight: Radius.circular(48)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
          child: Row(
            children: [
              IconButton(
                tooltip: 'بازگشت',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(SolarIconsOutline.altArrowRight, size: 22, color: AppColors.black1),
              ),
              const SizedBox(width: 4),
              const Expanded(
                child: ReText('پیام‌ها', textAlign: TextAlign.right, color: AppColors.black1, fontSize: 18, fontWeight: 1000),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChatRow extends StatelessWidget {
  const _ChatRow({
    super.key,
    required this.avatar,
    required this.name,
    required this.text,
    required this.time,
    required this.onTap,
    this.unread = 0,
    this.tag,
    this.leadingIcon,
    this.pinned = false,
  });

  final Widget avatar;
  final String name;
  final String text;
  final String time;
  final VoidCallback onTap;
  final int unread;
  final String? tag;
  final IconData? leadingIcon;
  final bool pinned;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: unread > 0 ? '$name، ${faDigits(unread)} پیام نخونده' : name,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(color: AppColors.black.withValues(alpha: 0.04), blurRadius: 16, offset: const Offset(0, 6)),
            ],
          ),
          child: Row(
            children: [
              avatar,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: ReText(name, textAlign: TextAlign.right, fontSize: 14.5, fontWeight: FontWeight.w900, maxLines: 1),
                        ),
                        if (tag != null) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                            decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(8)),
                            child: ReText(tag!, fontSize: 9.5, fontWeight: FontWeight.w800, color: AppColors.gray),
                          ),
                        ],
                        const Spacer(),
                        if (pinned) ...[
                          Icon(SolarIconsOutline.pin, size: 13, color: AppColors.gray.withValues(alpha: 0.8)),
                          const SizedBox(width: 4),
                        ],
                        ReText(time, fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColors.gray),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        if (leadingIcon != null) ...[
                          Icon(leadingIcon, size: 14, color: AppColors.gray),
                          const SizedBox(width: 4),
                        ],
                        Expanded(
                          child: ReText(
                            text,
                            textAlign: TextAlign.right,
                            fontSize: 12,
                            fontWeight: unread > 0 ? FontWeight.w800 : FontWeight.w600,
                            color: unread > 0 ? AppColors.black1 : AppColors.gray,
                            maxLines: 1,
                          ),
                        ),
                        if (unread > 0) ...[const SizedBox(width: 8), _Badge(unread)],
                      ],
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

/// The chat with «تیم سایمو»: the team's announcements in their place among
/// the messages, and each answer under the first name of whoever wrote it.
class TeamChatScreen extends StatefulWidget {
  const TeamChatScreen({super.key, this.repository});

  /// For tests; defaults to the store's.
  final MessagesRepository? repository;

  @override
  State<TeamChatScreen> createState() => _TeamChatScreenState();
}

class _TeamChatScreenState extends State<TeamChatScreen> {
  late final MessagesRepository _repository = widget.repository ??
      MessagesStore.instance.repository ??
      MessagesRepository(context.read<GraphQLRepository>());

  TeamChatInfo? _team;
  List<Announcement> _announcements = const [];
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    MessagesStore.instance.attach(_repository);
    unawaited(_load());
  }

  @override
  void dispose() {
    unawaited(MessagesStore.instance.refresh(force: true));
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final announcements = AnnouncementsStore.instance.repository?.inbox(limit: 30).catchError(
            (Object _) => const AnnouncementInbox(items: [], total: 0, unreadCount: 0),
          );
      final team = await MessagesStore.instance.ensureTeam();
      final inbox = await announcements;
      if (!mounted) return;
      setState(() {
        _team = team;
        _announcements = inbox?.items ?? const [];
      });
      // Opening the team chat is reading the team's announcements.
      if ((inbox?.unreadCount ?? 0) > 0) AnnouncementsStore.instance.markAllSeen();
      MessagesStore.instance.markTeamRead();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final team = _team;
    if (team == null) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: AppColors.gray1,
          appBar: AppBar(backgroundColor: AppColors.white, elevation: 0, foregroundColor: AppColors.black1),
          body: Center(
            child: _failed
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const ReText('گفتگو باز نشد. اینترنتت رو چک کن.', fontSize: 13.5, color: AppColors.gray, fontWeight: FontWeight.w700),
                      TextButton(
                        onPressed: _load,
                        child: const ReText('دوباره', fontSize: 13, fontWeight: FontWeight.w900, color: AppColors.primary),
                      ),
                    ],
                  )
                : const CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2.5),
          ),
        ),
      );
    }
    return ChatRoomScreen(
      key: ValueKey(team.chatID),
      chatID: team.chatID,
      targetUserID: team.teamUserID,
      title: kTeamChatName,
      extras: ChatRoomExtras(
        avatar: const TeamAvatar(size: 46),
        subtitle: 'معمولاً تا چند ساعت جواب می‌دیم',
        hintText: 'پیام به تیم سایمو...',
        staffNames: () => _repository.staffNames(team.chatID),
        timeline: [
          for (final item in _announcements)
            ChatTimelineItem(
              id: item.id,
              at: item.sentAt.toLocal(),
              builder: (context) => _AnnouncementBubble(item: item),
            ),
        ],
        empty: const _TeamWelcome(),
      ),
    );
  }
}

/// An announcement as a message from the team, on the incoming side.
class _AnnouncementBubble extends StatelessWidget {
  const _AnnouncementBubble({required this.item});

  final Announcement item;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.8),
          child: AnnouncementCard(item: item, onButton: () => openAnnouncementButton(context, item)),
        ),
      ),
    );
  }
}

class _TeamWelcome extends StatelessWidget {
  const _TeamWelcome();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TeamAvatar(size: 72),
            SizedBox(height: 16),
            ReText('سلام! ما تیم سایمو هستیم.', fontSize: 15, fontWeight: 1000, textAlign: TextAlign.center),
            SizedBox(height: 8),
            ReText(
              'سوالی داری، چیزی درست کار نمی‌کنه یا پیشنهادی داری؟ همین‌جا بنویس؛ معمولاً تا چند ساعت جواب می‌دیم.',
              fontSize: 12.5,
              color: AppColors.gray,
              textAlign: TextAlign.center,
              lineHeight: 1.8,
              maxLines: 4,
              overflow: TextOverflow.visible,
            ),
          ],
        ),
      ),
    );
  }
}

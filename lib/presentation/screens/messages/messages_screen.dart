import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/announcements/announcements_repository.dart';
import 'package:simo_learn/features/announcements/announcements_store.dart';
import 'package:simo_learn/data/notifications/active_chat_tracker.dart';
import 'package:simo_learn/features/team_chat/messages_store.dart';
import 'package:simo_learn/presentation/screens/announcements/announcements_screen.dart';
import 'package:simo_learn/presentation/screens/chat/advisor_widgets.dart';
import 'package:simo_learn/presentation/screens/chat/index.dart';
import 'package:simo_learn/presentation/screens/consultants/active_counselor_store.dart';
import 'package:simo_learn/presentation/screens/consultants/counseling_screen.dart';
import 'package:simo_learn/presentation/widgets/_widgets.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:simo_learn/utils/jalali_text.dart';
import 'package:solar_icons/solar_icons.dart';

/// The team's round logo, as an avatar.
/// The Saimo team's picture: the logo drawn in its own colours on a white
/// circle, with a blue tick for the official account where there is room.
class TeamAvatar extends StatelessWidget {
  const TeamAvatar({super.key, this.size = 50, this.verified = false});

  final double size;

  /// The blue «official account» tick at the corner.
  final bool verified;

  @override
  Widget build(BuildContext context) {
    final tick = size * 0.4;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: const Color(0xFFFCFCFC),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFE2E4EE), width: 1.2),
              boxShadow: [
                BoxShadow(color: const Color(0xFF181C30).withValues(alpha: 0.14), blurRadius: size * 0.28, offset: Offset(0, size * 0.07)),
              ],
            ),
            child: Center(child: SaimoMark(size: size * 0.5)),
          ),
          if (verified)
            Positioned(
              left: -size * 0.04,
              bottom: -size * 0.04,
              child: VerifiedTick(size: tick),
            ),
        ],
      ),
    );
  }
}

/// The Saimo mark: three navy petals and the orange dot, drawn so it stays
/// sharp at any size (the logo image has a white square around it).
class SaimoMark extends StatelessWidget {
  const SaimoMark({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: const _SaimoMarkPainter());
}

class _SaimoMarkPainter extends CustomPainter {
  const _SaimoMarkPainter();

  static const _navy = Color(0xFF181C30);
  static const _orange = Color(0xFFF04A23);

  @override
  void paint(Canvas canvas, Size size) {
    // In a 100 box: petals 26.7 wide from 21, a 4.6 gap; each petal is a
    // circle plus the square toward the centre (its sharp corner).
    final s = size.width / 100 * (100 / 58.6);
    canvas.translate(-21 * s, -21 * s);
    const r = 13.35;
    final navy = Paint()..color = _navy;
    void petal(double cx, double cy, double sx, double sy) {
      canvas.drawCircle(Offset(cx * s, cy * s), r * s, navy);
      canvas.drawRect(Rect.fromLTWH(sx * s, sy * s, r * s, r * s), navy);
    }

    petal(34.35, 34.35, 34.35, 34.35);
    petal(65.65, 34.35, 52.3, 34.35);
    petal(34.35, 65.65, 34.35, 52.3);
    canvas.drawCircle(Offset(65.65 * s, 65.65 * s), r * s, Paint()..color = _orange);
  }

  @override
  bool shouldRepaint(_SaimoMarkPainter old) => false;
}

/// A blue circle with a white tick: the official Saimo account.
class VerifiedTick extends StatelessWidget {
  const VerifiedTick({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('verified-tick'),
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF3B82F6),
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.white, width: size * 0.12),
      ),
      child: Icon(Icons.check_rounded, color: AppColors.onDark, size: size * 0.66),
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
        color: AppColors.onDark,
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
    // Live events keep the list current; it is fetched again only when the
    // last copy is old.
    await Future.wait([
      MessagesStore.instance.refresh(),
      AnnouncementsStore.instance.refresh(),
      if (repository != null)
        repository.inbox(limit: 1).then((inbox) {
          if (mounted) setState(() => _latestAnnouncement = inbox.items.firstOrNull);
        }).catchError((Object _) {}),
    ]);
  }

  Future<void> _open(Widget page) async {
    // Coming back changes nothing the live events have not already shown.
    await context.to<void>(page);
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
    final useAnnouncement =
        announcement != null && (chat?.lastAt == null || announcement.sentAt.toLocal().isAfter(chat!.lastAt!));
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
      avatar: const TeamAvatar(verified: true),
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
        onTap: () => _open(const CounselingScreen()),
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
                child: ReText('پیام‌ها',
                    textAlign: TextAlign.right, color: AppColors.black1, fontSize: 18, fontWeight: 1000),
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
                          child: ReText(name,
                              textAlign: TextAlign.right, fontSize: 14.5, fontWeight: FontWeight.w900, maxLines: 1),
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

/// The team's announcements as last shown, so the chat opens with them.
({String? me, List<Announcement> items})? _lastTeamAnnouncements;

class _TeamChatScreenState extends State<TeamChatScreen> {
  late final MessagesRepository _repository =
      widget.repository ?? MessagesStore.instance.repository ?? MessagesRepository(context.read<GraphQLRepository>());

  TeamChatInfo? _team;
  List<Announcement> _announcements = const [];
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    MessagesStore.instance.attach(_repository);
    // Known team and last announcements: the chat shows at once and the
    // announcements refresh behind it.
    _team = MessagesStore.instance.team;
    final last = _lastTeamAnnouncements;
    if (last != null && last.me == ActiveChatTracker.instance.currentUserID) _announcements = last.items;
    unawaited(_load());
  }

  @override
  void dispose() {
    MessagesStore.instance.markTeamRead();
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
      final items = inbox?.items ?? const <Announcement>[];
      _lastTeamAnnouncements = (me: ActiveChatTracker.instance.currentUserID, items: items);
      setState(() {
        _team = team;
        _announcements = items;
      });
      // Opening the team chat is reading the team's announcements.
      if ((inbox?.unreadCount ?? 0) > 0) AnnouncementsStore.instance.markAllSeen();
      MessagesStore.instance.markTeamRead();
    } catch (_) {
      // With the chat already showing, a failed refresh stays quiet.
      if (mounted && _team == null) setState(() => _failed = true);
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
                      const ReText('گفتگو باز نشد. اینترنتت رو چک کن.',
                          fontSize: 13.5, color: AppColors.gray, fontWeight: FontWeight.w700),
                      TextButton(
                        onPressed: _load,
                        child:
                            const ReText('دوباره', fontSize: 13, fontWeight: FontWeight.w900, color: AppColors.primary),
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
        // The tick sits beside the name in the header, not on the picture.
        avatar: const TeamAvatar(size: 46),
        subtitle: 'آنلاین',
        online: true,
        verified: true,
        intro: const _TeamIntroCard(),
        hintText: 'پیام به تیم سایمو...',
        // Students see the team, not which member answered (admins see that).
        incomingAvatar: () => const TeamAvatar(size: 30),
        messageLabels: ({int limit = 30, int offset = 0}) =>
            MessagesRepository(context.read<GraphQLRepository>()).sectionLabels(team.chatID, limit: limit, offset: offset),
        timeline: [
          for (final item in _announcements)
            ChatTimelineItem(
              id: item.id,
              at: item.sentAt.toLocal(),
              builder: (context) => _AnnouncementBubble(item: item),
            ),
        ],
        empty: const Center(child: SingleChildScrollView(child: _TeamIntroCard())),
      ),
    );
  }
}

/// An announcement in the team chat: a light card with the team's picture
/// beside it, like a message from the team. The large style (chosen by the
/// team) puts the picture across the top; the compact one shows it small
/// beside the title. «تازه» marks one not seen yet.
class _AnnouncementBubble extends StatelessWidget {
  const _AnnouncementBubble({required this.item});

  final Announcement item;

  @override
  Widget build(BuildContext context) {
    final local = item.sentAt.toLocal();
    final time = convertToPersianNumbers('${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}');
    final image = item.imageUrl;
    final large = image != null && item.largeOnHome;
    final thumb = image != null && !large ? (item.imageThumbUrl ?? image) : null;

    Widget picture(String url, {double? size}) => Image(
          image: announcementImage(url),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(width: size, height: size, color: AppColors.gray2),
          frameBuilder: (_, child, frame, sync) =>
              sync || frame != null ? child : Container(width: size, height: size, color: AppColors.gray2),
        );

    const fresh = _FreshPill();
    final card = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: const Color(0xFF181C30).withValues(alpha: 0.07), blurRadius: 20, offset: const Offset(0, 6))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (large)
            Stack(
              children: [
                AspectRatio(
                  key: const ValueKey('team-notice-large-image'),
                  aspectRatio: 2,
                  child: picture(image),
                ),
                if (!item.seen) const Positioned(top: 10, right: 10, child: fresh),
              ],
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (!item.seen && !large) ...[
                            const Align(alignment: AlignmentDirectional.centerStart, child: fresh),
                            const SizedBox(height: 6),
                          ],
                          ReText(
                            item.title,
                            fontSize: 14.5,
                            fontWeight: 1000,
                            color: AppColors.black1,
                            textAlign: TextAlign.right,
                            maxLines: null,
                            overflow: TextOverflow.visible,
                            lineHeight: 1.5,
                          ),
                          const SizedBox(height: 3),
                          ReText(
                            item.body,
                            fontSize: 12.5,
                            color: const ThemeColor(0xFF5A5C6C, 0xFFB4BAD4),
                            textAlign: TextAlign.right,
                            maxLines: null,
                            overflow: TextOverflow.visible,
                            lineHeight: 1.8,
                          ),
                        ],
                      ),
                    ),
                    if (thumb != null) ...[
                      const SizedBox(width: 12),
                      ClipRRect(
                        key: const ValueKey('team-notice-thumb'),
                        borderRadius: BorderRadius.circular(14),
                        child: picture(thumb, size: 62),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (item.hasButton)
                      GestureDetector(
                        key: ValueKey('announcement-button-${item.id}'),
                        onTap: () => openAnnouncementButton(context, item),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(12, 7, 15, 8),
                          decoration: BoxDecoration(color: const Color(0xFF181C30), borderRadius: BorderRadius.circular(20)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ReText(item.buttonLabel!, fontSize: 12.5, fontWeight: FontWeight.w900, color: AppColors.onDark),
                              const SizedBox(width: 4),
                              const Icon(SolarIconsOutline.altArrowLeft, size: 14, color: AppColors.onDark),
                            ],
                          ),
                        ),
                      ),
                    const Spacer(),
                    ReText(time, fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.gray),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return Padding(
      key: ValueKey('team-notice-${item.id}'),
      padding: const EdgeInsets.fromLTRB(22, 6, 18, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: card),
          const SizedBox(width: 6),
          const TeamAvatar(size: 30),
        ],
      ),
    );
  }
}

class _FreshPill extends StatelessWidget {
  const _FreshPill();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('team-notice-fresh'),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(99),
        boxShadow: [BoxShadow(color: AppColors.scrim.withValues(alpha: 0.08), blurRadius: 6)],
      ),
      child: const ReText('تازه', fontSize: 10.5, fontWeight: FontWeight.w900, color: AppColors.primary),
    );
  }
}

/// At the very top of the team chat (and alone when it is empty): who this is.
class _TeamIntroCard extends StatelessWidget {
  const _TeamIntroCard();

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const ValueKey('team-intro'),
      padding: const EdgeInsets.fromLTRB(30, 8, 30, 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [BoxShadow(color: const Color(0xFF181C30).withValues(alpha: 0.06), blurRadius: 20, offset: const Offset(0, 6))],
        ),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TeamAvatar(size: 52),
            SizedBox(height: 10),
            ReText('اینجا مستقیم با تیم سایمو حرف می‌زنی', fontSize: 14, fontWeight: 1000, textAlign: TextAlign.center),
            SizedBox(height: 4),
            ReText(
              'سوالی داری، چیزی درست کار نمی‌کنه یا پیشنهادی داری؟ همین‌جا بنویس؛ معمولاً تا چند ساعت جواب می‌دیم.',
              fontSize: 12,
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

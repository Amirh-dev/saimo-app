import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:simo_learn/features/study_hall/hall_avatar.dart';
import 'package:simo_learn/features/study_hall/hall_feeling.dart';
import 'package:simo_learn/features/study_hall/hall_mochi.dart';
import 'package:simo_learn/features/study_hall/study_hall_api.dart';
import 'package:simo_learn/presentation/screens/study_hall/study_hall_screen.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/utils/colors.dart';

const _warmTop = Color(0xFFFFE7B0), _warmBottom = Color(0xFFFFC566);

/// The light behind someone's face: the colours of the mood they picked
/// today, or the warm window without one.
LinearGradient hallFaceLight(HallAvatar avatar) {
  final f = avatar.look.feelingAt(DateTime.now());
  return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: f == null ? const [_warmTop, _warmBottom] : [Color(f.top), Color(f.bottom)]);
}

/// Today's mood in words, in its own colour: its name on small faces, a
/// [sentence] on the card.
class HallMoodPill extends StatelessWidget {
  const HallMoodPill(this.feeling, {super.key, this.sentence, this.edge});
  final HallFeeling feeling;
  final String? sentence;

  /// A ring in the colour behind it, where the pill sits over a face.
  final Color? edge;

  @override
  Widget build(BuildContext context) {
    final big = sentence != null;
    return Container(
      padding: big ? const EdgeInsets.symmetric(horizontal: 18, vertical: 7) : const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(
        color: Color(feeling.bottom),
        borderRadius: BorderRadius.circular(100),
        border: edge == null ? null : Border.all(color: edge!, width: 2),
      ),
      child: ReText(sentence ?? feeling.name,
          fontSize: big ? 15 : 10, fontWeight: 1000, color: AppColors.onLight, maxLines: 1, textAlign: TextAlign.center),
    );
  }
}

/// The card of someone in the hall: their character, first name and study.
/// With a [repository] it adds the week, all study, a locked outfit they
/// opened and their aquarium; without an answer it keeps to today.
Future<void> showHallPersonSheet(BuildContext context,
    {required String name,
    required HallAvatar avatar,
    required int todaySeconds,
    required bool studyingNow,
    bool isMe = false,
    StudyHallRepository? repository,
    String? userId,
    DateTime? dayStartedAt}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .9),
        padding: EdgeInsets.fromLTRB(20, 14, 20, 22 + MediaQuery.paddingOf(context).bottom),
        decoration: const BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 44, height: 5, decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(100))),
            const SizedBox(height: 16),
            Flexible(
              child: SingleChildScrollView(
                child: HallPersonCard(
                  name: isMe ? '$name (تو)' : name,
                  avatar: avatar,
                  todaySeconds: todaySeconds,
                  studyingNow: studyingNow,
                  isMe: isMe,
                  repository: repository,
                  userId: userId,
                  dayStartedAt: dayStartedAt,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class HallPersonCard extends StatefulWidget {
  const HallPersonCard(
      {super.key,
      required this.name,
      required this.avatar,
      required this.todaySeconds,
      required this.studyingNow,
      this.isMe = false,
      this.repository,
      this.userId,
      this.dayStartedAt});

  final String name;
  final HallAvatar avatar;
  final int todaySeconds;
  final bool studyingNow;
  final bool isMe;
  final StudyHallRepository? repository;

  /// Whose card; null with [isMe] asks for your own.
  final String? userId;
  final DateTime? dayStartedAt;

  @override
  State<HallPersonCard> createState() => _HallPersonCardState();
}

class _HallPersonCardState extends State<HallPersonCard> {
  HallProfile? _profile;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = widget.repository;
    if (repo == null || (widget.userId == null && !widget.isMe)) return;
    try {
      final p = await repo.profile(widget.userId);
      if (mounted) setState(() => _profile = p);
    } catch (_) {
      // An older backend, or they left the building: today is enough.
    }
  }

  String get _state {
    if (!widget.studyingNow) return widget.isMe ? 'الان استراحتی' : 'الان استراحته';
    final now = widget.isMe ? 'داری می‌خونی' : 'الان داره می‌خونه';
    final s = _profile?.sessionSeconds ?? 0;
    if (s < 60) return now;
    return '$now، ${s < 3600 ? '${s ~/ 60} دقیقه' : '${hallClock(s)} ساعت'} پیوسته';
  }

  @override
  Widget build(BuildContext context) {
    final p = _profile;
    final outfit = hallItem(HallSlot.outfit, widget.avatar.look.outfit);
    final badges = [
      if (outfit != null && outfit.hours > 0) _Badge(title: 'لباس ${outfit.name}', sub: 'با ${outfit.hours} ساعت باز شده'),
      if (p != null && p.fishCount > 0) _Badge(title: '${p.fishCount} ماهی در آکواریوم', sub: p.lastFish == null ? '' : 'آخری: ${p.lastFish}'),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: _bigFace(widget.avatar, me: widget.isMe)),
        const SizedBox(height: 10),
        ReText(widget.name, key: const ValueKey('person-name'), fontSize: 19, fontWeight: 1000, color: AppColors.black1, textAlign: TextAlign.center),
        if (widget.avatar.look.feelingAt(DateTime.now()) case final f?) ...[
          const SizedBox(height: 6),
          Center(child: HallMoodPill(f, key: const ValueKey('person-mood'), sentence: f.sentence(me: widget.isMe))),
          const SizedBox(height: 6),
        ] else
          const SizedBox(height: 2),
        ReText(_state, fontSize: 12, fontWeight: 900, color: widget.studyingNow ? AppColors.primary : AppColors.gray, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        Row(
          children: [
            _Stat(value: hallClock(widget.todaySeconds), label: 'امروز'),
            if (p != null) ...[
              const SizedBox(width: 8),
              _Stat(value: _hoursText(p.weekSeconds), label: 'ساعت در ۷ روز'),
              const SizedBox(width: 8),
              _Stat(value: _hoursText(p.totalSeconds), label: 'ساعت از اول'),
            ],
          ],
        ),
        if (p != null && p.weekDays.length == 7) ...[const SizedBox(height: 10), _Week(days: p.weekDays, today: widget.dayStartedAt ?? DateTime.now())],
        if (badges.isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(children: [
            for (var i = 0; i < badges.length; i++) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: badges[i])],
          ]),
        ],
        const SizedBox(height: 4),
      ],
    );
  }
}

/// Whole hours, or h:mm under one.
String _hoursText(int seconds) => seconds < 3600 ? hallClock(seconds) : '${seconds ~/ 3600}';

class _Stat extends StatelessWidget {
  const _Stat({super.key, required this.value, required this.label, this.color = AppColors.black1});
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(17)),
          child: Column(children: [
            ReText(value, fontSize: 18, fontWeight: 1000, color: color),
            ReText(label, fontSize: 10.5, fontWeight: 800, color: AppColors.gray),
          ]),
        ),
      );
}

/// The last seven days as windows: lit when there was study that day.
class _Week extends StatelessWidget {
  const _Week({required this.days, required this.today});
  final List<int> days;
  final DateTime today;

  /// Monday first, as [DateTime.weekday] counts.
  static const _letters = ['د', 'س', 'چ', 'پ', 'ج', 'ش', 'ی'];

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('person-week'),
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 9),
        decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(20)),
        child: Column(children: [
          Row(children: [
            const Expanded(child: ReText('هفت روز اخیر', fontSize: 12, fontWeight: 900, color: AppColors.black1, textAlign: TextAlign.right)),
            ReText('${days.where((d) => d > 0).length} پنجرهٔ روشن', fontSize: 11, fontWeight: 800, color: AppColors.gray),
          ]),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < days.length; i++)
                Column(children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(11),
                      color: days[i] > 0 ? null : AppColors.gray2,
                      gradient: days[i] > 0 ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_warmTop, _warmBottom]) : null,
                      border: i == days.length - 1 ? Border.all(color: AppColors.black1, width: 2) : null,
                    ),
                  ),
                  const SizedBox(height: 3),
                  ReText(i == days.length - 1 ? 'امروز' : _letters[today.subtract(Duration(days: days.length - 1 - i)).weekday - 1],
                      fontSize: 10, fontWeight: 800, color: AppColors.gray),
                ]),
            ],
          ),
        ]),
      );
}

class _Badge extends StatelessWidget {
  const _Badge({required this.title, required this.sub});
  final String title;
  final String sub;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(17)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ReText(title, fontSize: 11.5, fontWeight: 1000, color: AppColors.black1, maxLines: 1, overflow: TextOverflow.ellipsis),
          ReText(sub, fontSize: 10.5, fontWeight: 800, color: AppColors.gray, maxLines: 1, overflow: TextOverflow.ellipsis),
        ]),
      );
}

/// A window with someone's own character in colour (your floor, close up).
class HallFaceWindow extends StatelessWidget {
  const HallFaceWindow({super.key, required this.avatar, this.me = false, this.live = true, this.onTap, this.size = const Size(56, 50)});
  final HallAvatar avatar;
  final bool me;
  final bool live;
  final VoidCallback? onTap;
  final Size size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: live || me ? 1 : .6,
        child: Container(
          width: size.width,
          height: size.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: hallFaceLight(avatar),
            border: me ? Border.all(color: AppColors.primary, width: 2.5) : null,
            boxShadow: me ? const [BoxShadow(color: Color(0x55F14922), blurRadius: 16, spreadRadius: 1)] : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: SvgPicture.string(hallAvatarSvg(avatar), alignment: Alignment.bottomCenter),
        ),
      ),
    );
  }
}

/// Everybody on one سالن of your building today, with chips to switch سالن.
/// Tap someone for their card; the back arrow returns to the list.
Future<void> showHallFloorSheet(
  BuildContext context, {
  required StudyHallRepository repository,
  required StudyHall hall,
  required int floor,
  required int myFloor,
  required HallAvatar me,
  required int todaySeconds,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _FloorSheet(
        repository: repository, hall: hall, floor: floor, myFloor: myFloor, me: me, todaySeconds: todaySeconds),
  );
}

class _FloorSheet extends StatefulWidget {
  const _FloorSheet(
      {required this.repository,
      required this.hall,
      required this.floor,
      required this.myFloor,
      required this.me,
      required this.todaySeconds});
  final StudyHallRepository repository;
  final StudyHall hall;
  final int floor;
  final int myFloor;
  final HallAvatar me;
  final int todaySeconds;

  @override
  State<_FloorSheet> createState() => _FloorSheetState();
}

/// The pages of one floor fetched so far.
class _FloorPages {
  final people = <String, HallNeighbor>{};
  int fetched = 0;
  bool loaded = false, more = false, loading = false, failed = false;
}

class _FloorSheetState extends State<_FloorSheet> {
  late int _floor = widget.floor;
  final _pages = <int, _FloorPages>{};
  HallNeighbor? _person;
  bool _showMe = false;

  /// Opens with the chosen chip in sight.
  late final _chips = ScrollController(initialScrollOffset: math.max(0, widget.floor - 1) * 118.0);

  @override
  void initState() {
    super.initState();
    _load(_floor);
  }

  @override
  void dispose() {
    _chips.dispose();
    super.dispose();
  }

  _FloorPages _of(int f) => _pages.putIfAbsent(f, _FloorPages.new);

  Future<void> _load(int f) async {
    final page = _of(f);
    if (page.loading) return;
    page.loading = true;
    page.failed = false;
    if (mounted) setState(() {});
    try {
      final list = await widget.repository.floorPeople(f, offset: page.fetched);
      // People move between pages as timers start and stop: keep one of each.
      for (final n in list) {
        page.people[n.userId] = n;
      }
      page.fetched += list.length;
      page.more = list.length >= StudyHallRepository.floorPage;
      page.loaded = true;
    } catch (_) {
      page.failed = true;
    }
    page.loading = false;
    if (mounted) setState(() {});
  }

  void _pick(int f) {
    setState(() => _floor = f);
    if (!_of(f).loaded) _load(f);
  }

  @override
  Widget build(BuildContext context) {
    final card = _person != null || _showMe;
    final height = MediaQuery.sizeOf(context).height;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        height: card ? null : height * .86,
        constraints: BoxConstraints(maxHeight: height * .9),
        padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.paddingOf(context).bottom),
        decoration: const BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                  width: 44, height: 5, decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(100))),
            ),
            const SizedBox(height: 12),
            if (card) Flexible(child: SingleChildScrollView(child: _card())) else Expanded(child: _list(widget.hall)),
          ],
        ),
      ),
    );
  }

  Widget _card() {
    final n = _person;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: IconButton(
            key: const ValueKey('floor-person-back'),
            onPressed: () => setState(() {
              _person = null;
              _showMe = false;
            }),
            style: IconButton.styleFrom(backgroundColor: AppColors.gray1),
            // RTL: Material mirrors chevrons, so «back» is chevron_left.
            icon: const Icon(Icons.chevron_left_rounded, color: AppColors.black1),
          ),
        ),
        HallPersonCard(
          key: ValueKey('card-${n?.userId ?? 'me'}'),
          name: n == null ? 'تو' : n.name,
          avatar: n == null ? widget.me : (n.avatar ?? HallAvatar.fallback),
          todaySeconds: n?.todaySeconds ?? widget.todaySeconds,
          studyingNow: n?.studyingNow ?? widget.hall.studyingNow,
          isMe: n == null,
          repository: widget.repository,
          userId: n?.userId,
          dayStartedAt: widget.hall.dayStartedAt,
        ),
      ],
    );
  }

  Widget _list(StudyHall hall) {
    final f = hall.floors[_floor];
    final page = _of(_floor);
    final mine = _floor == widget.myFloor;
    Widget person(HallNeighbor n) => _Person(
          key: ValueKey('floor-person-${n.userId}'),
          avatar: n.avatar ?? HallAvatar.fallback,
          name: n.name,
          seconds: n.todaySeconds,
          live: n.studyingNow,
          onTap: () => setState(() => _person = n),
        );
    final me = _Person(
      key: const ValueKey('floor-me'),
      avatar: widget.me,
      name: 'تو',
      seconds: widget.todaySeconds,
      live: hall.studyingNow,
      me: true,
      onTap: () => setState(() => _showMe = true),
    );
    List<Widget> section(String title, int count, bool live) {
      final people = <Widget>[
        if (mine && hall.studyingNow == live) me,
        for (final n in page.people.values)
          if (n.studyingNow == live) person(n),
      ];
      if (people.isEmpty) return const [];
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(0, 15, 0, 9),
            child: Row(children: [
              Expanded(child: ReText(title, fontSize: 13, fontWeight: 1000, color: AppColors.black1, textAlign: TextAlign.right)),
              ReText('${math.max(count, people.length)} نفر', fontSize: 11, fontWeight: 800, color: AppColors.gray),
            ]),
          ),
        ),
        SliverGrid.count(crossAxisCount: 4, mainAxisSpacing: 10, crossAxisSpacing: 8, childAspectRatio: .72, children: people),
      ];
    }

    Widget note(Widget child) => SliverToBoxAdapter(child: SizedBox(height: 150, child: Center(child: child)));
    final retry = TextButton(
        onPressed: () => _load(_floor), child: const ReText('باز نشد؛ دوباره', fontSize: 13, fontWeight: 900, color: AppColors.black1));
    const spinner = CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.gray);

    return CustomScrollView(
      key: const ValueKey('floor-list'),
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ReText(hallFloorName(f), fontSize: 19, fontWeight: 1000, color: AppColors.black1),
                        ReText('${hall.title}، ${hallBandText(f)}', fontSize: 11.5, fontWeight: 700, color: AppColors.gray),
                      ],
                    ),
                  ),
                  if (mine)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                      decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(100)),
                      child: const ReText('سالن خودت', fontSize: 11, fontWeight: 1000, color: AppColors.black1),
                    ),
                ],
              ),
              const SizedBox(height: 11),
              Row(children: [
                _Stat(key: const ValueKey('floor-stat-people'), value: '${f.people}', label: 'نفر امروز'),
                const SizedBox(width: 8),
                _Stat(key: const ValueKey('floor-stat-live'), value: '${f.studyingNow}', label: 'الان می‌خونن', color: AppColors.primary),
                const SizedBox(width: 8),
                _Stat(key: const ValueKey('floor-stat-hours'), value: _hoursText(f.totalSeconds), label: 'ساعت روی هم'),
              ]),
              const SizedBox(height: 11),
              SizedBox(
                height: 36,
                child: ListView(
                  controller: _chips,
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (var i = 0; i < hall.floors.length; i++)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: GestureDetector(
                          key: ValueKey('floor-chip-$i'),
                          onTap: () => _pick(i),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                                color: i == _floor ? AppColors.inverse : AppColors.gray1, borderRadius: BorderRadius.circular(100)),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              if (i == widget.myFloor) ...[
                                Container(
                                    width: 6, height: 6, decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle)),
                                const SizedBox(width: 5),
                              ],
                              ReText(hallFloorName(hall.floors[i]),
                                  fontSize: 12, fontWeight: 900, color: i == _floor ? Colors.white : AppColors.black1),
                              const SizedBox(width: 5),
                              ReText('${hall.floors[i].people} نفر',
                                  fontSize: 10.5, fontWeight: 700, color: i == _floor ? const Color(0xFFBBBBC4) : AppColors.gray),
                            ]),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (!page.loaded)
          note(page.failed ? retry : spinner)
        else if (page.people.isEmpty && !mine)
          note(const ReText('امروز هنوز کسی اینجا نرسیده.', fontSize: 13, fontWeight: 800, color: AppColors.gray))
        else ...[
          ...section('الان دارن می‌خونن', f.studyingNow, true),
          ...section('امروز خوندن', f.people - f.studyingNow, false),
          if (page.more)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 14),
                child: page.loading
                    ? const Center(child: spinner)
                    : page.failed
                        ? retry
                        : TextButton(
                            key: const ValueKey('floor-more'),
                            onPressed: () => _load(_floor),
                            style: TextButton.styleFrom(
                                backgroundColor: AppColors.gray1, shape: const StadiumBorder(), minimumSize: const Size.fromHeight(44)),
                            child: const ReText('بقیه رو هم نشون بده', fontSize: 12.5, fontWeight: 1000, color: AppColors.black1),
                          ),
              ),
            ),
        ],
      ],
    );
  }
}

Widget _bigFace(HallAvatar avatar, {bool me = false}) => Container(
      width: 128,
      height: 128,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(36),
        gradient: hallFaceLight(avatar),
        border: me ? Border.all(color: AppColors.primary, width: 3) : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: SvgPicture.string(hallAvatarSvg(avatar, viewBox: '-62 -172 124 150'), alignment: Alignment.bottomCenter),
    );

class _Person extends StatelessWidget {
  const _Person(
      {super.key,
      required this.avatar,
      required this.name,
      required this.seconds,
      required this.live,
      required this.onTap,
      this.me = false});
  final HallAvatar avatar;
  final String name;
  final int seconds;
  final bool live;
  final bool me;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Opacity(
                  opacity: live || me ? 1 : .55,
                  child: Container(
                    width: 70,
                    height: 64,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: hallFaceLight(avatar),
                      border: me ? Border.all(color: AppColors.primary, width: 2.5) : null,
                    ),
                    clipBehavior: Clip.antiAlias,
                    // A little higher over a mood's name, so it leaves the mouth free.
                    child: SvgPicture.string(
                        hallAvatarSvg(avatar,
                            viewBox: avatar.look.feelingAt(DateTime.now()) == null ? '-62 -172 124 150' : '-62 -156 124 150'),
                        alignment: Alignment.bottomCenter),
                  ),
                ),
                if (live && !me)
                  Positioned(
                    top: 5,
                    right: 5,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                          color: AppColors.primary, shape: BoxShape.circle, border: Border.all(color: AppColors.whiteSec, width: 1.5)),
                    ),
                  ),
                if (avatar.look.feelingAt(DateTime.now()) case final f?)
                  Positioned(left: -6, right: -6, bottom: -7, child: Center(child: HallMoodPill(f, edge: AppColors.whiteSec))),
              ],
            ),
            const SizedBox(height: 8),
            ReText(name, fontSize: 11.5, fontWeight: 900, color: AppColors.black1, maxLines: 1, overflow: TextOverflow.ellipsis),
            ReText(hallClock(seconds),
                fontSize: 10.5, fontWeight: 700, color: AppColors.gray, maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      );
}

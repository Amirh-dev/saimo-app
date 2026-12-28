import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/study_hall/hall_avatar.dart';
import 'package:simo_learn/features/study_hall/study_hall_api.dart';
import 'package:simo_learn/presentation/screens/study_hall/hall_people.dart';
import 'package:simo_learn/presentation/screens/study_hall/study_hall_screen.dart' show hallClock;
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/utils/colors.dart';

/// «تالار ستارگان»: the roof of the last building (and of the shared one). From
/// 8 h on there is no higher floor: everybody sits under one glass dome,
/// unranked, their timers still counting, and each lights one star above
/// the building (design-previews/study-hall/observatory).

const observatoryGold = Color(0xFFFFD27A);
const _skyTop = Color(0xFF0F1230), _skyBottom = Color(0xFF262A5A);
const _starColor = Color(0xFFFFF1C9), _mine = Color(0xFFFF8A66);

/// The arrival sheet shows once per hall day.
const _seenKey = 'hall_observatory_seen_day';

// ------------------------------------------------------------------- stars

/// One star per person tonight (at most 60), spread over [area]. The same
/// day and count always give the same sky. Star 0 is yours when you are
/// there: it sits a third of the way across, clear of the edges.
List<Offset> observatoryStars(Rect area, int count, DateTime day) {
  final rnd = math.Random(day.year * 400 + day.month * 32 + day.day);
  return [
    for (var i = 0; i < math.min(count, 60); i++)
      i == 0
          ? Offset(area.left + area.width * .32, area.top + area.height * .55)
          : Offset(area.left + rnd.nextDouble() * area.width, area.top + rnd.nextDouble() * area.height),
  ];
}

/// Stars with faint constellation lines; [mine] gets an orange ring.
void paintObservatoryStars(Canvas canvas, List<Offset> stars, {int? mine}) {
  if (stars.isEmpty) return;
  final line = Paint()
    ..color = observatoryGold.withValues(alpha: .22)
    ..strokeWidth = 1;
  // Loose constellations: from a few stars, walk to the nearest free one.
  final used = <int>{};
  for (var start = 0; start < stars.length; start += 6) {
    var i = start;
    if (!used.add(i)) continue;
    for (var k = 0; k < 3; k++) {
      var best = -1;
      var bd = 80.0 * 80;
      for (var j = 0; j < stars.length; j++) {
        if (used.contains(j)) continue;
        final d = (stars[j] - stars[i]).distanceSquared;
        if (d < bd) {
          bd = d;
          best = j;
        }
      }
      if (best < 0) break;
      canvas.drawLine(stars[i], stars[best], line);
      used.add(best);
      i = best;
    }
  }
  final glow = Paint();
  for (var i = 0; i < stars.length; i++) {
    if (i == mine) continue;
    final r = 2.0 + (i * 7 % 5) * .35;
    glow.color = observatoryGold.withValues(alpha: .16);
    canvas.drawCircle(stars[i], r * 3, glow);
    canvas.drawPath(_star(stars[i], r * 1.5), Paint()..color = _starColor);
  }
  if (mine != null && mine < stars.length) {
    final c = stars[mine];
    canvas.drawCircle(c, 22, Paint()..color = _mine.withValues(alpha: .25));
    canvas.drawPath(_star(c, 6.5), Paint()..color = const Color(0xFFFFB199));
    canvas.drawCircle(
        c,
        12,
        Paint()
          ..color = _mine
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6);
  }
}

Path _star(Offset c, double r) {
  final p = Path();
  for (var i = 0; i < 10; i++) {
    final a = -math.pi / 2 + i * math.pi / 5, rr = i.isOdd ? r * .42 : r;
    final o = c + Offset(rr * math.cos(a), rr * math.sin(a));
    i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
  }
  return p..close();
}

/// The glass dome, base centred at [c] with radius [r].
void paintObservatoryDome(Canvas canvas, Offset c, double r) {
  final dome = Path()
    ..moveTo(c.dx - r, c.dy)
    ..arcTo(Rect.fromCircle(center: c, radius: r), math.pi, math.pi, false)
    ..close();
  final box = Rect.fromLTWH(c.dx - r, c.dy - r, 2 * r, r);
  canvas.drawPath(
    dome,
    Paint()..shader = const RadialGradient(center: Alignment.bottomCenter, radius: 1.1, colors: [Color(0x73FFB86B), Color(0x00FFB86B)]).createShader(box),
  );
  canvas.drawPath(
    dome,
    Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x4DA9CBFF), Color(0x12A9CBFF)]).createShader(box),
  );
  canvas.save();
  canvas.clipPath(dome);
  final rib = Paint()
    ..color = const Color(0xFFBFD6FF).withValues(alpha: .2)
    ..strokeWidth = 1;
  for (final deg in const [25, 50, 75, 90, 105, 130, 155]) {
    final t = deg * math.pi / 180;
    canvas.drawLine(c, c + Offset(-r * math.cos(t), -r * math.sin(t)), rib);
  }
  for (final k in const [.45, .72]) {
    canvas.drawLine(Offset(c.dx - r, c.dy - r * k), Offset(c.dx + r, c.dy - r * k), rib);
  }
  canvas.restore();
  canvas.drawPath(
      dome,
      Paint()
        ..color = const Color(0xFFBFD6FF).withValues(alpha: .7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2);
  // Bench under the people.
  canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(c.dx - r + 18, c.dy - 18, 2 * r - 36, 8), const Radius.circular(4)), Paint()..color = const Color(0xFF6B4A6E));
}

class _SkyPainter extends CustomPainter {
  _SkyPainter({required this.count, required this.day, required this.meThere});
  final int count;
  final DateTime day;
  final bool meThere;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_skyTop, _skyBottom]).createShader(Offset.zero & size),
    );
    final rnd = math.Random(5);
    for (var i = 0; i < 50; i++) {
      canvas.drawCircle(Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height), rnd.nextDouble() + .3,
          Paint()..color = Colors.white.withValues(alpha: .15 + rnd.nextDouble() * .4));
    }
    // Under the title and the count, so no star sits on the text.
    final stars = observatoryStars(Rect.fromLTWH(20, size.height - 170, size.width - 40, 140), count, day);
    paintObservatoryStars(canvas, stars, mine: meThere ? 0 : null);
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.count != count || old.day != day || old.meThere != meThere;
}

// ------------------------------------------------------------ arrival sheet

/// The once-a-day sheet on reaching the observatory. True: open it.
Future<bool> maybeShowObservatorySheet(BuildContext context, {required StudyHall hall, required int todaySeconds, required HallAvatar avatar}) async {
  final prefs = await SharedPreferences.getInstance();
  final day = hall.dayStartedAt.millisecondsSinceEpoch;
  if (prefs.getInt(_seenKey) == day || !context.mounted) return false;
  await prefs.setInt(_seenKey, day);
  if (!context.mounted) return false;
  final open = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (context) => _ArrivalSheet(hall: hall, todaySeconds: todaySeconds, avatar: avatar),
  );
  return open == true;
}

class _ArrivalSheet extends StatelessWidget {
  const _ArrivalSheet({required this.hall, required this.todaySeconds, required this.avatar});
  final StudyHall hall;
  final int todaySeconds;
  final HallAvatar avatar;

  @override
  Widget build(BuildContext context) {
    final h = todaySeconds ~/ 3600, m = todaySeconds % 3600 ~/ 60;
    final spent = m == 0 ? '$h ساعت' : '$h ساعت و $m دقیقه';
    Widget fact(String value, String label) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              ReText(value, fontSize: 16, fontWeight: 1000, color: AppColors.black1),
              ReText(label, fontSize: 10.5, fontWeight: 700, color: AppColors.gray),
            ]),
          ),
        );
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        padding: EdgeInsets.fromLTRB(18, 18, 18, 22 + MediaQuery.paddingOf(context).bottom),
        decoration: const BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: SizedBox(
                height: 170,
                child: Stack(children: [
                  Positioned.fill(child: CustomPaint(painter: _ArrivalArt())),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 10,
                    child: Center(child: SizedBox(width: 76, height: 76, child: SvgPicture.string(hallAvatarSvg(avatar, mood: 'happy')))),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            const ReText('رسیدی به تالار ستارگان!', key: ValueKey('observatory-arrived'), fontSize: 19, fontWeight: 1000, color: AppColors.black1, textAlign: TextAlign.right),
            const SizedBox(height: 6),
            ReText(
              'امروز $spent خوندی؛ یه روز کامل. ستاره‌ی تو هم بالای ساختمون روشن شد. تایمر همچنان می‌شمره و بقیه ساعتت رو می‌بینن، ولی این‌جا همه کنار هم‌اند. یادت نره استراحت هم بخشی از برنامه‌ست.',
              fontSize: 13,
              fontWeight: 700,
              color: AppColors.gray,
              lineHeight: 1.9,
              maxLines: 6,
              overflow: TextOverflow.visible,
              textAlign: TextAlign.right,
            ),
            const SizedBox(height: 12),
            Row(children: [
              fact('${math.max(1, hall.floors.last.people)}', 'نفر امشب این‌جا'),
              const SizedBox(width: 8),
              fact(hallClock(todaySeconds), 'امروزِ تو'),
              if (hall.fullDays > 0) ...[
                const SizedBox(width: 8),
                fact('${hall.fullDays}', 'شب در تالار، تا حالا'),
              ],
            ]),
            const SizedBox(height: 16),
            FilledButton(
              key: const ValueKey('observatory-open'),
              onPressed: () => Navigator.of(context).pop(true),
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(52), shape: const StadiumBorder()),
              child: const ReText('دیدن تالار ستارگان', fontSize: 15, fontWeight: 900, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArrivalArt extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.drawRect(box, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_skyTop, _skyBottom]).createShader(box));
    final rnd = math.Random(3);
    for (var i = 0; i < 40; i++) {
      canvas.drawCircle(Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height * .6), rnd.nextDouble() + .3,
          Paint()..color = Colors.white.withValues(alpha: .2 + rnd.nextDouble() * .5));
    }
    final base = Offset(size.width / 2, size.height - 6);
    // Your star, flying up out of the dome.
    final star = Offset(size.width * .24, 30);
    final trail = Path()
      ..moveTo(base.dx, base.dy - 60)
      ..quadraticBezierTo(base.dx - 40, base.dy - 120, star.dx, star.dy);
    for (final metric in trail.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 8) {
        canvas.drawCircle(metric.getTangentForOffset(d)!.position, 1.2, Paint()..color = observatoryGold.withValues(alpha: .8));
      }
    }
    paintObservatoryStars(canvas, [star], mine: 0);
    paintObservatoryDome(canvas, base, size.height * .72);
    canvas.drawRect(Rect.fromLTWH(0, size.height - 8, size.width, 8), Paint()..color = const Color(0xFF33375E));
  }

  @override
  bool shouldRepaint(_ArrivalArt old) => false;
}

// ---------------------------------------------------------------- inside

/// Everybody in the observatory tonight with first name and today's hours:
/// those studying now first, then a daily shuffle. Never ranked.
class ObservatoryScreen extends StatefulWidget {
  const ObservatoryScreen({super.key, required this.hall, required this.repository, required this.avatar, required this.todaySeconds, required this.meThere});

  final StudyHall hall;
  final StudyHallRepository repository;
  final HallAvatar avatar;
  final int todaySeconds;
  final bool meThere;

  static Future<void> open(BuildContext context,
          {required StudyHall hall, required StudyHallRepository repository, required HallAvatar avatar, required int todaySeconds, required bool meThere}) =>
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ObservatoryScreen(hall: hall, repository: repository, avatar: avatar, todaySeconds: todaySeconds, meThere: meThere),
      ));

  @override
  State<ObservatoryScreen> createState() => _ObservatoryScreenState();
}

class _ObservatoryScreenState extends State<ObservatoryScreen> {
  static const _page = 60;
  final _people = <HallNeighbor>[];
  bool _loading = true, _more = true, _failed = false;

  HallFloor get _roof => widget.hall.floors.last;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final page = await widget.repository.floorPeople(_roof.index, offset: _people.length);
      if (!mounted) return;
      setState(() {
        _people.addAll(page);
        _more = page.length >= _page;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final roof = _roof;
    final cards = <Widget>[
      if (widget.meThere)
        _PersonCard(
          key: const ValueKey('observatory-me'),
          name: 'تو',
          avatar: widget.avatar,
          seconds: widget.todaySeconds,
          live: widget.hall.studyingNow,
          me: true,
          onTap: () => showHallPersonSheet(context,
              name: 'من',
              avatar: widget.avatar,
              todaySeconds: widget.todaySeconds,
              studyingNow: widget.hall.studyingNow,
              isMe: true,
              repository: widget.repository,
              dayStartedAt: widget.hall.dayStartedAt),
        ),
      for (final n in _people)
        _PersonCard(
          key: ValueKey('observatory-${n.userId}'),
          name: n.name,
          avatar: n.avatar ?? HallAvatar.fallback,
          seconds: n.todaySeconds,
          live: n.studyingNow,
          onTap: () => showHallPersonSheet(context,
              name: n.name,
              avatar: n.avatar ?? HallAvatar.fallback,
              todaySeconds: n.todaySeconds,
              studyingNow: n.studyingNow,
              repository: widget.repository,
              userId: n.userId,
              dayStartedAt: widget.hall.dayStartedAt),
        ),
    ];
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF1B1F3F),
        body: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (_more && !_loading && !_failed && n.metrics.extentAfter < 300) _load();
            return false;
          },
          child: CustomScrollView(slivers: [
            SliverToBoxAdapter(
              child: SizedBox(
                height: 300 + MediaQuery.paddingOf(context).top,
                child: Stack(children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _SkyPainter(count: math.max(roof.people, 1), day: widget.hall.dayStartedAt, meThere: widget.meThere)),
                  ),
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: Column(children: [
                        Row(children: [
                          Material(
                            color: Colors.white.withAlpha(20),
                            shape: const CircleBorder(),
                            child: InkWell(
                              key: const ValueKey('observatory-back'),
                              customBorder: const CircleBorder(),
                              onTap: () => Navigator.of(context).maybePop(),
                              child: const SizedBox(width: 40, height: 40, child: Icon(Icons.chevron_left_rounded, color: Colors.white, size: 26)),
                            ),
                          ),
                          const Expanded(
                            child: Column(children: [
                              ReText('تالار ستارگان', fontSize: 17, fontWeight: 1000, color: Colors.white, textAlign: TextAlign.center),
                              ReText('امشب، بیشتر از ۸ ساعت مطالعه', fontSize: 11, fontWeight: 700, color: Color(0xFFB9BBCB), textAlign: TextAlign.center),
                            ]),
                          ),
                          const SizedBox(width: 40),
                        ]),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(color: Colors.white.withAlpha(26), borderRadius: BorderRadius.circular(100)),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Container(width: 7, height: 7, decoration: const BoxDecoration(color: Color(0xFF4ADE80), shape: BoxShape.circle)),
                            const SizedBox(width: 6),
                            Flexible(
                              child: ReText(observatoryCount(roof.people, roof.studyingNow),
                                  key: const ValueKey('observatory-count'), fontSize: 12, fontWeight: 800, color: Colors.white, maxLines: 1, overflow: TextOverflow.ellipsis),
                            ),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                ]),
              ),
            ),
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(18, 14, 18, 10),
                child: Row(children: [
                  ReText('همه کنار هم', fontSize: 14, fontWeight: 1000, color: Colors.white),
                  SizedBox(width: 8),
                  Expanded(
                    child: ReText('اول کسایی که الان می‌خونن', fontSize: 11, fontWeight: 800, color: Color(0xFFC9CBE6), textAlign: TextAlign.left, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ]),
              ),
            ),
            if (cards.isEmpty && !_loading && !_failed)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(28),
                  child: ReText('امشب هنوز کسی این‌جا نیست؛ از ۸ ساعت مطالعه به بعد می‌شه اومد.',
                      fontSize: 13, fontWeight: 800, color: Color(0xFFC9CBE6), textAlign: TextAlign.center, maxLines: 3),
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              sliver: SliverGrid.count(crossAxisCount: 4, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: .72, children: cards),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(bottom: 24 + MediaQuery.paddingOf(context).bottom),
                child: Center(
                  child: _loading
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white54, strokeWidth: 2.2))
                      : _failed
                          ? TextButton(onPressed: _load, child: const ReText('دوباره', fontSize: 13, fontWeight: 900, color: Colors.white))
                          : const SizedBox.shrink(),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _PersonCard extends StatelessWidget {
  const _PersonCard({super.key, required this.name, required this.avatar, required this.seconds, required this.live, required this.onTap, this.me = false});
  final String name;
  final HallAvatar avatar;
  final int seconds;
  final bool live;
  final bool me;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: me ? const Color(0xFF3B2530) : const Color(0xFF262A47),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: me ? const BorderSide(color: AppColors.primary, width: 2) : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Stack(children: [
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
                child: Column(children: [
                  Expanded(child: SvgPicture.string(hallAvatarSvg(avatar), alignment: Alignment.bottomCenter)),
                  if (avatar.look.feelingAt(DateTime.now()) case final f?) HallMoodPill(f),
                  ReText(name, fontSize: 11, fontWeight: 900, color: Colors.white, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ReText(hallClock(seconds), fontSize: 10.5, fontWeight: 900, color: observatoryGold),
                ]),
              ),
            ),
            const Positioned(top: 5, right: 8, child: Icon(Icons.star_rounded, size: 13, color: observatoryGold)),
            if (live)
              Positioned(
                top: 8,
                left: 8,
                child: Container(width: 7, height: 7, decoration: const BoxDecoration(color: Color(0xFF4ADE80), shape: BoxShape.circle)),
              ),
          ]),
        ),
      );
}

/// «امشب یک نفر این‌جاست» / «امشب ۴۱ نفر این‌جا هستن؛ ۹ نفر الان دارن می‌خونن».
String observatoryCount(int people, int live) {
  final here = people <= 1 ? 'امشب یک نفر این‌جاست' : 'امشب $people نفر این‌جا هستن';
  if (live <= 0) return here;
  return '$here؛ ${live == 1 ? 'یک نفر الان داره می‌خونه' : '$live نفر الان دارن می‌خونن'}';
}

/// «امشب یک ستاره …» rather than «۱ ستاره».
String observatoryStarsText(int people) =>
    people <= 1 ? 'امشب یک ستاره بالای ساختمون روشنه' : 'امشب $people ستاره بالای ساختمون روشنه';

/// The building card's line while you are in the observatory.
const observatoryLine = 'ستاره‌ی تو امشب روشنه';

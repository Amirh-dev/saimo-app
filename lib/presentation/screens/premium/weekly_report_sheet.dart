import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:simo_learn/features/premium/weekly_report.dart';
import 'package:simo_learn/features/profile/user_major.dart';
import 'package:simo_learn/features/study_hall/hall_avatar.dart';
import 'package:simo_learn/features/study_hall/hall_mochi.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/utils/jalali_text.dart';

/// One A4 page (794 × 1123 at 96 dpi) of the weekly report, drawn for the
/// screen and for the PDF alike (design-previews/premium-page/report.html).
/// It speaks about the student, for parents and counsellors.
class WeeklyReportSheet extends StatelessWidget {
  const WeeklyReportSheet({super.key, required this.report, required this.look});

  static const size = Size(794, 1123);

  final WeeklyReport report;
  final HallMochi look;

  @override
  Widget build(BuildContext context) {
    final r = report;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SizedBox.fromSize(
        size: size,
        child: ClipRect(
          child: ColoredBox(
            color: _paper,
            child: Stack(children: [
              const Positioned(right: -120, top: 300, child: _Blob(260, Color(0xFFF1ECFF))),
              const Positioned(left: -110, top: 560, child: _Blob(220, Color(0xFFE3F7EE))),
              const Positioned(right: -100, bottom: 130, child: _Blob(200, Color(0xFFFFE9F2))),
              Padding(
                padding: const EdgeInsets.fromLTRB(45, 26, 45, 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _Head(report: r, look: look),
                  const SizedBox(height: 10),
                  _Kpis(report: r),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 200,
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(flex: 125, child: _DaysBox(report: r)),
                      const SizedBox(width: 8),
                      Expanded(flex: 100, child: _PlanBox(report: r)),
                    ]),
                  ),
                  const SizedBox(height: 8),
                  _SubjectsBox(report: r),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 214,
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(flex: 125, child: _HoursBox(report: r)),
                      const SizedBox(width: 8),
                      Expanded(flex: 100, child: _WeeksBox(report: r)),
                    ]),
                  ),
                  const SizedBox(height: 8),
                  _Notes(report: r),
                  const SizedBox(height: 8),
                  const Expanded(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(child: _SignBox('یادداشت مشاور')),
                      SizedBox(width: 8),
                      Expanded(child: _SignBox('امضای ولی')),
                    ]),
                  ),
                  const SizedBox(height: 6),
                  Row(children: [
                    Expanded(
                      child: _T('این گزارش را سایمو از روی تایمر، برنامه و گزارش تسک‌های ${_first(r)} ساخته است.',
                          9.5, 700, _faint),
                    ),
                    const _T('saimo.app', 9.5, 700, _faint),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ helpers

const _paper = Color(0xFFFFFAF5);
const _ink = Color(0xFF3B3552);
const _muted = Color(0xFF6E6888);
const _soft = Color(0xFF8A84A2);
const _faint = Color(0xFFA9A3BE);
const _violet = Color(0xFF9B8AF0);
const _violetLight = Color(0xFFB7A8FF);
const _heat = [Color(0xFFF6F2EE), Color(0xFFFFDCC8), Color(0xFFFFB898), Color(0xFFF7906A), Color(0xFFE86A45)];

/// «۴:۰۵» (digits turn Persian in [ReText]).
String _hm(int seconds) {
  final m = (seconds / 60).round();
  return '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}';
}

String _first(WeeklyReport r) {
  final name = r.fullName.split(RegExp(r'\s+')).firstOrNull ?? '';
  return name.isEmpty ? 'دانش‌آموز' : name;
}

int _pct(int a, int b) => b <= 0 ? 0 : (a * 100 / b).round();

/// «۸ تا ۱۴ آذر» (or across months «۲۸ آبان تا ۴ آذر»).
String weeklyReportRange(DateTime start) {
  final a = Jalali.fromDateTime(start);
  final b = Jalali.fromDateTime(start.add(const Duration(days: 6)));
  return a.month == b.month ? '${a.day} تا ${b.day} ${JalaliText.month(b)}' : '${JalaliText.dayMonth(a)} تا ${JalaliText.dayMonth(b)}';
}

class _T extends StatelessWidget {
  const _T(this.text, this.size, this.weight, this.color, {this.align = TextAlign.right, this.lines});
  final String text;
  final double size;
  final int weight;
  final Color color;
  final TextAlign align;
  final int? lines;

  @override
  Widget build(BuildContext context) => ReText(text,
      fontSize: size,
      fontWeight: weight,
      color: color,
      textAlign: align,
      maxLines: lines,
      lineHeight: 1.6,
      overflow: lines == null ? TextOverflow.visible : TextOverflow.ellipsis);
}

class _Blob extends StatelessWidget {
  const _Blob(this.d, this.color);
  final double d;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      Container(width: d, height: d, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
}

class _Box extends StatelessWidget {
  const _Box({required this.title, required this.sub, required this.child});
  final String title;
  final String sub;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(15, 10, 15, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [BoxShadow(color: Color(0xFFF3EDE6), offset: Offset(0, 3))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _T(title, 14, 900, _ink),
          _T(sub, 10.5, 700, _soft),
          Expanded(child: child),
        ]),
      );
}

// ------------------------------------------------------------------ parts

class _Head extends StatelessWidget {
  const _Head({required this.report, required this.look});
  final WeeklyReport report;
  final HallMochi look;

  @override
  Widget build(BuildContext context) {
    final major = UserMajor.fromApi(report.major);
    final who = [if (report.fullName.isNotEmpty) report.fullName, if (major != null) 'رشتهٔ ${major.label}'].join('، ');
    return Container(
      height: 104,
      padding: const EdgeInsets.fromLTRB(20, 9, 14, 9),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFE9E2FF), Color(0xFFFDE3EF), Color(0xFFFFEBD9)], stops: [0, .55, 1]),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(children: [
        SizedBox(
          width: 96,
          child: SvgPicture.string(hallMochiSvg(look, viewBox: '-70 -160 140 156', mood: 'happy'), alignment: Alignment.bottomCenter),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
              child: const _T('سایمو', 12, 900, Color(0xFF7A62E0)),
            ),
            const _T('گزارش هفتگی مطالعه', 24, 900, _ink),
            if (who.isNotEmpty) _T(who, 12.5, 700, _muted),
          ]),
        ),
        Container(
          width: 120,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: Colors.white.withAlpha(190), borderRadius: BorderRadius.circular(18)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const _T('هفتهٔ', 11.5, 800, _muted, align: TextAlign.center),
            _T(weeklyReportRange(report.start), 15, 900, _ink, align: TextAlign.center),
            _T('${Jalali.fromDateTime(report.start.add(const Duration(days: 6))).year}', 11.5, 800, _muted, align: TextAlign.center),
          ]),
        ),
      ]),
    );
  }
}

class _Kpis extends StatelessWidget {
  const _Kpis({required this.report});
  final WeeklyReport report;

  Widget _kpi(Color bg, String label, String value, String unit, String note, {Color noteColor = _muted}) => Expanded(
        child: Container(
          height: 84,
          padding: const EdgeInsets.fromLTRB(13, 7, 13, 6),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(22)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _T(label, 11, 800, _muted),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              _T(value, 22, 900, _ink),
              if (unit.isNotEmpty) ...[const SizedBox(width: 4), Padding(padding: const EdgeInsets.only(bottom: 5), child: _T(unit, 11.5, 800, _muted))],
            ]),
            _T(note, 10.5, 900, noteColor, lines: 1),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final r = report;
    final change = r.previousStudySeconds > 0 ? _pct(r.studySeconds - r.previousStudySeconds, r.previousStudySeconds) : null;
    final idle = [
      for (final d in r.days)
        if (d.studySeconds == 0 && !d.start.isAfter(DateTime.now())) JalaliText.weekday(Jalali.fromDateTime(d.start)),
    ];
    return Row(children: [
      _kpi(
        const Color(0xFFEFEAFF),
        'کل مطالعه',
        _hm(r.studySeconds),
        'ساعت',
        change == null
            ? 'هفتهٔ قبل مطالعه‌ای ثبت نشده بود'
            : change >= 0
                ? '$change٪ بیشتر از هفتهٔ قبل'
                : '${-change}٪ کمتر از هفتهٔ قبل',
        noteColor: change == null ? _muted : (change >= 0 ? const Color(0xFF2E7A52) : const Color(0xFFB0363C)),
      ),
      const SizedBox(width: 8),
      _kpi(const Color(0xFFFFE9F2), 'تعهد به برنامه', r.plannedSeconds > 0 ? '${_pct(r.studySeconds, r.plannedSeconds)}٪' : '-', '',
          r.plannedSeconds > 0 ? 'از ${_hm(r.plannedSeconds)} ساعت برنامه' : 'برنامهٔ زمان‌دار نداشته است'),
      const SizedBox(width: 8),
      _kpi(const Color(0xFFE3F7EE), 'تست زده‌شده', '${r.totalQuestions}', 'تست',
          r.totalQuestions > 0 ? 'دقت ${_pct(r.correctAnswers, r.totalQuestions)}٪، ${r.correctAnswers} درست' : 'تستی گزارش نشده است'),
      const SizedBox(width: 8),
      _kpi(const Color(0xFFFFF3D1), 'روزهای فعال', '${r.activeDays}', 'از ۷ روز',
          idle.isEmpty ? 'هر روز درس خوانده است' : idle.length == 1 ? '${idle.first} مطالعه‌ای ثبت نشده' : '${idle.length} روز مطالعه‌ای ثبت نشده'),
    ]);
  }
}

class _DaysBox extends StatelessWidget {
  const _DaysBox({required this.report});
  final WeeklyReport report;

  @override
  Widget build(BuildContext context) {
    final days = report.days;
    final top = days.fold(0, (a, d) => math.max(a, d.studySeconds));
    final avg = report.studySeconds ~/ 7;
    return _Box(
      title: 'مطالعه در روزهای هفته',
      sub: 'ساعت مطالعهٔ هر روز و تسک‌های انجام‌شده؛ خط‌چین میانگین هفته است.',
      child: Column(children: [
        Expanded(
          child: LayoutBuilder(builder: (context, c) {
            final h = c.maxHeight - 18;
            return Stack(clipBehavior: Clip.none, children: [
              if (top > 0 && avg > 0)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: avg / top * h * .82,
                  child: Row(children: [
                    Expanded(child: CustomPaint(painter: _Dash(), child: const SizedBox(height: 2))),
                  ]),
                ),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final d in days)
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      if (d.studySeconds > 0) ...[
                        _T(_hm(d.studySeconds), 10, 900, _ink, align: TextAlign.center),
                        Container(
                          width: 34,
                          height: math.max(4, d.studySeconds / top * h * .82),
                          decoration: BoxDecoration(
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(12), bottom: Radius.circular(6)),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: d.studySeconds == top
                                  ? const [Color(0xFFFFB8D2), Color(0xFFF58AB4)]
                                  : const [_violetLight, _violet],
                            ),
                          ),
                        ),
                      ] else
                        const Padding(padding: EdgeInsets.only(bottom: 4), child: _T('ثبت نشده', 9.5, 800, _faint, align: TextAlign.center)),
                    ]),
                  ),
              ]),
            ]);
          }),
        ),
        const SizedBox(height: 4),
        Row(children: [
          for (final d in days)
            Expanded(
              child: Column(children: [
                _T(JalaliText.weekday(Jalali.fromDateTime(d.start)), 10, 800, _soft, align: TextAlign.center, lines: 1),
                _T(d.taskCount > 0 ? '${d.completedTasks} از ${d.taskCount} تسک' : '-', 9, 700, _faint, align: TextAlign.center, lines: 1),
              ]),
            ),
        ]),
      ]),
    );
  }
}

class _Dash extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xFFC9BFF5)
      ..strokeWidth = 2;
    for (var x = 0.0; x < size.width; x += 9) {
      canvas.drawLine(Offset(x, 1), Offset(math.min(x + 5, size.width), 1), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PlanBox extends StatelessWidget {
  const _PlanBox({required this.report});
  final WeeklyReport report;

  @override
  Widget build(BuildContext context) {
    final r = report;
    final rating = r.rating;
    final share = r.plannedSeconds > 0 ? (r.studySeconds / r.plannedSeconds).clamp(0.0, 1.0) : 0.0;
    return _Box(
      title: 'برنامه و گزارش تسک‌ها',
      sub: 'برنامه‌ای که ریخته و آنچه انجام داده است',
      child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: SizedBox(
              height: 16,
              child: Stack(children: [
                const Positioned.fill(child: ColoredBox(color: Color(0xFFF1ECFF))),
                FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: share,
                  child: Container(
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(99), gradient: const LinearGradient(colors: [_violetLight, _violet])),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 4),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            _T('انجام‌شده ${_hm(r.studySeconds)}', 10.5, 800, _muted),
            _T(r.plannedSeconds > 0 ? 'برنامه ${_hm(r.plannedSeconds)}' : 'بدون برنامهٔ زمان‌دار', 10.5, 800, _muted),
          ]),
        ]),
        Row(children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(11, 8, 11, 8),
              decoration: BoxDecoration(color: const Color(0xFFFFF6DA), borderRadius: BorderRadius.circular(18)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const _T('تسک‌های انجام‌شده', 10.5, 800, _muted),
                _T('${r.completedTasks} از ${r.taskCount}', 18, 900, _ink),
              ]),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(11, 8, 11, 8),
              decoration: BoxDecoration(color: const Color(0xFFF1ECFF), borderRadius: BorderRadius.circular(18)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const _T('امتیاز به خودش', 10.5, 800, _muted),
                _T(rating == null ? '-' : '${(rating * 10).round() / 10} از ۵'.replaceAll('.', '٫'), 18, 900, _ink),
              ]),
            ),
          ),
        ]),
      ]),
    );
  }
}

class _SubjectsBox extends StatelessWidget {
  const _SubjectsBox({required this.report});
  final WeeklyReport report;

  static const _cols = [96.0, 0.0, 50.0, 58.0, 64.0, 64.0];

  Widget _row(List<Widget> cells, {bool last = false}) => Container(
        padding: const EdgeInsets.symmetric(vertical: 3),
        decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: Color(0xFFF5F1EC), width: 1.5))),
        child: Row(children: [
          for (var i = 0; i < cells.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            _cols[i] == 0 ? Expanded(child: cells[i]) : SizedBox(width: _cols[i], child: cells[i]),
          ],
        ]),
      );

  Widget _acc(int? a) {
    if (a == null) return const _T('-', 11, 800, Color(0xFFC9C4D8), align: TextAlign.center);
    final (bg, fg) = a >= 70
        ? (const Color(0xFFDDF5E8), const Color(0xFF2E7A52))
        : a >= 60
            ? (const Color(0xFFFFF3D1), const Color(0xFF8A5A10))
            : (const Color(0xFFFFE3E3), const Color(0xFFB0363C));
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
        child: _T('$a٪', 10.5, 800, fg, align: TextAlign.center),
      ),
    );
  }

  Widget _dots(double? r) => r == null
      ? const _T('-', 11, 800, Color(0xFFC9C4D8), align: TextAlign.center)
      : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 1; i <= 5; i++)
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(shape: BoxShape.circle, color: i <= r.round() ? _violet : const Color(0xFFE9E2FF)),
            ),
        ]);

  @override
  Widget build(BuildContext context) {
    final subjects = report.subjects.take(8).toList();
    final top = subjects.fold(0, (a, s) => math.max(a, s.studySeconds));
    return Container(
      padding: const EdgeInsets.fromLTRB(15, 10, 15, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [BoxShadow(color: Color(0xFFF3EDE6), offset: Offset(0, 3))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const _T('به تفکیک درس', 14, 900, _ink),
        const _T('از روی تگ تسک‌ها؛ تسک‌های بدون تگ در «متفرقه» آمده‌اند.', 10.5, 700, _soft),
        const SizedBox(height: 4),
        if (subjects.isEmpty)
          const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: _T('این هفته درسی ثبت نشده است.', 11, 800, _faint, align: TextAlign.center))
        else ...[
          _row(const [
            _T('درس', 9.5, 800, _faint),
            _T('زمان مطالعه', 9.5, 800, _faint),
            SizedBox(),
            _T('تست', 9.5, 800, _faint, align: TextAlign.center),
            _T('دقت', 9.5, 800, _faint, align: TextAlign.center),
            _T('امتیاز به خود', 9.5, 800, _faint, align: TextAlign.center),
          ]),
          for (final (i, s) in subjects.indexed)
            _row(last: i == subjects.length - 1, [
              _T(s.name, 11, 800, s.misc ? _soft : _ink, lines: 1),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: SizedBox(
                  height: 11,
                  child: Stack(children: [
                    const Positioned.fill(child: ColoredBox(color: Color(0xFFF5F2FB))),
                    FractionallySizedBox(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: top == 0 ? 0 : s.studySeconds / top,
                      child: Container(
                        decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(99), gradient: const LinearGradient(colors: [_violetLight, _violet])),
                      ),
                    ),
                  ]),
                ),
              ),
              _T(_hm(s.studySeconds), 11, 800, _ink),
              _T(s.totalQuestions > 0 ? '${s.totalQuestions}' : '-', 11, 800, _ink, align: TextAlign.center),
              _acc(s.accuracy),
              _dots(s.rating),
            ]),
        ],
      ]),
    );
  }
}

/// Two-hour blocks from 6 to midnight, as in the mockup.
const _blocks = [6, 8, 10, 12, 14, 16, 18, 20, 22];

int _blockMinutes(WeeklyReport r, int day, int from) => r.minutesAt(day, from) + r.minutesAt(day, from + 1);

class _HoursBox extends StatelessWidget {
  const _HoursBox({required this.report});
  final WeeklyReport report;

  int _level(int minutes) => minutes == 0
      ? 0
      : minutes < 20
          ? 1
          : minutes < 50
              ? 2
              : minutes < 90
                  ? 3
                  : 4;

  @override
  Widget build(BuildContext context) {
    final r = report;
    return _Box(
      title: 'در چه ساعت‌هایی درس خوانده است؟',
      sub: 'از روی زمان شروع و پایان تایمرها؛ هرچه خانه پررنگ‌تر باشد، مطالعه بیشتر بوده است.',
      child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
        Row(children: [
          const SizedBox(width: 46),
          for (final b in _blocks) Expanded(child: _T('$b', 9, 800, _soft, align: TextAlign.center)),
        ]),
        for (var d = 0; d < 7; d++)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Row(children: [
              SizedBox(width: 46, child: _T(JalaliText.weekday(Jalali.fromDateTime(r.days[d].start)), 9, 800, _soft, lines: 1)),
              for (final b in _blocks)
                Expanded(
                  child: Container(
                    height: 11,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(color: _heat[_level(_blockMinutes(r, d, b))], borderRadius: BorderRadius.circular(5)),
                  ),
                ),
            ]),
          ),
        const SizedBox(height: 6),
        Row(children: [
          const _T('کمتر', 9.5, 800, _soft),
          for (final c in _heat)
            Container(
                width: 16, height: 10, margin: const EdgeInsets.symmetric(horizontal: 2), decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(4))),
          const _T('بیشتر', 9.5, 800, _soft),
        ]),
      ]),
    );
  }
}

class _WeeksBox extends StatelessWidget {
  const _WeeksBox({required this.report});
  final WeeklyReport report;

  @override
  Widget build(BuildContext context) {
    final weeks = report.weeks;
    final top = weeks.fold(0, (a, w) => math.max(a, w.$2));
    return _Box(
      title: 'چهار هفتهٔ اخیر',
      sub: 'کل ساعت مطالعه در هر هفته',
      child: LayoutBuilder(builder: (context, c) {
        final h = c.maxHeight - 44;
        return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (i, w) in weeks.indexed)
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                _T(_hm(w.$2), 10, 900, _ink, align: TextAlign.center),
                Container(
                  width: 42,
                  height: top == 0 ? 4 : math.max(4, w.$2 / top * h),
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(12), bottom: Radius.circular(6)),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: i == weeks.length - 1
                          ? const [Color(0xFF8EE0B8), Color(0xFF5FC496)]
                          : const [Color(0xFFCDEFDF), Color(0xFFCDEFDF)],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                _T(i == weeks.length - 1 ? 'این هفته' : JalaliText.dayMonth(Jalali.fromDateTime(w.$1)), 9.5, 800, _soft,
                    align: TextAlign.center, lines: 1),
              ]),
            ),
        ]);
      }),
    );
  }
}

/// Up to three plain notes from the numbers.
List<String> weeklyReportNotes(WeeklyReport r) {
  final first = _first(r);
  if (r.empty) return ['این هفته مطالعه یا تسکی برای $first ثبت نشده است.'];
  String dur(int seconds) {
    final m = (seconds / 60).round();
    final h = m ~/ 60, rest = m % 60;
    if (h > 0 && rest > 0) return '$h ساعت و $rest دقیقه';
    return h > 0 ? '$h ساعت' : '$rest دقیقه';
  }

  final notes = <String>[];
  final topSubject = r.subjects.where((s) => !s.misc && s.studySeconds > 0).firstOrNull;
  final diff = r.studySeconds - r.previousStudySeconds;
  final subjectPart = topSubject == null ? '' : ' و بیشترین زمان را به ${topSubject.name} داده است';
  if (r.previousStudySeconds == 0 || (diff / 60).round() == 0) {
    notes.add('$first این هفته ${dur(r.studySeconds)} درس خوانده است$subjectPart.');
  } else {
    notes.add('$first این هفته ${dur(diff.abs())} ${diff > 0 ? 'بیشتر' : 'کمتر'} از هفتهٔ قبل درس خوانده است$subjectPart.');
  }
  // The busiest four hours (two neighbouring blocks).
  var best = 0, bestFrom = -1;
  for (var h = 0; h < 22; h += 2) {
    var first = 0, m = 0;
    for (var d = 0; d < 7; d++) {
      first += _blockMinutes(r, d, h);
      m += _blockMinutes(r, d, h) + _blockMinutes(r, d, h + 2);
    }
    // A window must start in a studied block: 16 to 20, not 14 to 18.
    if (first > 0 && m > best) (best, bestFrom) = (m, h);
  }
  if (bestFrom >= 0 && r.studySeconds > 0) notes.add('بیشتر مطالعهٔ او بین ساعت $bestFrom تا ${bestFrom + 4} بوده است.');
  final tested = [for (final s in r.subjects) if (!s.misc && s.totalQuestions >= 10) s];
  final undone = r.taskCount - r.completedTasks;
  final undonePart = undone > 0 ? '$undone تسک انجام نشد' : '';
  if (tested.length >= 2) {
    tested.sort((a, b) => a.accuracy!.compareTo(b.accuracy!));
    final low = tested.first;
    notes.add('دقت تست‌های ${low.name} (${low.accuracy}٪) از درس‌های دیگر کمتر است${undonePart.isEmpty ? '.' : ' و $undonePart.'}');
  } else if (undonePart.isNotEmpty) {
    notes.add('از ${r.taskCount} تسک برنامه، $undonePart.');
  } else if (r.taskCount > 0) {
    notes.add('همهٔ ${r.taskCount} تسک برنامه انجام شد.');
  }
  return notes;
}

class _Notes extends StatelessWidget {
  const _Notes({required this.report});
  final WeeklyReport report;

  static const _tints = [Color(0xFFE9F8F0), Color(0xFFFFF0E5), Color(0xFFFFF6D6)];

  @override
  Widget build(BuildContext context) {
    final notes = weeklyReportNotes(report);
    return Container(
      padding: const EdgeInsets.fromLTRB(15, 9, 15, 9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [BoxShadow(color: Color(0xFFF3EDE6), offset: Offset(0, 3))],
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const _T('نکته‌های این هفته', 14, 900, _ink),
            for (final (i, n) in notes.indexed)
              Container(
                margin: const EdgeInsets.only(top: 3),
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 2),
                decoration: BoxDecoration(color: _tints[i % 3], borderRadius: BorderRadius.circular(12)),
                child: _T(n, 11, 600, _ink),
              ),
          ]),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 62,
          height: 62,
          child: SvgPicture.string(hallMochiSvg(const HallMochi(color: 7, hair: 'none', outfit: 'tee', acc: 'glasses'), viewBox: '-66 -164 132 160', mood: 'happy')),
        ),
      ]),
    );
  }
}

class _SignBox extends StatelessWidget {
  const _SignBox(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _DashedBorder(),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
          decoration: BoxDecoration(color: Colors.white.withAlpha(150), borderRadius: BorderRadius.circular(22)),
          alignment: AlignmentDirectional.topStart,
          child: _T(label, 11, 900, _soft),
        ),
      );
}

class _DashedBorder extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(22)));
    final p = Paint()
      ..color = const Color(0xFFE3DCF3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, math.min(d + 6, metric.length)), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

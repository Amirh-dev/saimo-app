import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/box_art.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/presentation/screens/notes/package_screens.dart';
import 'package:simo_learn/presentation/screens/notes/review_screen.dart';
import 'package:simo_learn/presentation/screens/notes/sample_screens.dart';
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';

// From bought cards to the first review: which chapter, how many new cards a
// day, then today's cards. A whole package never lands on one day.

/// The choices of new cards a day.
const _perDayChoices = [10, 20, 30];
const _suggestedPerDay = 20;

/// Cards beyond this don't go into the box all at once.
const kAllAtOnceLimit = 20;

/// The choices worth offering for [count] cards: none after the first one that
/// already covers them all.
List<int> perDayChoices(int count) => [
      for (final (i, n) in _perDayChoices.indexed)
        if (i == 0 || _perDayChoices[i - 1] < count) n,
    ];

/// A part's place in its book and its own name: «فصل ۲، گوارش» → (۲, گوارش).
(String?, String) chapterOf(String name) {
  final m = RegExp(r'^فصل\s*([0-9۰-۹]+)\s*[،:|]\s*(.+)$').firstMatch(name.trim());
  return m == null ? (null, name) : (m[1], m[2]!);
}

/// The days of a plan as rows: today, tomorrow, the day after, then the rest
/// together.
List<(String, int)> planRows(List<int> days) => [
      for (final (i, n) in days.take(3).indexed) (const ['امروز', 'فردا', 'پس‌فردا'][i], n),
      if (days.length == 4) ('سه روز دیگر', days[3]),
      if (days.length > 4) ('${faNum(days.length - 3)} روز بعد از آن', days.skip(3).fold(0, (a, b) => a + b)),
    ];

int _minutes(int cards) => (cards * 15 / 60).ceil();

/// Hand-picking from [parts]. «همه» on a long list asks how many a day
/// instead of putting them all on today.
Future<void> pickNoteCards(BuildContext context, List<StoreNote> parts, {String? title}) async {
  final nav = Navigator.of(context);
  final all = await nav.push<bool>(MaterialPageRoute(builder: (_) => CardPickScreen(parts: parts, title: title)));
  if (all == true) await nav.push<void>(MaterialPageRoute(builder: (_) => StartCardsScreen(parts: parts)));
}

enum _Step { chapter, daily, ready }

class StartCardsScreen extends StatefulWidget {
  const StartCardsScreen({super.key, required this.parts, this.justBought = false});

  /// What was bought; the parts with cards are the chapters to start with.
  final List<StoreNote> parts;
  final bool justBought;

  @override
  State<StartCardsScreen> createState() => _StartCardsScreenState();
}

class _StartCardsScreenState extends State<StartCardsScreen> {
  static const _perDayKey = 'notes.new_cards_per_day';

  late final List<StoreNote> _parts = [for (final n in widget.parts) if (!n.isExam && n.cardCount > 0) n];
  late final List<String> _names = distinctNames([for (final n in _parts) n.title]);
  late int _at = _firstWaiting;
  late _Step _step = _parts.length > 1 ? _Step.chapter : _Step.daily;
  int _perDay = _suggestedPerDay;
  List<int> _days = const [];
  bool _busy = false;

  int get _firstWaiting {
    final i = _parts.indexWhere((n) => _inBox(n) == 0);
    return i < 0 ? 0 : i;
  }

  static int _inBox(StoreNote n) => n.progress?.cardsInBox ?? 0;

  StoreNote get _part => _parts[_at];

  /// Some of the cards are already in the box, so how many are still new
  /// isn't known here.
  bool get _started => _inBox(_part) > 0;

  List<int> get _choices => _started ? _perDayChoices : perDayChoices(_part.cardCount);
  int get _chosen => _choices.contains(_perDay) ? _perDay : _choices.last;

  @override
  void initState() {
    super.initState();
    unawaited(_loadPerDay());
  }

  Future<void> _loadPerDay() async {
    try {
      final kept = (await SharedPreferences.getInstance()).getInt(_perDayKey);
      if (kept != null && _perDayChoices.contains(kept) && mounted) setState(() => _perDay = kept);
    } catch (_) {}
  }

  Future<void> _keepPerDay(int n) async {
    try {
      await (await SharedPreferences.getInstance()).setInt(_perDayKey, n);
    } catch (_) {}
  }

  Future<void> _start() async {
    final repo = NotesStore.instance.repository;
    if (repo == null || _busy) return;
    final perDay = _chosen;
    setState(() => _busy = true);
    try {
      final days = await repo.startNoteCards(_part.id, perDay);
      unawaited(_keepPerDay(perDay));
      NotesStore.instance.changed();
      if (!mounted) return;
      if (days.isEmpty) {
        showReToast(context, 'همهٔ این کارت‌ها را یک بار دیده‌اید.', ReToastType.info);
        Navigator.of(context).pop();
        return;
      }
      setState(() {
        _days = days;
        _step = _Step.ready;
      });
    } catch (error) {
      if (mounted) showReToast(context, errorText(error, 'کارت‌ها اضافه نشد. دوباره امتحان کنیدید.'), ReToastType.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickByHand() async {
    final nav = Navigator.of(context);
    final all = await nav.push<bool>(MaterialPageRoute(builder: (_) => CardPickScreen(parts: [_part], title: _names[_at])));
    if (!mounted) return;
    if (all == true) {
      setState(() => _step = _Step.daily);
    } else {
      nav.pop();
    }
  }

  Future<void> _review() async {
    await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => ReviewScreen(noteId: _part.id)));
    NotesStore.instance.changed();
  }

  @override
  Widget build(BuildContext context) {
    if (_parts.isEmpty) return const NotesPage(child: NotesTopBar(title: 'فلش‌کارت‌ها', close: true));
    final back = _step == _Step.daily && _parts.length > 1;
    return PopScope(
      canPop: !back && !_busy,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && back && !_busy) setState(() => _step = _Step.chapter);
      },
      child: switch (_step) { _Step.chapter => _chapters(), _Step.daily => _daily(), _Step.ready => _ready() },
    );
  }

  // ---------------- which chapter

  Widget _chapters() {
    final chapters = [for (final n in _names) chapterOf(n)];
    final book = chapters.every((c) => c.$1 != null);
    return NotesPage(
      bottom: _Foot(
        text: book ? 'ادامه با فصل ${toPersianNumber(chapters[_at].$1!)}' : 'ادامه',
        onTap: () => setState(() => _step = _Step.daily),
        quiet: 'خودم کارت‌ها را یکی‌یکی انتخاب می‌کنم',
        onQuiet: _pickByHand,
      ),
      child: ListView(padding: const EdgeInsets.only(bottom: 16), children: [
        NotesTopBar(title: widget.justBought ? 'بسته برای شما باز شد' : 'اضافه کردن کارت‌ها', close: true),
        _Head(
          title: book ? 'الان کدام فصل را می‌خوانید؟' : 'از کدام دسته شروع می‌کنید؟',
          body: book
              ? 'از همان فصل شروع می‌کنیم. بقیهٔ فصل‌ها را هر وقت خواستید اضافه کنید.'
              : 'از همان دسته شروع می‌کنیم. بقیه را هر وقت خواستید اضافه کنید.',
        ),
        _elsewhere(),
        for (final (i, n) in _parts.indexed)
          _Choice(
            on: i == _at,
            label: _names[i],
            onTap: () => setState(() => _at = i),
            lead: ChapterBadge(index: i, number: chapters[i].$1),
            title: chapters[i].$2,
            sub: switch (_inBox(n)) {
              0 => '${faNum(n.cardCount)} کارت',
              final b when b >= n.cardCount => '${faNum(n.cardCount)} کارت، در جعبه',
              final b => '${faNum(b)} کارت از ${faNum(n.cardCount)} در جعبه',
            },
          ),
      ]),
    );
  }

  /// Where the rest of the package went.
  Widget _elsewhere() {
    final notes = widget.parts.any((n) => !n.isExam && !n.isDeck), exams = widget.parts.any((n) => n.isExam);
    if (!widget.justBought || (!notes && !exams)) return const SizedBox.shrink();
    final what = [if (notes) 'جزوه‌ها', if (exams) 'آزمون‌ها'].join(' و ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: Row(children: [
        const Icon(Icons.check_circle_rounded, size: 20, color: kRightInk),
        const SizedBox(width: 8),
        Expanded(child: NText('$what هم در کوله‌پشتی شما هستند.', size: 13, weight: 800, maxLines: 1)),
      ]),
    );
  }

  // ---------------- how many a day

  Widget _daily() {
    final count = _part.cardCount;
    return NotesPage(
      bottom: _Foot(
        text: 'شروع با روزی ${faNum(_chosen)} کارت',
        busy: _busy,
        onTap: _start,
        quiet: 'بعداً هم می‌توانید این عدد را تغییر دهید',
      ),
      child: ListView(padding: const EdgeInsets.only(bottom: 16), children: [
        NotesTopBar(title: _names[_at], close: _parts.length == 1),
        _Head(
          title: 'هر روز چند کارت تازه؟',
          body: _started
              ? 'کارت‌هایی که هنوز ندیده‌اید، از امروز با همین تعداد می‌آیند.'
              : 'این‌جا ${faNum(count)} کارت دارید. لازم نیست همه را یک‌باره مرور کنید؛ هر روز چند کارت تازه به شما می‌دهیم.',
        ),
        if (_parts.length == 1) _elsewhere(),
        for (final n in _choices)
          _Choice(
            on: n == _chosen,
            label: '${faNum(n)} کارت تازه در روز',
            onTap: _busy ? null : () => setState(() => _perDay = n),
            lead: SizedBox(width: 52, child: NText(faNum(n), size: 32, weight: 1000, align: TextAlign.center, maxLines: 1)),
            title: 'کارت تازه در روز',
            pill: n == _suggestedPerDay ? 'پیشنهاد ما' : null,
            sub: _started || n >= count
                ? 'روز اول حدود ${faNum(_minutes(_started ? n : count))} دقیقه'
                : 'روز اول حدود ${faNum(_minutes(n))} دقیقه، همه در ${faNum((count / n).ceil())} روز',
          ),
        Container(
          margin: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Kit.blue, borderRadius: BorderRadius.circular(22)),
          child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: EdgeInsets.only(top: 2), child: BoxIcon(size: 22, color: Kit.blueInk)),
            SizedBox(width: 10),
            Expanded(
              child: NText('کارت‌هایی که قبلاً دیده‌اید هم در روز مناسب برمی‌گردند تا فراموششان نکنید.', size: 12.5, weight: 700, height: 1.8),
            ),
          ]),
        ),
      ]),
    );
  }

  // ---------------- today's cards

  Widget _ready() {
    final today = _days.first;
    final rows = planRows(_days);
    return NotesPage(
      bottom: today > 0
          ? _Foot(text: 'شروع مرور', icon: Icons.play_arrow_rounded, onTap: _review, quiet: 'بعداً مرور می‌کنم', onQuiet: () => Navigator.of(context).pop())
          : _Foot(text: 'باشه', onTap: () => Navigator.of(context).pop()),
      child: ListView(padding: const EdgeInsets.only(bottom: 16), children: [
        const NotesTopBar(title: '', close: true),
        const SizedBox(height: 24),
        const Center(child: SizedBox(width: BoxArt.width, height: 180, child: BoxArt(state: BoxArtState.many))),
        const SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(children: [
            NText(today > 0 ? '${faNum(today)} کارت امروز شما آماده است' : 'کارت‌های تازه از فردا می‌آیند',
                size: 23, weight: 1000, align: TextAlign.center, height: 1.5),
            const SizedBox(height: 4),
            NText(today > 0 ? 'حدود ${faNum(_minutes(today))} دقیقه وقت می‌برد.' : 'امروز به اندازهٔ کافی کارت تازه دیده‌اید.',
                size: 14, weight: 700, color: AppColors.gray, align: TextAlign.center),
          ]),
        ),
        if (rows.length > 1) ...[
          const SizedBox(height: 26),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(22), boxShadow: notesSoftShadow),
            child: Column(children: [
              for (final (i, (day, n)) in rows.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(children: [
                    Container(width: 10, height: 10, decoration: BoxDecoration(color: i == 0 ? AppColors.primary : AppColors.gray2, shape: BoxShape.circle)),
                    const SizedBox(width: 10),
                    Expanded(child: NText(day, size: 13.5, weight: i == 0 ? 900 : 700, maxLines: 1)),
                    NText(n == 0 ? 'کارت تازه نیست' : '${faNum(n)} کارت تازه',
                        size: 12.5, weight: i == 0 ? 900 : 600, color: i == 0 ? AppColors.black1 : AppColors.gray, maxLines: 1),
                  ]),
                ),
            ]),
          ),
        ],
      ]),
    );
  }
}

class _Head extends StatelessWidget {
  const _Head({required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          NText(title, size: 21, weight: 1000, height: 1.6),
          NText(body, size: 13, weight: 600, color: AppColors.gray, height: 1.8),
        ]),
      );
}

/// One row to choose: dark outline and tick when it is the one.
class _Choice extends StatelessWidget {
  const _Choice({required this.on, required this.label, required this.onTap, required this.lead, required this.title, required this.sub, this.pill});
  final bool on;
  final String label;
  final VoidCallback? onTap;
  final Widget lead;
  final String title;
  final String sub;
  final String? pill;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        label: '$label، $sub',
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            margin: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
            decoration: BoxDecoration(
              color: AppColors.whiteSec,
              borderRadius: BorderRadius.circular(20),
              boxShadow: notesSoftShadow,
              border: Border.all(color: on ? AppColors.black1 : Colors.transparent, width: 1.8),
            ),
            child: Row(children: [
              lead,
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(child: NText(title, size: 14.5, weight: 900, maxLines: 1)),
                    if (pill != null) ...[const SizedBox(width: 8), NPill(pill!, background: kRightSoft, color: kRightInk)],
                  ]),
                  NText(sub, size: 12, weight: 600, color: AppColors.gray, maxLines: 1),
                ]),
              ),
              const SizedBox(width: 8),
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: on ? AppColors.inverse : AppColors.whiteSec,
                  shape: BoxShape.circle,
                  border: Border.all(color: on ? AppColors.inverse : const ThemeColor(0xFFCFD3DC, 0xFF273C73), width: 1.6),
                ),
                child: on ? const Icon(Icons.check_rounded, size: 17, color: Colors.white) : null,
              ),
            ]),
          ),
        ),
      );
}

/// The orange button and a quiet line under it.
class _Foot extends StatelessWidget {
  const _Foot({required this.text, required this.onTap, this.icon, this.quiet, this.onQuiet, this.busy = false});
  final String text;
  final VoidCallback onTap;
  final IconData? icon;
  final String? quiet;
  final VoidCallback? onQuiet;
  final bool busy;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(
            button: true,
            child: GestureDetector(
              onTap: busy ? null : onTap,
              child: Container(
                height: 56,
                decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(100)),
                child: busy
                    ? const Center(child: ReDotsLoader(color: Colors.white))
                    : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        if (icon != null) ...[
                          // Play points right (▶), as on every player.
                          Directionality(textDirection: TextDirection.ltr, child: Icon(icon, size: 24, color: Colors.white)),
                          const SizedBox(width: 6),
                        ],
                        NText(text, size: 16, weight: 900, color: Colors.white, maxLines: 1),
                      ]),
              ),
            ),
          ),
          if (quiet != null)
            if (onQuiet == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: NText(quiet!, size: 13, weight: 700, color: AppColors.gray, align: TextAlign.center, maxLines: 1),
              )
            else
              TextButton(onPressed: busy ? null : onQuiet, child: NText(quiet!, size: 13.5, weight: 800, color: AppColors.gray, align: TextAlign.center, maxLines: 1)),
        ]),
      );
}

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:simo_learn/features/focus/focus_mode.dart';
import 'package:simo_learn/features/focus/focus_sheets.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/note_reader_screen.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/report_sheet.dart';
import 'package:simo_learn/presentation/widgets/re_button.dart';
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:solar_icons/solar_icons.dart';

/// The pre-test or the exam: one question at a time, graded on the server
/// when finished. The exam has a countdown and hands itself in at zero.
class NoteTestScreen extends StatefulWidget {
  const NoteTestScreen({super.key, required this.detail, required this.kind});

  final NoteDetail detail;
  final NoteTestKind kind;

  @override
  State<NoteTestScreen> createState() => _NoteTestScreenState();
}

class _NoteTestScreenState extends State<NoteTestScreen> {
  NoteTest? _test;
  bool _failed = false;
  bool _submitting = false;
  int _index = 0;
  final Map<String, NoteAnswer> _answers = {};
  final _typed = TextEditingController();
  final _started = DateTime.now();
  Timer? _clock;
  int _secondsLeft = 0;

  bool get _exam => widget.kind == NoteTestKind.exam;

  @override
  void initState() {
    super.initState();
    if (_exam && FocusMode.instance.shouldAsk) {
      // Before the questions load: the exam's clock starts with them.
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await askFocusOnce(context);
        if (mounted) await _load();
      });
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    FocusMode.instance.endExam(this);
    _typed.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final repo = NotesStore.instance.repository;
    if (repo == null) return;
    setState(() => _failed = false);
    try {
      final t = await repo.test(widget.detail.note.id, widget.kind);
      if (!mounted) return;
      setState(() => _test = t);
      _syncTyped();
      if (_exam && t.minutes > 0) {
        _secondsLeft = t.minutes * 60;
        FocusMode.instance.beginExam(this, DateTime.now().add(Duration(minutes: t.minutes)));
        _clock = Timer.periodic(const Duration(seconds: 1), (_) {
          if (!mounted) return;
          setState(() => _secondsLeft--);
          if (_secondsLeft <= 0) {
            _clock?.cancel();
            _submit(timeUp: true);
          }
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  NoteQuestion get _question => _test!.questions[_index];

  void _syncTyped() {
    final t = _test;
    if (t == null || t.questions.isEmpty) return;
    _typed.text = _answers[_question.key]?.text ?? '';
  }

  void _pick(int i) => setState(() => _answers[_question.key] = NoteAnswer(choice: i));

  void _go(int index) {
    final t = _test!;
    if (_question.typed) {
      final text = _typed.text.trim();
      _answers[_question.key] = NoteAnswer(text: text.isEmpty ? null : text);
    }
    if (index >= t.questions.length) {
      _submit();
      return;
    }
    setState(() => _index = index.clamp(0, t.questions.length - 1));
    _syncTyped();
  }

  void _skip() {
    _answers.remove(_question.key);
    _typed.clear();
    _go(_index + 1);
  }

  Future<void> _submit({bool timeUp = false}) async {
    if (_submitting) return;
    final repo = NotesStore.instance.repository;
    if (repo == null) return;
    setState(() => _submitting = true);
    _clock?.cancel();
    try {
      final seconds = DateTime.now().difference(_started).inSeconds;
      final result = await repo.submitTest(widget.detail.note.id, widget.kind, _answers, seconds);
      FocusMode.instance.endExam(this);
      if (!mounted) return;
      if (timeUp) showReToast(context, 'وقت تموم شد.', ReToastType.info);
      await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
        builder: (_) => NoteResultScreen(detail: widget.detail, result: result),
      ));
    } catch (error) {
      if (!mounted) return;
      setState(() => _submitting = false);
      showReToast(context, errorText(error, 'ثبت ناموفق بود. دوباره امتحان کن.'), ReToastType.error);
    }
  }

  Future<bool> _confirmLeave() async {
    if (_answers.isEmpty || _submitting) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: AppColors.whiteSec,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const NText('بیرون می‌ری؟', size: 16, weight: 900),
          content: const NText('جواب‌هات ذخیره نمی‌شه.', size: 13, weight: 500),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, true), child: const NText('آره، برو', size: 14, weight: 700, color: kWrongInk)),
            TextButton(onPressed: () => Navigator.pop(context, false), child: const NText('بمونم', size: 14, weight: 800)),
          ],
        ),
      ),
    );
    return leave ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final t = _test;
    final title = _exam ? 'آزمون پایانی' : 'پیش‌آزمون';
    return PopScope(
      canPop: _answers.isEmpty || _submitting,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmLeave() && context.mounted) Navigator.of(context).pop();
      },
      child: NotesPage(
        bottom: t == null || t.questions.isEmpty ? null : _bottom(t),
        child: Column(
          children: [
            NotesTopBar(
              title: title,
              subtitle: _exam ? null : 'ببین پیش‌نیازهای این فصل یادته یا نه',
              close: true,
              trailing: _exam && _secondsLeft > 0 ? _Clock(seconds: _secondsLeft) : null,
            ),
            if (_failed)
              Expanded(child: NMessage(title: 'سوال‌ها باز نشدن', body: 'اینترنتت رو چک کن.', action: 'دوباره امتحان کن', onAction: _load))
            else if (t == null)
              const Expanded(child: Center(child: ReDotsLoader(color: AppColors.black1)))
            else if (t.questions.isEmpty)
              const Expanded(child: NMessage(title: 'سوالی نداره'))
            else
              Expanded(child: _questionView(t)),
          ],
        ),
      ),
    );
  }

  Widget _questionView(NoteTest t) {
    final q = _question;
    final picked = _answers[q.key]?.choice;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      children: [
        Row(children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(100),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: (_index + 1) / t.questions.length),
                duration: const Duration(milliseconds: 300),
                builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 8, backgroundColor: AppColors.gray2, color: AppColors.black1),
              ),
            ),
          ),
          const SizedBox(width: 10),
          NText('${faNum(_index + 1)} از ${faNum(t.questions.length)}', size: 12, weight: 700, maxLines: 1),
        ]),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: Column(
            key: ValueKey(q.key),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              NCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (q.sourceLabel != null) ...[
                      Align(alignment: AlignmentDirectional.centerStart, child: NoteMetaPills(question: q, difficulty: false)),
                      const SizedBox(height: 8),
                    ],
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: NText(q.text, size: 15, weight: 800, height: 1.9)),
                        const SizedBox(width: 8),
                        _MoreButton(onReport: () => showNoteReportSheet(context, noteId: widget.detail.note.id, questionKey: q.key)),
                      ],
                    ),
                    if (q.imageUrl != null) ...[
                      const SizedBox(height: 12),
                      NoteImage(q.imageUrl!, height: 170),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (q.typed)
                _TypedField(controller: _typed, onSubmit: () => _go(_index + 1))
              else
                for (var i = 0; i < q.options.length; i++) ...[
                  NoteOptionTile(index: i, option: q.options[i], selected: picked == i, onTap: () => _pick(i)),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        ),
        if (_index > 0)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => _go(_index - 1),
              icon: const Icon(Icons.arrow_back_rounded, size: 16, color: AppColors.gray),
              label: const NText('سوال قبلی', size: 13, weight: 600, color: AppColors.gray),
            ),
          ),
      ],
    );
  }

  Widget _bottom(NoteTest t) {
    final last = _index == t.questions.length - 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
      child: Row(children: [
        Expanded(child: ReButton(text: last ? 'تموم شد، ببینم چی شد' : 'بعدی', isLoading: _submitting, onPressed: () => _go(_index + 1))),
        const SizedBox(width: 10),
        SizedBox(
          width: 110,
          child: ReButton(text: 'نمی‌دونم', background: AppColors.gray2, textColor: AppColors.black1, onPressed: _submitting ? null : _skip),
        ),
      ]),
    );
  }
}

class _Clock extends StatelessWidget {
  const _Clock({required this.seconds});

  final int seconds;

  @override
  Widget build(BuildContext context) {
    final m = seconds ~/ 60, s = seconds % 60;
    final low = seconds <= 60;
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(color: low ? kWrongSoft : AppColors.whiteSec, borderRadius: BorderRadius.circular(100), boxShadow: notesSoftShadow),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(SolarIconsOutline.stopwatch, size: 16, color: low ? kWrongInk : AppColors.black1),
        const SizedBox(width: 6),
        NText('${faNum(m)}:${toPersianNumber(s.toString().padLeft(2, '0'), separated: false)}',
            size: 14, weight: 900, color: low ? kWrongInk : AppColors.black1, maxLines: 1),
      ]),
    );
  }
}

/// One choice of a question; only to look at without [onTap].
class NoteOptionTile extends StatelessWidget {
  const NoteOptionTile({super.key, required this.index, required this.option, this.selected = false, this.onTap});

  final int index;
  final NoteOption option;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppColors.black1;
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.inverse : AppColors.whiteSec,
            borderRadius: BorderRadius.circular(28),
            boxShadow: selected ? const [BoxShadow(color: Color(0x3323232B), blurRadius: 18, offset: Offset(0, 8))] : notesSoftShadow,
          ),
          child: Row(children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: selected ? const Color(0x26FFFFFF) : AppColors.gray1, shape: BoxShape.circle),
              child: NText(faNum(index + 1), size: 12, weight: 800, color: fg, align: TextAlign.center, maxLines: 1),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (option.text != null) NText(option.text!, size: 14, weight: selected ? 800 : 700, color: fg, height: 1.7),
                  if (option.imageUrl != null) ...[const SizedBox(height: 6), NoteImage(option.imageUrl!, height: 100)],
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _TypedField extends StatelessWidget {
  const _TypedField({required this.controller, required this.onSubmit});

  final TextEditingController controller;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontFamily: AppFonts.iranSansVar, fontVariations: AppFonts.fontVariations(800), fontSize: 16, color: AppColors.black1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const NText('جوابت رو بنویس', size: 12, weight: 600, color: AppColors.gray),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          textDirection: TextDirection.rtl,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => onSubmit(),
          style: style,
          cursorColor: AppColors.primary,
          decoration: InputDecoration(
            filled: true,
            fillColor: AppColors.whiteSec,
            contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(100), borderSide: const BorderSide(color: AppColors.gray2)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(100), borderSide: const BorderSide(color: AppColors.gray2)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(100), borderSide: const BorderSide(color: AppColors.primary, width: 1.4)),
          ),
        ),
      ],
    );
  }
}

class _MoreButton extends StatelessWidget {
  const _MoreButton({required this.onReport});

  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'گزارش اشکال سوال',
      child: GestureDetector(
        onTap: onReport,
        child: Container(
          width: 36,
          height: 36,
          decoration: const BoxDecoration(color: AppColors.gray1, shape: BoxShape.circle),
          child: const Icon(SolarIconsOutline.flag, size: 17, color: AppColors.black1),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Result

class NoteResultScreen extends StatefulWidget {
  const NoteResultScreen({super.key, required this.detail, required this.result});

  final NoteDetail detail;
  final NoteRunResult result;

  @override
  State<NoteResultScreen> createState() => _NoteResultScreenState();
}

class _NoteResultScreenState extends State<NoteResultScreen> {
  late final Map<String, bool> _inBox = {for (final i in widget.result.items) i.question.key: i.inBox};
  bool _showRight = false;

  NoteRunResult get r => widget.result;
  bool get _pretest => r.kind == NoteTestKind.pretest;

  String get _headline {
    if (r.total == 0) return 'تموم شد';
    final pct = r.correct * 100 / r.total;
    final missed = r.wrong + r.skipped;
    if (_pretest) {
      if (missed == 0) return 'عالی! پیش‌نیازها رو کامل بلدی';
      if (pct >= 60) return 'آماده‌ای، فقط ${faNum(missed)} تا رو یادت بنداز';
      return 'اول یه مرور کوتاه کن، بعد شروع کن';
    }
    if (pct >= 85) return 'عالی بود!';
    if (pct >= 60) return 'خوب بود؛ غلط‌ها رو مرور کن';
    return 'غلط‌ها رو بنداز تو جعبه و یه بار دیگه بخون';
  }

  Future<void> _toggleBox(NoteAnswerResult item) async {
    final repo = NotesStore.instance.repository;
    if (repo == null) return;
    final key = item.question.key;
    final on = !(_inBox[key] ?? false);
    setState(() => _inBox[key] = on);
    try {
      await repo.setInBox(widget.detail.note.id, ReviewSource.question, key, on);
      NotesStore.instance.changed();
      if (mounted) showReToast(context, on ? 'به جعبه اضافه شد' : 'از جعبه برداشته شد', ReToastType.success);
    } catch (_) {
      if (!mounted) return;
      setState(() => _inBox[key] = !on);
      showReToast(context, 'کار ناموفق بود. دوباره امتحان کن.', ReToastType.error);
    }
  }

  /// Opens the note section a question points to (only sent for notes the
  /// student owns).
  Future<void> _seeInNote(NoteSectionLink link) async {
    final repo = NotesStore.instance.repository;
    if (repo == null) return;
    if (NotesStore.instance.offline) {
      showReToast(context, 'درسنامه‌ها آنلاین باز میشن؛ وقتی وصل شدی بزن.', ReToastType.info);
      return;
    }
    try {
      final detail = await repo.detail(link.noteId);
      if (!mounted) return;
      final known = detail.sections.any((s) => s.key == link.sectionKey && !s.locked);
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => NoteReaderScreen(detail: detail, sectionKey: known ? link.sectionKey : detail.nextSection?.key),
      ));
    } catch (_) {
      if (mounted) showReToast(context, 'جزوه باز نشد. دوباره امتحان کن.', ReToastType.error);
    }
  }

  void _openPage(String url, String title) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => NoteReaderScreen(detail: widget.detail, directUrl: url, directTitle: title),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final missed = r.items.where((i) => !i.correct).toList();
    final right = r.items.where((i) => i.correct).toList();
    return NotesPage(
      bottom: _bottom(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        children: [
          NCard(
            child: Row(children: [
              _ScoreRing(correct: r.correct, total: r.total),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  NText(_headline, size: 16, weight: 900, height: 1.7),
                  const SizedBox(height: 4),
                  NText(
                    '${faNum(r.correct)} درست، ${faNum(r.wrong)} غلط${r.skipped > 0 ? '، ${faNum(r.skipped)} نزده' : ''}، ${faNum((r.durationSeconds / 60).ceil())} دقیقه',
                    size: 12,
                    weight: 600,
                    color: AppColors.gray,
                  ),
                ]),
              ),
            ]),
          ),
          if (_pretest && r.recapUrl != null && missed.isNotEmpty) ...[
            const SizedBox(height: 12),
            NCard(
              color: kAmberSoft,
              onTap: () => _openPage(r.recapUrl!, 'یادآوری پیش‌نیازها'),
              child: const Row(children: [
                Icon(SolarIconsOutline.lightbulb, color: ThemeColor(0xFF8A5A00, 0xFFF4CA7B)),
                SizedBox(width: 10),
                Expanded(child: NText('یادآوری کوتاه پیش‌نیازها رو بخون', size: 14, weight: 800, color: ThemeColor(0xFF8A5A00, 0xFFF4CA7B))),
                Icon(Icons.chevron_right_rounded, color: ThemeColor(0xFF8A5A00, 0xFFF4CA7B)),
              ]),
            ),
          ],
          if (missed.isNotEmpty) ...[
            const SizedBox(height: 20),
            NText(_pretest ? 'یادآوری سریع' : 'غلط‌ها و نزده‌ها', size: 18, weight: 800),
            const SizedBox(height: 10),
            for (final item in missed) ...[
              _AnswerCard(
                item: item,
                inBox: _inBox[item.question.key] ?? false,
                onToggleBox: () => _toggleBox(item),
                onReport: () => showNoteReportSheet(context, noteId: widget.detail.note.id, questionKey: item.question.key),
                onSolution: item.solutionUrl == null ? null : () => _openPage(item.solutionUrl!, 'پاسخ تشریحی'),
                onSeeInNote: item.question.seeInNote == null ? null : () => _seeInNote(item.question.seeInNote!),
              ),
              const SizedBox(height: 10),
            ],
          ],
          if (right.isNotEmpty) ...[
            const SizedBox(height: 10),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _showRight = !_showRight),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  NText('درست‌ها (${faNum(right.length)})', size: 15, weight: 800),
                  const Spacer(),
                  Icon(_showRight ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, color: AppColors.gray),
                ]),
              ),
            ),
            if (_showRight)
              for (final item in right) ...[
                _AnswerCard(
                  item: item,
                  inBox: _inBox[item.question.key] ?? false,
                  onToggleBox: () => _toggleBox(item),
                  onReport: () => showNoteReportSheet(context, noteId: widget.detail.note.id, questionKey: item.question.key),
                  onSolution: item.solutionUrl == null ? null : () => _openPage(item.solutionUrl!, 'پاسخ تشریحی'),
                  onSeeInNote: item.question.seeInNote == null ? null : () => _seeInNote(item.question.seeInNote!),
                ),
                const SizedBox(height: 10),
              ],
          ],
        ],
      ),
    );
  }

  Widget _bottom() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
      child: Row(children: [
        Expanded(
          child: ReButton(
            text: _pretest ? 'بریم سراغ درسنامه' : 'تموم',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 120,
          child: ReButton(
            text: 'دوباره بده',
            background: AppColors.inverse,
            onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
              builder: (_) => NoteTestScreen(detail: widget.detail, kind: r.kind),
            )),
          ),
        ),
      ]),
    );
  }
}

class _ScoreRing extends StatelessWidget {
  const _ScoreRing({required this.correct, required this.total});

  final int correct;
  final int total;

  @override
  Widget build(BuildContext context) {
    final value = total == 0 ? 0.0 : correct / total;
    return SizedBox(
      width: 84,
      height: 84,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => CustomPaint(
          painter: _RingPainter(v),
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              NText(faNum(correct), size: 20, weight: 900, align: TextAlign.center, maxLines: 1),
              NText('از ${faNum(total)}', size: 11, weight: 600, color: AppColors.gray, align: TextAlign.center, maxLines: 1),
            ]),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value);

  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect.deflate(5), 0, math.pi * 2, false, stroke..color = AppColors.gray2);
    if (value > 0) {
      canvas.drawArc(rect.deflate(5), -math.pi / 2, math.pi * 2 * value, false, stroke..color = AppColors.success);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value;
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({required this.item, required this.inBox, required this.onToggleBox, required this.onReport, this.onSolution, this.onSeeInNote});

  final NoteAnswerResult item;
  final bool inBox;
  final VoidCallback onToggleBox;
  final VoidCallback onReport;
  final VoidCallback? onSolution;
  final VoidCallback? onSeeInNote;

  @override
  Widget build(BuildContext context) {
    return NCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (item.question.sourceLabel != null || item.question.difficulty != null) ...[
            NoteMetaPills(question: item.question),
            const SizedBox(height: 8),
          ],
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: NText(item.question.text, size: 14, weight: 800, height: 1.8)),
            const SizedBox(width: 8),
            _MoreButton(onReport: onReport),
          ]),
          if (item.question.imageUrl != null) ...[const SizedBox(height: 10), NoteImage(item.question.imageUrl!, height: 130)],
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, textDirection: TextDirection.rtl, children: [
            if (item.skipped)
              const NPill('نزدی', background: AppColors.gray1, color: AppColors.gray)
            else if (!item.correct && item.answerLabel != null)
              NPill('جواب تو: ${item.answerLabel}', background: kWrongSoft, color: kWrongInk),
            NPill(item.correct ? 'درست زدی: ${item.correctLabel}' : 'درست: ${item.correctLabel}', background: kRightSoft, color: kRightInk),
          ]),
          if (item.explanation != null) ...[
            const SizedBox(height: 8),
            NExplanation(item.explanation!),
          ],
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, textDirection: TextDirection.rtl, children: [
            _SmallAction(
              icon: inBox ? Icons.check_rounded : null,
              box: !inBox,
              label: inBox ? 'تو جعبه‌ست' : 'افزودن به جعبه',
              on: inBox,
              onTap: onToggleBox,
            ),
            if (onSolution != null) _SmallAction(icon: SolarIconsOutline.documentText, label: 'پاسخ تشریحی', onTap: onSolution!),
            if (onSeeInNote != null)
              _SmallAction(icon: SolarIconsOutline.notebook, label: 'تو جزوه ببین: ${item.question.seeInNote!.sectionTitle}', onTap: onSeeInNote!),
          ]),
        ],
      ),
    );
  }
}

/// Small grey labels above a question: where it comes from and, after the
/// test, how hard it is (not shown while answering, so it doesn't bias).
class NoteMetaPills extends StatelessWidget {
  const NoteMetaPills({super.key, required this.question, this.difficulty = true});

  final NoteQuestion question;
  final bool difficulty;

  @override
  Widget build(BuildContext context) {
    final d = difficulty ? question.difficulty : null;
    return Wrap(spacing: 6, runSpacing: 6, textDirection: TextDirection.rtl, children: [
      if (question.sourceLabel != null) NPill(question.sourceLabel!, background: AppColors.gray1, color: AppColors.dark9Color),
      if (d != null) NPill(d.label, background: AppColors.gray1, color: AppColors.dark9Color),
    ]);
  }
}

class _SmallAction extends StatelessWidget {
  const _SmallAction({required this.icon, required this.label, required this.onTap, this.on = false, this.box = false});

  final IconData? icon;
  final bool box;
  final String label;
  final VoidCallback onTap;
  final bool on;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: on ? kRightSoft : AppColors.gray1, borderRadius: BorderRadius.circular(100)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          box ? const BoxIcon(size: 16, color: AppColors.black1) : Icon(icon, size: 16, color: on ? kRightInk : AppColors.black1),
          const SizedBox(width: 6),
          Flexible(child: NText(label, size: 12, weight: 700, color: on ? kRightInk : AppColors.black1, maxLines: 1)),
        ]),
      ),
    );
  }
}

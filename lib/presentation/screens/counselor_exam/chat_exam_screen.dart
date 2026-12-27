import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/counselor_exam/counselor_exam.dart';
import 'package:simo_learn/features/focus/focus_mode.dart';
import 'package:simo_learn/features/focus/focus_sheets.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/presentation/screens/notes/note_test_screen.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/widgets/re_button.dart';
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:solar_icons/solar_icons.dart';

/// A percent as Persian readers expect it: «۴۲٪», and a negative one with
/// the minus on the right: «٪۴−».
String chatExamPercent(int p) {
  final digits = faNum(p.abs());
  return p >= 0 ? '$digits٪' : '\u2066٪$digits−\u2069';
}

/// The exam card inside a chat bubble. Tapping opens the exam.
class ChatExamCard extends StatelessWidget {
  const ChatExamCard({super.key, required this.exam, required this.onOpen});

  final ChatExam exam;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final p = exam.percent;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SizedBox(
        width: 236,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: kBlueSoft, borderRadius: BorderRadius.circular(12)),
                child: const Icon(SolarIconsOutline.clipboardCheck, size: 20, color: kBlueInk),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const NText('آزمون از طرف مشاورت', size: 10.5, weight: 800, color: kBlueInk, maxLines: 1),
                  NText(exam.title, size: 14, weight: 900, maxLines: 2, height: 1.6),
                ]),
              ),
            ]),
            const SizedBox(height: 10),
            if (exam.finished && p != null)
              Row(children: [
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: NText(chatExamPercent(p), size: 24, weight: 900, color: p < 0 ? kWrongInk : AppColors.black1, maxLines: 1),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: NText(
                    '${faNum(exam.correct)} درست، ${faNum(exam.wrong)} غلط، ${faNum(exam.blank)} نزده',
                    size: 11.5,
                    weight: 600,
                    color: AppColors.gray,
                  ),
                ),
              ])
            else
              Wrap(spacing: 6, runSpacing: 6, children: [
                NPill('${faNum(exam.questionCount)} سؤال'),
                NPill('${faNum(exam.durationMinutes)} دقیقه'),
                const NPill('نمرهٔ منفی', background: kAmberSoft, color: ThemeColor(0xFF8A5A00, 0xFFF0C77A)),
              ]),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: onOpen,
              child: Container(
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: exam.finished ? AppColors.gray1 : AppColors.inverse,
                  borderRadius: BorderRadius.circular(100),
                ),
                child: NText(
                  switch (exam.state) {
                    ChatExamState.notStarted => 'شروع آزمون',
                    ChatExamState.inProgress => 'ادامهٔ آزمون',
                    ChatExamState.finished => 'جواب‌ها رو ببین',
                  },
                  size: 13,
                  weight: 800,
                  color: exam.finished ? AppColors.black1 : Colors.white,
                  align: TextAlign.center,
                  maxLines: 1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The exam a counselor sent: intro before the start, the questions while it
/// runs, the result once finished. [onChanged] gets the card's new state.
class ChatExamScreen extends StatefulWidget {
  const ChatExamScreen({super.key, required this.messageID, this.onChanged, this.api});

  final String messageID;
  final ValueChanged<ChatExam>? onChanged;

  /// For tests; the app's GraphQL client otherwise.
  final CounselorExamApi? api;

  @override
  State<ChatExamScreen> createState() => _ChatExamScreenState();
}

class _ChatExamScreenState extends State<ChatExamScreen> {
  late final CounselorExamApi _api = widget.api ?? CounselorExamApi(context.read<GraphQLRepository>());
  ChatExamRun? _run;
  bool _failed = false;
  bool _busy = false;
  int _index = 0;
  List<int> _answers = [];
  Duration _clockOffset = Duration.zero;
  Timer? _clock;
  Timer? _saveTimer;
  bool _unsaved = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _saveTimer?.cancel();
    FocusMode.instance.endExam(this);
    if (_unsaved && _run?.exam.state == ChatExamState.inProgress) {
      unawaited(_api.save(widget.messageID, _answers).catchError((_) {}));
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      _show(await _api.run(widget.messageID));
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _show(ChatExamRun run) {
    if (!mounted) return;
    _clockOffset = run.serverNow.difference(DateTime.now());
    setState(() {
      _run = run;
      _answers = List.of(run.answers);
    });
    widget.onChanged?.call(run.exam);
    _clock?.cancel();
    if (run.exam.state == ChatExamState.inProgress) {
      FocusMode.instance.beginExam(this, DateTime.now().add(Duration(seconds: _secondsLeft)));
      _clock = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() {});
        if (_secondsLeft <= 0) {
          _clock?.cancel();
          _submit(timeUp: true);
        }
      });
    } else {
      FocusMode.instance.endExam(this);
    }
  }

  int get _secondsLeft {
    final deadline = _run?.exam.deadline;
    if (deadline == null) return 0;
    return deadline.difference(DateTime.now().add(_clockOffset)).inSeconds;
  }

  Future<void> _start() async {
    setState(() => _busy = true);
    try {
      await askFocusOnce(context);
      if (!mounted) return;
      final run = await _api.start(widget.messageID);
      _index = 0;
      _show(run);
    } catch (error) {
      if (mounted) showReToast(context, errorText(error, 'آزمون شروع نشد. دوباره امتحان کن.'), ReToastType.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _pick(int option) {
    setState(() => _answers[_index] = _answers[_index] == option ? 0 : option);
    _unsaved = true;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 1200), _save);
  }

  Future<void> _save() async {
    if (!_unsaved) return;
    _unsaved = false;
    try {
      await _api.save(widget.messageID, _answers);
    } catch (_) {
      _unsaved = true;
    }
  }

  Future<void> _submit({bool timeUp = false}) async {
    if (_busy) return;
    if (!timeUp) {
      final blanks = _answers.where((a) => a == 0).length;
      final ok = await _confirm(
        title: 'تمومش می‌کنی؟',
        body: blanks > 0
            ? '${faNum(blanks)} سؤال رو نزدی. بعد از ثبت دیگه نمی‌تونی جواب‌ها رو عوض کنی.'
            : 'بعد از ثبت دیگه نمی‌تونی جواب‌ها رو عوض کنی.',
        yes: 'آره، ثبت کن',
        no: 'برمی‌گردم',
      );
      if (!ok) return;
    }
    setState(() => _busy = true);
    _saveTimer?.cancel();
    _clock?.cancel();
    try {
      final run = await _api.submit(widget.messageID, _answers);
      _unsaved = false;
      if (mounted && timeUp) showReToast(context, 'وقت تموم شد؛ جواب‌هات ثبت شد.', ReToastType.info);
      _show(run);
    } catch (error) {
      if (!mounted) return;
      showReToast(context, errorText(error, 'ثبت نشد. اینترنتت رو چک کن و دوباره بزن.'), ReToastType.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm({required String title, required String body, required String yes, required String no}) async {
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: AppColors.whiteSec,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: NText(title, size: 16, weight: 900),
          content: NText(body, size: 13, weight: 500, height: 1.8),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: NText(no, size: 14, weight: 700, color: AppColors.gray)),
            TextButton(onPressed: () => Navigator.pop(context, true), child: NText(yes, size: 14, weight: 800)),
          ],
        ),
      ),
    );
    return answer ?? false;
  }

  bool get _running => _run?.exam.state == ChatExamState.inProgress;

  @override
  Widget build(BuildContext context) {
    final run = _run;
    return PopScope(
      canPop: !_running || _busy,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await _confirm(
          title: 'بیرون می‌ری؟',
          body: 'جواب‌هات ذخیره می‌شه، ولی وقت آزمون می‌گذره. هر وقت برگردی، از همین‌جا ادامه می‌دی.',
          yes: 'آره، برو',
          no: 'می‌مونم',
        );
        if (!leave || !context.mounted) return;
        await _save();
        if (context.mounted) Navigator.of(context).pop();
      },
      child: NotesPage(
        bottom: run == null ? null : _bottom(run),
        child: Column(
          children: [
            NotesTopBar(
              title: run?.exam.title ?? 'آزمون',
              subtitle: run == null || run.counselorName.isEmpty ? null : 'از طرف ${run.counselorName}',
              close: _running,
              trailing: _running ? _Clock(seconds: _secondsLeft.clamp(0, 1 << 30)) : null,
            ),
            if (_failed)
              Expanded(child: NMessage(title: 'آزمون باز نشد', body: 'اینترنتت رو چک کن.', action: 'دوباره امتحان کن', onAction: _load))
            else if (run == null)
              const Expanded(child: Center(child: ReDotsLoader(color: AppColors.black1)))
            else
              Expanded(
                child: switch (run.exam.state) {
                  ChatExamState.notStarted => _intro(run),
                  ChatExamState.inProgress => _question(run),
                  ChatExamState.finished => _result(run),
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget? _bottom(ChatExamRun run) {
    const pad = EdgeInsets.fromLTRB(24, 8, 24, 16);
    switch (run.exam.state) {
      case ChatExamState.notStarted:
        return Padding(padding: pad, child: ReButton(text: 'شروع کن', isLoading: _busy, onPressed: _start));
      case ChatExamState.inProgress:
        if (run.questions.isEmpty) return null;
        final last = _index == run.questions.length - 1;
        return Padding(
          padding: pad,
          child: Row(children: [
            Expanded(
              child: ReButton(
                text: last ? 'تمومش کن' : 'بعدی',
                isLoading: _busy,
                onPressed: () => last ? _submit() : setState(() => _index++),
              ),
            ),
            if (!last) ...[
              const SizedBox(width: 10),
              SizedBox(
                width: 110,
                child: ReButton(
                  text: 'تمومش کن',
                  background: AppColors.gray2,
                  textColor: AppColors.black1,
                  onPressed: _busy ? null : _submit,
                ),
              ),
            ],
          ]),
        );
      case ChatExamState.finished:
        return Padding(padding: pad, child: ReButton(text: 'برگرد به گفتگو', onPressed: () => Navigator.of(context).pop()));
    }
  }

  Widget _intro(ChatExamRun run) {
    final e = run.exam;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      children: [
        NCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: kBlueSoft, borderRadius: BorderRadius.circular(18)),
              child: const Icon(SolarIconsOutline.clipboardCheck, size: 28, color: kBlueInk),
            ),
            const SizedBox(height: 14),
            NText(e.title, size: 18, weight: 900, height: 1.7),
            if (run.counselorName.isNotEmpty) NText('${run.counselorName} این آزمون رو برات فرستاده.', size: 13, weight: 500, color: AppColors.gray),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: _Fact(value: faNum(e.questionCount), label: 'سؤال')),
              const SizedBox(width: 10),
              Expanded(child: _Fact(value: faNum(e.durationMinutes), label: 'دقیقه')),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        const NCard(
          color: kAmberSoft,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            NText('قبل از شروع بدون', size: 14, weight: 900, color: ThemeColor(0xFF8A5A00, 0xFFF4CA7B)),
            SizedBox(height: 8),
            _Rule('نمرهٔ منفی داره: هر ۳ تا غلط، یه درست رو از بین می‌بره. مطمئن نیستی؟ نزن.'),
            _Rule('فقط یه بار می‌تونی بدی و وقتش با شروع کردن راه می‌افته.'),
            _Rule('اگه از برنامه بیرون بری، جواب‌هات می‌مونه ولی وقت می‌گذره.'),
            _Rule('نتیجه‌ت خودکار برای مشاورت فرستاده می‌شه.'),
          ]),
        ),
        const FocusEntryCard(),
        const FocusLockButton(margin: EdgeInsets.only(top: 12)),
      ],
    );
  }

  Widget _question(ChatExamRun run) {
    if (run.questions.isEmpty) return const NMessage(title: 'سؤالی نداره');
    final q = run.questions[_index];
    final total = run.questions.length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      children: [
        Row(children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(100),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: (_index + 1) / total),
                duration: const Duration(milliseconds: 300),
                builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 8, backgroundColor: AppColors.gray2, color: AppColors.black1),
              ),
            ),
          ),
          const SizedBox(width: 10),
          NText('${faNum(_index + 1)} از ${faNum(total)}', size: 12, weight: 700, maxLines: 1),
        ]),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: Column(
            key: ValueKey(q.id),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              NCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  NText(q.text, size: 15, weight: 800, height: 1.9),
                  if (q.imageUrl != null) ...[const SizedBox(height: 12), NoteImage(q.imageUrl!, height: 170)],
                ]),
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < q.options.length; i++) ...[
                NoteOptionTile(
                  index: i,
                  option: NoteOption(text: q.options[i]),
                  selected: _answers[_index] == i + 1,
                  onTap: () => _pick(i + 1),
                ),
                const SizedBox(height: 10),
              ],
              const NText('دوباره بزنی، جوابت پاک می‌شه.', size: 11.5, weight: 500, color: AppColors.gray, align: TextAlign.center),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _Navigator(
          answers: _answers,
          current: _index,
          onTap: (i) => setState(() => _index = i),
        ),
      ],
    );
  }

  Widget _result(ChatExamRun run) {
    final e = run.exam;
    final p = e.percent ?? 0;
    final plain = e.percentWithoutNegative;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      children: [
        NCard(
          child: Column(children: [
            const NText('درصدت', size: 13, weight: 700, color: AppColors.gray, align: TextAlign.center),
            Directionality(
              textDirection: TextDirection.ltr,
              child: NText(chatExamPercent(p), size: 44, weight: 900, color: p < 0 ? kWrongInk : AppColors.black1, align: TextAlign.center, maxLines: 1),
            ),
            if (plain != null && plain != p)
              NText('بدون نمرهٔ منفی ${chatExamPercent(plain)} می‌شد', size: 12, weight: 600, color: AppColors.gray, align: TextAlign.center),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: _Fact(value: faNum(e.correct), label: 'درست', color: kRightInk, background: kRightSoft)),
              const SizedBox(width: 8),
              Expanded(child: _Fact(value: faNum(e.wrong), label: 'غلط', color: kWrongInk, background: kWrongSoft)),
              const SizedBox(width: 8),
              Expanded(child: _Fact(value: faNum(e.blank), label: 'نزده')),
            ]),
            const SizedBox(height: 12),
            const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.check_rounded, size: 16, color: kRightInk),
              SizedBox(width: 4),
              NText('نتیجه برای مشاورت فرستاده شد', size: 12, weight: 700, color: kRightInk),
            ]),
          ]),
        ),
        const SizedBox(height: 20),
        const NText('جواب‌ها', size: 18, weight: 800),
        const SizedBox(height: 10),
        for (var i = 0; i < run.questions.length; i++) ...[
          _ReviewCard(number: i + 1, question: run.questions[i]),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.value, required this.label, this.color = AppColors.black1, this.background = AppColors.gray1});

  final String value;
  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(16)),
      child: Column(children: [
        NText(value, size: 20, weight: 900, color: color, align: TextAlign.center, maxLines: 1),
        NText(label, size: 11.5, weight: 700, color: color, align: TextAlign.center, maxLines: 1),
      ]),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.only(top: 9),
          child: CircleAvatar(radius: 2.5, backgroundColor: Color(0xFF8A5A00)),
        ),
        const SizedBox(width: 8),
        Expanded(child: NText(text, size: 13, weight: 600, color: const ThemeColor(0xFF8A5A00, 0xFFF4CA7B), height: 1.8)),
      ]),
    );
  }
}

/// Numbered dots of all questions: dark when answered, ringed for the one
/// on screen. Tap to jump.
class _Navigator extends StatelessWidget {
  const _Navigator({required this.answers, required this.current, required this.onTap});

  final List<int> answers;
  final int current;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      alignment: WrapAlignment.center,
      children: [
        for (var i = 0; i < answers.length; i++)
          GestureDetector(
            onTap: () => onTap(i),
            child: Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: answers[i] > 0 ? AppColors.inverse : AppColors.whiteSec,
                shape: BoxShape.circle,
                border: Border.all(color: i == current ? AppColors.primary : Colors.transparent, width: 2),
              ),
              child: NText(faNum(i + 1), size: 11.5, weight: 800, color: answers[i] > 0 ? Colors.white : AppColors.black1, align: TextAlign.center, maxLines: 1),
            ),
          ),
      ],
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.number, required this.question});

  final int number;
  final ChatExamQuestion question;

  @override
  Widget build(BuildContext context) {
    final q = question;
    final right = q.answer != null && q.chosen == q.answer;
    final blank = q.chosen == 0;
    return NCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          NText('سؤال ${faNum(number)}', size: 12, weight: 800, color: AppColors.gray),
          const Spacer(),
          if (blank)
            const NPill('نزدی', background: AppColors.gray1, color: AppColors.gray)
          else if (right)
            const NPill('درست', background: kRightSoft, color: kRightInk)
          else
            const NPill('غلط', background: kWrongSoft, color: kWrongInk),
        ]),
        const SizedBox(height: 6),
        NText(q.text, size: 14, weight: 800, height: 1.8),
        if (q.imageUrl != null) ...[const SizedBox(height: 10), NoteImage(q.imageUrl!, height: 130)],
        const SizedBox(height: 10),
        for (var i = 0; i < q.options.length; i++) _ReviewOption(number: i + 1, text: q.options[i], question: q),
        if (q.explanation != null) ...[
          const SizedBox(height: 6),
          NExplanation(q.explanation!),
        ],
      ]),
    );
  }
}

class _ReviewOption extends StatelessWidget {
  const _ReviewOption({required this.number, required this.text, required this.question});

  final int number;
  final String text;
  final ChatExamQuestion question;

  @override
  Widget build(BuildContext context) {
    final isAnswer = number == question.answer;
    final isChosen = number == question.chosen;
    final (bg, fg) = isAnswer
        ? (kRightSoft, kRightInk)
        : isChosen
            ? (kWrongSoft, kWrongInk)
            : (AppColors.gray1, AppColors.black1);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        NText(faNum(number), size: 12, weight: 900, color: fg),
        const SizedBox(width: 10),
        Expanded(child: NText(text, size: 13, weight: isAnswer || isChosen ? 800 : 600, color: fg, height: 1.7)),
        if (isChosen) NText(isAnswer ? 'جواب تو، درست' : 'جواب تو', size: 11, weight: 800, color: fg),
        if (!isChosen && isAnswer) NText('جواب درست', size: 11, weight: 800, color: fg),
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

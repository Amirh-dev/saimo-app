import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/widgets/re_button.dart';
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart' show toPersianNumber;
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';

/// Today's review: one card at a time. The student tries to remember, reveals
/// the answer, then says how well they knew it; FSRS on the server decides
/// when the card comes back. Cards come in Anki's types: basic, typed (type
/// the answer), cloze (fill the blanks), occlusion (name the hidden part of a
/// picture) and choice (a test question with its options).
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, this.noteId, this.initialItems});

  /// Only this note's cards; all due cards when null.
  final String? noteId;

  /// Cards to show instead of loading the queue (tests and previews).
  final List<ReviewItem>? initialItems;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  List<ReviewItem>? _items;
  int _index = 0;
  int _reviewed = 0;
  int _total = 0;
  int _remembered = 0;
  int _forgotten = 0;
  // Cards forgotten in this session come back once at its end, as practice:
  // they are not graded again (the server already moved them to tomorrow).
  final Set<int> _practice = {};
  bool _revealed = false;
  bool _rating = false;
  bool _failed = false;

  // typed cards
  final _typed = TextEditingController();
  bool? _typedRight;
  // choice cards
  int? _picked;

  @override
  void initState() {
    super.initState();
    final given = widget.initialItems;
    if (given != null) {
      _items = [...given];
      _total = given.length;
    } else {
      _load();
    }
    _typed.addListener(() => setState(() {}));
  }

  Future<void> _load() async {
    final repo = NotesStore.instance.repository;
    if (repo == null) return;
    setState(() => _failed = false);
    try {
      final items = await repo.reviewQueue(noteId: widget.noteId);
      if (!mounted) return;
      setState(() {
        _items = items;
        _index = 0;
        _total = items.length;
        _resetCard();
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _resetCard() {
    _revealed = false;
    _typedRight = null;
    _picked = null;
    _typed.clear();
  }

  void _reveal() => setState(() => _revealed = true);

  void _checkTyped(ReviewItem item) {
    if (_typed.text.trim().isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _typedRight = item.checkTyped(_typed.text);
      _revealed = true;
    });
  }

  void _pick(int i) {
    if (_revealed) return;
    HapticFeedback.selectionClick();
    setState(() {
      _picked = i;
      _revealed = true;
    });
  }

  /// Two answers only: 1 «یادم نبود», 3 «یادم بود».
  Future<void> _rate(bool remembered) async {
    final items = _items;
    if (items == null || _rating) return;
    final item = items[_index];
    final practice = _practice.contains(_index);
    final repo = NotesStore.instance.repository;
    setState(() => _rating = true);
    HapticFeedback.selectionClick();
    try {
      if (!practice && repo != null && widget.initialItems == null) await repo.rate(item.id, remembered ? 3 : 1);
      if (!mounted) return;
      setState(() {
        if (!practice) {
          _reviewed++;
          if (remembered) {
            _remembered++;
          } else {
            _forgotten++;
            // Once more at the end of this session, then tomorrow.
            _practice.add(items.length);
            items.add(item);
          }
        }
        _index++;
        _resetCard();
        _rating = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _rating = false);
      showReToast(context, 'ثبت ناموفق بود. دوباره امتحان کن.', ReToastType.error);
    }
  }

  @override
  void dispose() {
    _typed.dispose();
    NotesStore.instance.changed();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final done = items != null && _index >= items.length;
    return NotesPage(
      bottom: items == null || done || items.isEmpty ? null : _bottom(items[_index]),
      child: Column(
        children: [
          NotesTopBar(
            title: 'مرور امروز',
            subtitle: items == null || done || items.isEmpty
                ? null
                : _practice.contains(_index)
                    ? 'یه بار دیگه، برای تمرین'
                    : '${faNum(_reviewed + 1)} از ${faNum(_total)}${_forgotten > 0 ? '،  +${faNum(_forgotten)} دوباره' : ''}',
            close: true,
          ),
          if (items != null && !done && items.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(100),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: _total == 0 ? 0 : (_reviewed / _total).clamp(0, 1)),
                  duration: const Duration(milliseconds: 300),
                  builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 8, backgroundColor: AppColors.gray2, color: AppColors.black1),
                ),
              ),
            ),
          Expanded(
            child: _failed
                ? NMessage(title: 'کارت‌ها باز نشدن', body: 'اینترنتت رو چک کن.', action: 'دوباره امتحان کن', onAction: _load)
                : items == null
                    ? const Center(child: ReDotsLoader(color: AppColors.black1))
                    : items.isEmpty
                        ? NMessage(
                            title: 'فعلا کارتی برای مرور نیست',
                            body: 'دکمه جعبه‌ی کنار جمله‌های مهم جزوه رو بزن تا بیاد تو جعبه‌ت.',
                            iconWidget: const BoxIcon(size: 30),
                            action: 'باشه',
                            onAction: () => Navigator.of(context).pop(),
                          )
                        : done
                            ? _Done(remembered: _remembered, forgotten: _forgotten, onClose: () => Navigator.of(context).pop())
                            : _card(items[_index]),
          ),
        ],
      ),
    );
  }

  Widget _card(ReviewItem item) {
    // Tapping the card reveals only where there is nothing to answer first.
    final tapToReveal = !_revealed && (item.kind == ReviewKind.basic || item.kind == ReviewKind.cloze || item.kind == ReviewKind.occlusion);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(a), child: child),
        ),
        child: Stack(
          key: ValueKey('${item.id}-$_index-${_revealed && item.kind == ReviewKind.basic}'),
          children: [
            Positioned(
              left: 16,
              right: 16,
              top: 14,
              bottom: 0,
              child: DecoratedBox(decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(32))),
            ),
            Positioned.fill(
              bottom: 14,
              child: GestureDetector(
                onTap: tapToReveal ? _reveal : null,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.whiteSec,
                    borderRadius: BorderRadius.circular(32),
                    boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 32, offset: Offset(0, 16))],
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(children: [
                          Flexible(child: NPill(item.noteTitle)),
                          const SizedBox(width: 6),
                          NPill(_kindLabel(item.kind)),
                          const Spacer(),
                          NPill(item.level == 5 ? 'یاد گرفتم' : 'خونه ${faNum(item.level)}',
                              background: item.level == 5 ? kRightSoft : AppColors.black1, color: item.level == 5 ? kRightInk : Colors.white),
                        ]),
                        const SizedBox(height: 22),
                        ...switch (item.kind) {
                          ReviewKind.typed => _typedBody(item),
                          ReviewKind.cloze => _clozeBody(item),
                          ReviewKind.occlusion => _occlusionBody(item),
                          ReviewKind.choice => _choiceBody(item),
                          ReviewKind.basic => _basicBody(item),
                        },
                        if (_revealed && item.backNote != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(16)),
                            child: NText(item.backNote!, size: 13, weight: 500, color: AppColors.dark9Color, height: 1.9),
                          ),
                        ],
                        if (tapToReveal) ...[
                          const SizedBox(height: 28),
                          const NText('یادت میاد؟ بعد بزن تا جواب رو ببینی.', size: 12, weight: 500, color: AppColors.gray, align: TextAlign.center),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _kindLabel(ReviewKind k) => switch (k) {
        ReviewKind.basic => 'کارت',
        ReviewKind.typed => 'تایپ کن',
        ReviewKind.cloze => 'جای خالی',
        ReviewKind.occlusion => 'روی شکل',
        ReviewKind.choice => 'تست',
      };

  List<Widget> _answer(ReviewItem item) => [
        const SizedBox(height: 14),
        const Divider(color: AppColors.gray2, height: 1),
        const SizedBox(height: 14),
        if (item.back.isNotEmpty) NText(item.back, size: 19, weight: 900, height: 1.8),
        if (item.backImageUrl != null) ...[const SizedBox(height: 12), NoteImage(item.backImageUrl!, height: 150)],
      ];

  List<Widget> _basicBody(ReviewItem item) => [
        if (item.front.isNotEmpty)
          NText(item.front, size: _revealed ? 14 : 19, weight: _revealed ? 600 : 900, color: _revealed ? AppColors.gray : AppColors.black1, height: 1.8),
        if (item.frontImageUrl != null) ...[const SizedBox(height: 12), NoteImage(item.frontImageUrl!, height: 150)],
        if (_revealed) ..._answer(item),
      ];

  List<Widget> _typedBody(ReviewItem item) {
    final right = _typedRight;
    return [
      NText(item.front, size: 19, weight: 900, height: 1.8),
      if (item.frontImageUrl != null) ...[const SizedBox(height: 12), NoteImage(item.frontImageUrl!, height: 150)],
      const SizedBox(height: 16),
      Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: right == null ? AppColors.gray1 : (right ? kRightSoft : kWrongSoft),
          borderRadius: BorderRadius.circular(18),
        ),
        alignment: Alignment.center,
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _typed,
              enabled: !_revealed,
              textAlign: TextAlign.right,
              textDirection: TextDirection.rtl,
              onSubmitted: (_) => _checkTyped(item),
              style: TextStyle(fontFamily: AppFonts.iranSansVar, fontVariations: AppFonts.fontVariations(800), fontSize: 17, color: AppColors.black1),
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: 'جوابت رو بنویس',
                hintStyle: TextStyle(fontFamily: AppFonts.iranSansVar, fontVariations: AppFonts.fontVariations(500), fontSize: 15, color: AppColors.gray),
              ),
            ),
          ),
          if (right != null) Icon(right ? Icons.check_circle_rounded : Icons.cancel_rounded, color: right ? kRightInk : kWrongInk, size: 24),
        ]),
      ),
      if (_revealed) ...[
        const SizedBox(height: 10),
        NText(right == true ? 'آفرین، درسته!' : (right == false ? 'نه، جواب درست:' : 'جواب درست:'),
            size: 13, weight: 800, color: right == true ? kRightInk : kWrongInk),
        if (right != true) ...[const SizedBox(height: 4), NText(item.back, size: 19, weight: 900, height: 1.8)],
        if (item.backImageUrl != null) ...[const SizedBox(height: 12), NoteImage(item.backImageUrl!, height: 150)],
      ],
    ];
  }

  List<Widget> _clozeBody(ReviewItem item) {
    TextStyle style(double weight, Color color, {Color? background}) => TextStyle(
          fontFamily: AppFonts.iranSansVar,
          fontVariations: AppFonts.fontVariations(weight),
          fontSize: 18,
          height: 2.1,
          letterSpacing: -0.5,
          color: color,
          backgroundColor: background,
        );
    return [
      Text.rich(
        TextSpan(children: [
          for (final p in item.cloze)
            if (!p.blank)
              TextSpan(text: toPersianNumber(p.text, separated: false), style: style(700, AppColors.black1))
            else if (_revealed)
              TextSpan(text: ' ${toPersianNumber(p.text, separated: false)} ', style: style(950, kRightInk, background: kRightSoft))
            else
              TextSpan(text: '  ـــــــــــ  ', style: style(900, AppColors.white, background: AppColors.black1)),
        ]),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.right,
      ),
    ];
  }

  List<Widget> _occlusionBody(ReviewItem item) {
    final url = item.frontImageUrl;
    return [
      NText(_revealed ? 'این بخش:' : item.front, size: 15, weight: 800, color: _revealed ? AppColors.gray : AppColors.black1),
      const SizedBox(height: 12),
      if (url != null)
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(children: [
            NoteImage(url, fitWidth: true),
            Positioned.fill(
              child: LayoutBuilder(builder: (context, c) {
                return Stack(children: [
                  for (final m in item.masks)
                    if (!(m.target && _revealed))
                      Positioned(
                        left: c.maxWidth * m.x / 100,
                        top: c.maxHeight * m.y / 100,
                        width: c.maxWidth * m.w / 100,
                        height: c.maxHeight * m.h / 100,
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: m.target ? AppColors.primary : const Color(0xFFD9D9DF),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: m.target ? const Icon(Icons.question_mark_rounded, color: Colors.white, size: 18) : null,
                        ),
                      )
                    else
                      Positioned(
                        left: c.maxWidth * m.x / 100,
                        top: c.maxHeight * m.y / 100,
                        width: c.maxWidth * m.w / 100,
                        height: c.maxHeight * m.h / 100,
                        child: DecoratedBox(
                          decoration: BoxDecoration(border: Border.all(color: kRightInk, width: 2.5), borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                ]);
              }),
            ),
          ]),
        ),
      if (_revealed) ...[
        const SizedBox(height: 12),
        NText(item.back, size: 19, weight: 900, height: 1.8),
      ],
    ];
  }

  List<Widget> _choiceBody(ReviewItem item) {
    return [
      NText(item.front, size: 17, weight: 900, height: 1.85),
      if (item.frontImageUrl != null) ...[const SizedBox(height: 12), NoteImage(item.frontImageUrl!, height: 150)],
      const SizedBox(height: 14),
      for (var i = 0; i < item.options.length; i++) ...[
        if (i > 0) const SizedBox(height: 8),
        _ChoiceOption(
          index: i,
          option: item.options[i],
          state: !_revealed
              ? _OptState.idle
              : i == item.correctChoice
                  ? _OptState.right
                  : i == _picked
                      ? _OptState.wrong
                      : _OptState.dim,
          onTap: () => _pick(i),
        ),
      ],
    ];
  }

  Widget _bottom(ReviewItem item) {
    if (!_revealed) {
      final Widget main = switch (item.kind) {
        ReviewKind.typed => ReButton(text: 'بررسی کن', background: AppColors.black1, onPressed: _typed.text.trim().isEmpty ? null : () => _checkTyped(item)),
        ReviewKind.choice => ReButton(text: 'نمی‌دونم، نشونم بده', background: AppColors.black1, onPressed: _reveal),
        _ => ReButton(text: 'نشونم بده', background: AppColors.black1, onPressed: _reveal),
      };
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          main,
          if (item.kind == ReviewKind.typed)
            TextButton(
              onPressed: _reveal,
              child: const NText('نمی‌دونم، نشونم بده', size: 13, weight: 700, color: AppColors.gray, align: TextAlign.center),
            ),
        ]),
      );
    }
    // Choice and typed cards grade themselves.
    if (item.kind == ReviewKind.choice || item.kind == ReviewKind.typed) {
      final right = item.kind == ReviewKind.choice ? _picked != null && _picked == item.correctChoice : _typedRight == true;
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          NText(right ? 'آفرین، درست بود.' : 'اشکال نداره؛ آخر مرور دوباره می‌پرسیم.',
              size: 13, weight: 700, color: right ? kRightInk : kWrongInk, align: TextAlign.center),
          const SizedBox(height: 10),
          ReButton(text: 'بعدی', background: AppColors.black1, onPressed: _rating ? null : () => _rate(right)),
        ]),
      );
    }
    final practice = _practice.contains(_index);
    Widget answer(bool yes) {
      final bg = yes ? AppColors.success : kWrongSoft;
      final fg = yes ? Colors.white : kWrongInk;
      final sub = yes ? (practice ? 'فردا هم میاد' : dueLabel(item.intervals[2])) : (practice ? 'فردا دوباره' : 'آخر همین مرور دوباره میاد');
      return Expanded(
        child: Semantics(
          button: true,
          child: GestureDetector(
            onTap: _rating ? null : () => _rate(yes),
            child: Container(
              height: 72,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(28),
                boxShadow: yes ? const [BoxShadow(color: Color(0x401AC56A), blurRadius: 16, offset: Offset(0, 8))] : null,
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(yes ? Icons.check_rounded : Icons.replay_rounded, size: 18, color: fg),
                  const SizedBox(width: 6),
                  NText(yes ? 'یادم بود' : 'یادم نبود', size: 16, weight: 900, color: fg, maxLines: 1),
                ]),
                NText(sub, size: 11.5, weight: 700, color: fg.withValues(alpha: 0.75), align: TextAlign.center, maxLines: 1),
              ]),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
      child: Row(children: [answer(false), const SizedBox(width: 10), answer(true)]),
    );
  }
}

enum _OptState { idle, right, wrong, dim }

class _ChoiceOption extends StatelessWidget {
  const _ChoiceOption({required this.index, required this.option, required this.state, required this.onTap});

  final int index;
  final NoteOption option;
  final _OptState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (state) {
      _OptState.right => (kRightSoft, kRightInk),
      _OptState.wrong => (kWrongSoft, kWrongInk),
      _ => (AppColors.gray1, AppColors.black1),
    };
    return Opacity(
      opacity: state == _OptState.dim ? 0.5 : 1,
      child: GestureDetector(
        onTap: state == _OptState.idle ? onTap : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(18)),
          child: Row(children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: state == _OptState.right ? kRightInk : AppColors.whiteSec, shape: BoxShape.circle),
              child: NText(faNum(index + 1), size: 12, weight: 900, color: state == _OptState.right ? Colors.white : fg, align: TextAlign.center, maxLines: 1),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (option.text != null) NText(option.text!, size: 14.5, weight: 700, color: fg, height: 1.7),
                if (option.imageUrl != null) NoteImage(option.imageUrl!, height: 90),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Done extends StatelessWidget {
  const _Done({required this.remembered, required this.forgotten, required this.onClose});

  final int remembered;
  final int forgotten;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NotesStore.instance,
      builder: (context, _) {
        final box = NotesStore.instance.box;
        Widget stat(int n, String label, Color color) => Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(24), boxShadow: notesSoftShadow),
                child: Column(children: [
                  NText(faNum(n), size: 26, weight: 1000, color: color, align: TextAlign.center),
                  NText(label, size: 12, weight: 700, color: AppColors.gray, align: TextAlign.center),
                ]),
              ),
            );
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 88,
                height: 88,
                decoration: const BoxDecoration(
                    color: AppColors.success, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x551AC56A), blurRadius: 24, offset: Offset(0, 10))]),
                child: const Icon(Icons.check_rounded, color: Colors.white, size: 44),
              ),
              const SizedBox(height: 20),
              const NText('مرور امروز تموم شد', size: 20, weight: 900, align: TextAlign.center),
              const SizedBox(height: 6),
              NText(box.streakDays > 1 ? '${faNum(box.streakDays)} روزه پشت سر هم مرور می‌کنی.' : 'فردا کارت‌های تازه‌ت منتظرتن.',
                  size: 13, weight: 500, color: AppColors.gray, align: TextAlign.center, height: 1.8),
              const SizedBox(height: 20),
              Row(children: [stat(remembered, 'یادت بود', kRightInk), const SizedBox(width: 10), stat(forgotten, 'دوباره دیدی', AppColors.black1)]),
              const SizedBox(height: 24),
              SizedBox(width: 200, child: ReButton(text: 'باشه', onPressed: onClose)),
            ]),
          ),
        );
      },
    );
  }
}

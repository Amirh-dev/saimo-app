import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simo_learn/features/notes/binders.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/presentation/screens/notes/pastel_cover.dart';
import 'package:simo_learn/presentation/widgets/re_button.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';

/// The sheets that build a binder's own table of contents: «جزوهٔ تازه» in one
/// page, and a chapter's topic list typed line by line.

Future<T?> _sheet<T>(BuildContext context, Widget Function(BuildContext) builder) => showModalBottomSheet<T>(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom), child: builder(context)),
      ),
    );

class _Grab extends StatelessWidget {
  const _Grab();

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          width: 42,
          height: 5,
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(9)),
        ),
      );
}

/// A filled text box like the other sheets'.
class _Box extends StatelessWidget {
  const _Box({required this.controller, required this.hint, this.maxLength = 80, this.onChanged, this.onSubmitted, this.focus, this.autofocus = false});

  final TextEditingController controller;
  final String hint;
  final int maxLength;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focus;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 1),
      decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(16)),
      child: TextField(
        controller: controller,
        focusNode: focus,
        autofocus: autofocus,
        maxLength: maxLength,
        textDirection: TextDirection.rtl,
        textInputAction: onSubmitted == null ? TextInputAction.done : TextInputAction.next,
        style: Kit.style(size: 14.5, weight: 800, height: 1.6),
        decoration: InputDecoration(border: InputBorder.none, counterText: '', hintText: hint, hintStyle: Kit.style(size: 14, color: Kit.ghost, height: 1.6)),
        onChanged: onChanged,
        onSubmitted: onSubmitted,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// «جزوهٔ تازه»: its name and its place, in one page

/// What «جزوه جدید» picked: a note just made ([fresh], holding its starter
/// blocks), or a topic that already existed.
typedef WritePick = ({OwnNote note, bool fresh});

/// «جزوهٔ تازه»: a name, and where it goes, with the place written in last
/// already chosen. «جای دیگر…» asks for a binder and then a chapter. A topic
/// already named (or written) there opens instead of a copy.
/// [subject] keeps to one binder; [chapter] chooses the place itself.
Future<WritePick?> showWriteSheet(
  BuildContext context, {
  required List<OwnBlock> Function() starter,
  List<Binder> binders = const [],
  String? subject,
  String? chapter,
}) =>
    _sheet<WritePick>(context, (context) => _WriteSheet(starter: starter, binders: binders, subject: subject, chapter: chapter));

class _WriteSheet extends StatefulWidget {
  const _WriteSheet({required this.starter, required this.binders, this.subject, this.chapter});

  final List<OwnBlock> Function() starter;
  final List<Binder> binders;
  final String? subject;
  final String? chapter;

  @override
  State<_WriteSheet> createState() => _WriteSheetState();
}

class _WriteSheetState extends State<_WriteSheet> {
  final _title = TextEditingController();
  late final List<NotePlace> _places = _firstPlaces();
  late NotePlace _place = _places.first;

  /// «جای دیگر…»: asking for the binder (null so far), then the chapter.
  bool _picking = false;
  String? _subject;

  /// The «… تازه» box of this step is open.
  bool _typing = false;
  final _text = TextEditingController();
  bool _busy = false;

  /// In one binder the chips name only the chapters.
  bool get _inBinder => (widget.subject ?? '').trim().isNotEmpty;

  List<NotePlace> _firstPlaces() {
    final subject = widget.subject?.trim();
    if (subject != null && subject.isEmpty) return [(subject: '', chapter: '')];
    final recent = recentPlaces(widget.binders, subject: subject);
    final chapter = widget.chapter?.trim();
    if (subject != null && chapter != null) {
      final at = (subject: subject, chapter: chapter);
      return [at, ...recent.where((p) => !samePlace(p, at))];
    }
    if (recent.isNotEmpty) return recent;
    if (subject != null) return [(subject: subject, chapter: '')];
    // The first note ever: the usual subjects are one tap away.
    return [(subject: '', chapter: ''), for (final s in kSubjectSuggestions.take(3)) (subject: s, chapter: '')];
  }

  List<Binder> get _shelf => [
        for (final b in widget.binders)
          if (!b.loose) b
      ];

  Binder? _binderOf(String subject) => widget.binders.where((b) => b.key == placeKey(subject)).firstOrNull;

  /// The student's notes already in the chosen place.
  List<OwnNote> get _here => [
        for (final c in _binderOf(_place.subject)?.chapters ?? const <BinderChapter>[])
          if (placeKey(c.name) == placeKey(_place.chapter)) ...c.own
      ];

  /// The note already there under the typed name.
  OwnNote? get _same {
    final key = placeKey(_title.text);
    return key.isEmpty ? null : _here.where((n) => placeKey(n.title) == key).firstOrNull;
  }

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    super.dispose();
  }

  void _go(VoidCallback change) {
    HapticFeedback.selectionClick();
    setState(() {
      change();
      _typing = false;
      _text.clear();
    });
  }

  void _choose(NotePlace p) => _go(() {
        _place = p;
        _picking = false;
        if (!_places.any((x) => samePlace(x, p))) _places.insert(0, p);
      });

  Future<void> _create() async {
    final repo = NotesStore.instance.own;
    final title = _title.text.trim();
    if (repo == null || title.isEmpty || _busy) return;
    if (_same case final note?) {
      Navigator.of(context).pop((note: note, fresh: false));
      return;
    }
    setState(() => _busy = true);
    try {
      final note = await repo.create(
        title: title,
        subject: _place.subject,
        chapter: _place.chapter,
        cover: PastelDesign.stars.preset,
        blocks: widget.starter(),
      );
      if (mounted) Navigator.of(context).pop((note: note, fresh: true));
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      showReToast(context, 'ساختن جزوه ناموفق بود. دوباره امتحان کنید.', ReToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          ...!_picking ? _page() : (_subject == null ? _binderStep() : _chapterStep(_subject!)),
        ]),
      ),
    );
  }

  String _placeLabel(NotePlace p) {
    if (p.subject.isEmpty) return 'بدون دفتر';
    if (_inBinder && placeKey(p.subject) == placeKey(widget.subject!)) return p.chapter.isEmpty ? 'بدون فصل' : p.chapter;
    return p.chapter.isEmpty ? p.subject : '${p.subject}، ${p.chapter}';
  }

  List<Widget> _page() {
    final same = _same;
    final pending = _here.where(isPending).toList();
    return [
      const NText('جزوهٔ تازه', size: 18, weight: 1000),
      const SizedBox(height: 12),
      _Box(controller: _title, hint: 'نام جزوه، مثلاً سقوط آزاد', autofocus: true, onChanged: (_) => setState(() {}), onSubmitted: (_) => _create()),
      if (pending.isNotEmpty && _title.text.trim().isEmpty) ...[
        const SizedBox(height: 14),
        const NText('هنوز ننوشته‌اید', size: 12.5, weight: 700, color: AppColors.gray),
        const SizedBox(height: 8),
        Wrap(spacing: 7, runSpacing: 7, children: [
          for (final n in pending.take(6)) _PlaceChip(label: n.title, onTap: () => Navigator.of(context).pop((note: n, fresh: false))),
        ]),
      ],
      const SizedBox(height: 14),
      NText(_inBinder ? 'فصل جزوه' : 'جای جزوه', size: 12.5, weight: 700, color: AppColors.gray),
      const SizedBox(height: 8),
      Wrap(spacing: 7, runSpacing: 7, children: [
        for (final p in _places) _PlaceChip(label: _placeLabel(p), on: samePlace(p, _place), onTap: () => _choose(p)),
        _PlaceChip(
          label: _inBinder ? 'فصل دیگر…' : 'جای دیگر…',
          onTap: () => _go(() {
            _picking = true;
            _subject = _inBinder ? widget.subject!.trim() : null;
          }),
        ),
      ]),
      const SizedBox(height: 16),
      if (same != null) ...[
        const NText('جزوه‌ای با همین نام در این‌جا دارید.', size: 12.5, weight: 700, color: AppColors.gray, align: TextAlign.center),
        const SizedBox(height: 8),
      ],
      ReButton(text: same != null && !isPending(same) ? 'باز کردن جزوه' : 'شروع نوشتن', onPressed: _busy || _title.text.trim().isEmpty ? null : _create),
    ];
  }

  /// The heading of a «جای دیگر…» step, with the way back.
  Widget _stepHead(String title, VoidCallback back) => Row(children: [
        IconButton(
          tooltip: 'برگشت',
          onPressed: back,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          alignment: AlignmentDirectional.centerStart,
          icon: const Icon(Icons.arrow_back_rounded, size: 22, color: AppColors.black1),
        ),
        Expanded(child: NText(title, size: 17, weight: 1000, maxLines: 1)),
      ]);

  List<Widget> _binderStep() {
    final shelf = _shelf;
    final typing = _typing || shelf.isEmpty;
    final taken = {for (final b in shelf) b.key};
    return [
      _stepHead('در کدام دفتر می‌نویسید؟', () => _go(() => _picking = false)),
      const SizedBox(height: 8),
      for (final b in shelf)
        _Option(
          label: b.label,
          note: b.chapters.isEmpty ? null : '${b.namedChapters == 0 ? '' : '${faNum(b.namedChapters)} فصل، '}${faNum(b.count)} جزوه',
          onTap: () => _go(() => _subject = b.label),
        ),
      if (typing)
        _NewThing(
          controller: _text,
          hint: 'نام دفتر، مثلاً فیزیک',
          maxLength: 40,
          chips: [
            for (final s in kSubjectSuggestions)
              if (!taken.contains(placeKey(s))) s
          ],
          onChanged: () => setState(() {}),
          onDone: () => _go(() => _subject = _text.text.trim()),
        )
      else
        _Option(label: 'دفتر تازه…', add: true, onTap: () => setState(() => _typing = true)),
      _Skip(label: 'بدون دفتر', onTap: () => _choose((subject: '', chapter: ''))),
    ];
  }

  List<Widget> _chapterStep(String subject) {
    final chapters = _binderOf(subject)?.named ?? const <BinderChapter>[];
    final typing = _typing || chapters.isEmpty;
    return [
      _stepHead('کدام فصل از $subject؟', () => _go(() => _subject = null)),
      const SizedBox(height: 8),
      for (final c in chapters)
        _Option(
          label: c.name,
          note: c.pending.isEmpty ? '${faNum(c.count)} جزوه' : '${faNum(c.pending.length)} مانده',
          onTap: () => _choose((subject: subject, chapter: c.name)),
        ),
      if (typing)
        _NewThing(
            controller: _text,
            hint: 'مثلاً حرکت، یا فصل ۱',
            maxLength: 60,
            onChanged: () => setState(() {}),
            onDone: () => _choose((subject: subject, chapter: _text.text.trim())))
      else
        _Option(label: 'فصل تازه…', add: true, onTap: () => setState(() => _typing = true)),
      _Skip(label: 'بدون فصل', onTap: () => _choose((subject: subject, chapter: ''))),
    ];
  }
}

/// A place (or a topic waiting) on the new note page; dark when chosen.
class _PlaceChip extends StatelessWidget {
  const _PlaceChip({required this.label, required this.onTap, this.on = false});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      selected: on,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40, maxWidth: 260),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(color: on ? AppColors.inverse : AppColors.gray1, borderRadius: BorderRadius.circular(100)),
          child: Align(widthFactor: 1, heightFactor: 1, child: NText(label, size: 12.5, weight: 900, color: on ? Colors.white : AppColors.black1, maxLines: 1)),
        ),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({required this.label, required this.onTap, this.note, this.add = false});

  final String label;
  final String? note;
  final VoidCallback onTap;
  final bool add;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: add ? AppColors.white : AppColors.gray1,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: add ? AppColors.gray2 : AppColors.gray1, width: 1.5),
          ),
          child: Row(children: [
            if (add) ...[const Icon(Icons.add_rounded, size: 18, color: AppColors.gray), const SizedBox(width: 6)],
            Expanded(child: NText(label, size: 13.5, weight: 900, color: add ? AppColors.gray : AppColors.black1, maxLines: 2, height: 1.5)),
            if (note != null) ...[
              const SizedBox(width: 8),
              NText(note!, size: 11, weight: 800, color: AppColors.gray, maxLines: 1),
            ],
          ]),
        ),
      ),
    );
  }
}

/// The «… تازه» box: a name, the usual names as chips, and «ادامه».
class _NewThing extends StatelessWidget {
  const _NewThing({
    required this.controller,
    required this.hint,
    required this.onChanged,
    required this.onDone,
    this.maxLength = 80,
    this.chips = const [],
  });

  final TextEditingController controller;
  final String hint;
  final int maxLength;
  final List<String> chips;
  final VoidCallback onChanged;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final empty = controller.text.trim().isEmpty;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Box(
        controller: controller,
        hint: hint,
        maxLength: maxLength,
        autofocus: true,
        onChanged: (_) => onChanged(),
        onSubmitted: (_) => empty ? null : onDone(),
      ),
      if (chips.isNotEmpty) ...[
        const SizedBox(height: 8),
        Wrap(spacing: 7, runSpacing: 7, children: [
          for (final s in chips)
            GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                controller.text = s;
                controller.selection = TextSelection.collapsed(offset: s.length);
                onChanged();
              },
              child: Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 13),
                decoration: BoxDecoration(
                  color: placeKey(s) == placeKey(controller.text) ? AppColors.inverse : AppColors.gray1,
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Center(
                  widthFactor: 1,
                  child: NText(s, size: 12.5, weight: 800, color: placeKey(s) == placeKey(controller.text) ? Colors.white : AppColors.black1, maxLines: 1),
                ),
              ),
            ),
        ]),
      ],
      const SizedBox(height: 12),
      ReButton(text: 'ادامه', onPressed: empty ? null : onDone),
    ]);
  }
}

class _Skip extends StatelessWidget {
  const _Skip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 2),
        child: NText(label, size: 12.5, weight: 800, color: AppColors.gray, align: TextAlign.center),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// «فصل جدید» and «موضوع به این فصل»: a typed table of contents

/// Topic names, one per line; each becomes an empty note to write later.
/// Without [chapter] it is «فصل جدید» and asks the chapter's name too.
/// Returns how many topics were made.
Future<int?> showTopicsSheet(BuildContext context, {required String subject, String? chapter}) =>
    _sheet<int>(context, (context) => _TopicsSheet(subject: subject, chapter: chapter));

class _TopicsSheet extends StatefulWidget {
  const _TopicsSheet({required this.subject, this.chapter});

  final String subject;
  final String? chapter;

  @override
  State<_TopicsSheet> createState() => _TopicsSheetState();
}

class _TopicsSheetState extends State<_TopicsSheet> {
  static const _max = 30;

  final _name = TextEditingController();
  final _lines = [TextEditingController()];
  final _focus = [FocusNode()];
  bool _busy = false;

  bool get _newChapter => widget.chapter == null;

  List<String> get _topics => [
        for (final c in _lines)
          if (c.text.trim().isNotEmpty) c.text.trim()
      ];

  @override
  void dispose() {
    _name.dispose();
    for (final c in _lines) {
      c.dispose();
    }
    for (final f in _focus) {
      f.dispose();
    }
    super.dispose();
  }

  /// Enter on a line: the next line, made if needed.
  void _next(int i) {
    if (_lines[i].text.trim().isEmpty) return;
    if (i == _lines.length - 1) {
      if (_lines.length >= _max) return;
      setState(() {
        _lines.add(TextEditingController());
        _focus.add(FocusNode());
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus[i + 1].requestFocus();
    });
  }

  void _remove(int i) {
    setState(() {
      _lines.removeAt(i).dispose();
      _focus.removeAt(i).dispose();
      if (_lines.isEmpty) {
        _lines.add(TextEditingController());
        _focus.add(FocusNode());
      }
    });
  }

  Future<void> _save() async {
    final repo = NotesStore.instance.own;
    final chapter = (widget.chapter ?? _name.text).trim();
    final topics = _topics;
    if (repo == null || topics.isEmpty) return;
    setState(() => _busy = true);
    var made = 0;
    try {
      for (final t in topics) {
        final note = await repo.create(title: t, subject: widget.subject, chapter: chapter, cover: PastelDesign.stars.preset);
        made++;
        // A server from before binders drops the chapter: stop there.
        if (note.chapter.trim() != chapter) throw const OwnNoteException('old server');
      }
      if (mounted) Navigator.of(context).pop(made);
    } catch (e) {
      if (!mounted) return;
      showReToast(context, e is OwnNoteException ? 'برای این کار اپ رو به‌روز کن.' : 'ساختن موضوع‌ها ناموفق بود. دوباره امتحان کن.', ReToastType.error);
      if (made > 0) {
        Navigator.of(context).pop(made);
      } else {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = _topics.length;
    final ready = n > 0 && (!_newChapter || _name.text.trim().isNotEmpty);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Grab(),
          NText(_newChapter ? 'فصل جدید تو دفتر ${widget.subject}' : 'موضوع به ${widget.chapter!.isEmpty ? 'بدون فصل' : widget.chapter}',
              size: 18, weight: 1000, maxLines: 2, height: 1.5),
          const SizedBox(height: 14),
          if (_newChapter) ...[
            const NText('اسم فصل', size: 13.5, weight: 900),
            const SizedBox(height: 6),
            _Box(
                controller: _name,
                hint: 'مثلا حرکت، یا فصل ۱',
                maxLength: 60,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _focus.first.requestFocus()),
            const SizedBox(height: 14),
          ],
          const Row(children: [
            NText('موضوع‌هاش', size: 13.5, weight: 900),
            SizedBox(width: 6),
            NText('هر خط یه جزوه', size: 11.5, weight: 700, color: AppColors.gray),
          ]),
          const SizedBox(height: 6),
          for (var i = 0; i < _lines.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(children: [
                SizedBox(width: 22, child: NText(faNum(i + 1), size: 12, weight: 900, color: AppColors.gray, align: TextAlign.center)),
                const SizedBox(width: 6),
                Expanded(
                  child: _Box(
                    controller: _lines[i],
                    focus: _focus[i],
                    autofocus: !_newChapter && i == 0,
                    hint: i == 0 ? 'مثلا سقوط آزاد' : 'موضوع بعدی',
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _next(i),
                  ),
                ),
                if (_lines.length > 1)
                  IconButton(
                    tooltip: 'حذف',
                    onPressed: () => _remove(i),
                    icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.gray),
                  ),
              ]),
            ),
          if (_lines.length < _max)
            GestureDetector(
              onTap: () => _next(_lines.length - 1),
              behavior: HitTestBehavior.opaque,
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  Icon(Icons.add_rounded, size: 17, color: AppColors.gray),
                  SizedBox(width: 4),
                  NText('یه خط دیگه', size: 12.5, weight: 800, color: AppColors.gray),
                ]),
              ),
            ),
          const SizedBox(height: 4),
          const NText('بعداً هم می‌تونی اضافه کنی؛ هر کدوم رو هر وقت خواستی بنویس.', size: 11.5, weight: 600, color: AppColors.gray, height: 1.7),
          const SizedBox(height: 14),
          ReButton(text: n > 1 ? 'بساز، ${faNum(n)} موضوع' : 'بسازش', onPressed: _busy || !ready ? null : _save),
        ]),
      ),
    );
  }
}

/// «جزوه‌هات این‌طوری مرتب می‌شن»: the shelf's one-time map of binder,
/// chapter and topic. Closing it hides it for good.
class BinderCoach extends StatelessWidget {
  const BinderCoach({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    Widget level(IconData icon, String name, String sub) => Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(4, 9, 4, 8),
            decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              Icon(icon, size: 20, color: AppColors.black1),
              const SizedBox(height: 3),
              NText(name, size: 12.5, weight: 1000, maxLines: 1),
              NText(sub, size: 10.5, weight: 700, color: AppColors.gray, maxLines: 1),
            ]),
          ),
        );
    const arrow = Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.gray2));
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(22), boxShadow: notesSoftShadow),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Expanded(child: NText('ساختار این بخش این‌طوریه', size: 13.5, weight: 1000, maxLines: 1)),
          GestureDetector(
            onTap: onClose,
            behavior: HitTestBehavior.opaque,
            child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.close_rounded, size: 18, color: AppColors.gray, semanticLabel: 'بستن')),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          level(Icons.menu_book_rounded, 'دفتر', 'هر درس'),
          arrow,
          level(Icons.bookmark_outline_rounded, 'فصل', 'هر جور بخوای'),
          arrow,
          level(Icons.description_outlined, 'موضوع', 'یه جزوه'),
        ]),
      ]),
    );
  }
}

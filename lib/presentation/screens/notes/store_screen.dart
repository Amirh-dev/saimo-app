import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/note_detail_screen.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/presentation/screens/notes/package_screens.dart';
import 'package:simo_learn/presentation/screens/notes/pastel_cover.dart';
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:solar_icons/solar_icons.dart';

/// What the store shows: everything, or one kind.
enum StoreKind {
  all('همه'),
  packages('بسته‌ها'),
  notes('جزوه‌ها'),
  exams('آزمون‌ها'),
  decks('فلش‌کارت‌ها');

  const StoreKind(this.label);
  final String label;
}

/// The store: everything on sale in one place. Tabs pick a kind (packages,
/// notes, exam sets, card decks); the subject chips narrow any of them. «همه»
/// shows a few of each kind, with a way into its tab.
class StoreScreen extends StatefulWidget {
  const StoreScreen({super.key, this.kind = StoreKind.all});

  final StoreKind kind;

  @override
  State<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends State<StoreScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  late StoreKind _kind = widget.kind;
  String? _subject;
  Map<StoreKind, List<StoreNote>>? _lists;
  List<StoreNote> _newest = const [];
  List<String> _subjects = const [];
  bool _searching = false;
  bool _failed = false;
  int _request = 0;

  /// In «همه», how many of each kind before «همه رو ببین».
  static const _peek = 4;

  @override
  void initState() {
    super.initState();
    load();
    final repo = NotesStore.instance.repository;
    unawaited(repo?.subjects().then((s) {
      if (mounted) setState(() => _subjects = s);
    }).catchError((Object _) {}));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> load() async {
    final repo = NotesStore.instance.repository;
    if (repo == null) return;
    final request = ++_request;
    setState(() => _failed = false);
    final search = _search.text.trim().isEmpty ? null : _search.text.trim();
    final subject = _subject;
    final kind = _kind;
    bool want(StoreKind k) => kind == StoreKind.all || kind == k;
    const none = <StoreNote>[];
    try {
      final (notes, exams, packages, decks) = await (
        want(StoreKind.notes) ? repo.store(subject: subject, search: search) : Future.value(none),
        want(StoreKind.exams) ? repo.store(subject: subject, search: search, exams: true) : Future.value(none),
        want(StoreKind.packages) ? _safe(() => repo.packages(subject: subject, search: search)) : Future.value(none),
        want(StoreKind.decks) ? _safe(() => repo.decks(subject: subject, search: search)) : Future.value(none),
      ).wait;
      if (!mounted || request != _request) return;
      setState(() {
        _lists = {StoreKind.notes: notes, StoreKind.exams: exams, StoreKind.packages: packages, StoreKind.decks: decks};
        if (kind == StoreKind.all && subject == null && search == null) _newest = notes.where((n) => !n.owned).take(3).toList();
      });
    } catch (_) {
      if (mounted && request == _request) setState(() => _failed = true);
    }
  }

  /// Packages and decks never stop the store from showing: on any error
  /// (an older server, say) there are none.
  Future<List<StoreNote>> _safe(Future<List<StoreNote>> Function() get) async {
    try {
      return await get();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _open(StoreNote n) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NoteDetailScreen(noteId: n.id, preview: n)));
    await load();
  }

  void _setKind(StoreKind k) {
    if (k == _kind) return;
    setState(() {
      _kind = k;
      _lists = null;
    });
    load();
  }

  void _setSubject(String? s) {
    setState(() => _subject = s);
    load();
  }

  @override
  Widget build(BuildContext context) {
    final lists = _lists;
    final searching = _search.text.trim().isNotEmpty;
    return NotesPage(
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Row(children: [
            NRoundButton(label: 'برگشت', icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).maybePop()),
            const SizedBox(width: 12),
            Expanded(
              child: _searching
                  ? Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(100), boxShadow: notesSoftShadow),
                      child: TextField(
                        controller: _search,
                        autofocus: true,
                        textDirection: TextDirection.rtl,
                        textInputAction: TextInputAction.search,
                        style: TextStyle(fontFamily: AppFonts.iranSansVar, fontVariations: AppFonts.fontVariations(600), fontSize: 14, color: AppColors.black1),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          hintText: 'درس، فصل یا اسم',
                          hintStyle:
                              TextStyle(fontFamily: AppFonts.iranSansVar, fontVariations: AppFonts.fontVariations(500), fontSize: 14, color: AppColors.gray),
                        ),
                        onChanged: (_) {
                          _debounce?.cancel();
                          _debounce = Timer(const Duration(milliseconds: 400), load);
                        },
                        onSubmitted: (_) => load(),
                      ),
                    )
                  : const NText('فروشگاه', size: 24, weight: 1000, maxLines: 1),
            ),
            const SizedBox(width: 12),
            NRoundButton(
              label: _searching ? 'بستن جست‌وجو' : 'جست‌وجو',
              icon: _searching ? Icons.close_rounded : SolarIconsOutline.magnifier,
              onTap: () {
                setState(() => _searching = !_searching);
                if (!_searching && _search.text.isNotEmpty) {
                  _search.clear();
                  load();
                }
              },
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Container(
            height: 46,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(100), boxShadow: notesSoftShadow),
            child: Row(children: [
              for (final k in StoreKind.values)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: _kind == k,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _setKind(k),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(color: _kind == k ? AppColors.black1 : Colors.transparent, borderRadius: BorderRadius.circular(100)),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: NText(k.label, size: 12.5, weight: _kind == k ? 900 : 700, color: _kind == k ? Colors.white : AppColors.black1, maxLines: 1),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ),
        if (_subjects.isNotEmpty)
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              children: [
                for (final f in <String?>[null, ..._subjects]) ...[
                  _SubjectChip(label: f ?? 'همهٔ درس‌ها', on: _subject == f, onTap: () => _setSubject(f)),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.black1,
            onRefresh: load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 40),
              children: [
                if (_failed)
                  NMessage(title: 'فروشگاه باز نشد', body: 'اینترنتت رو چک کن.', action: 'دوباره امتحان کن', onAction: load)
                else if (lists == null)
                  const Padding(padding: EdgeInsets.all(40), child: Center(child: ReDotsLoader(color: AppColors.black1)))
                else if (_kind == StoreKind.all)
                  ..._all(lists, searching)
                else if (lists[_kind]!.isEmpty)
                  _empty(searching)
                else
                  ..._kindList(_kind, lists[_kind]!),
              ],
            ),
          ),
        ),
      ]),
    );
  }

  Widget _empty(bool searching) => NMessage(
        title: 'چیزی پیدا نشد',
        body: searching ? 'یه کلمه دیگه رو امتحان کن.' : 'این‌جا هنوز چیزی نیست؛ یه درس یا بخش دیگه رو ببین.',
        icon: SolarIconsOutline.magnifier,
      );

  /// «همه»: the banner, then a few of each kind that has any.
  List<Widget> _all(Map<StoreKind, List<StoreNote>> lists, bool searching) {
    final kinds = [StoreKind.packages, StoreKind.notes, StoreKind.exams, StoreKind.decks].where((k) => lists[k]!.isNotEmpty).toList();
    if (kinds.isEmpty) return [_empty(searching)];
    return [
      if (_newest.isNotEmpty && !_searching) ...[
        _Banner(notes: _newest, onOpen: _open),
        const SizedBox(height: 8),
      ],
      for (final k in kinds) ...[
        _SectionHead(
          title: k.label,
          more: lists[k]!.length > (k == StoreKind.packages ? 2 : _peek) ? 'همه رو ببین' : null,
          onMore: () => _setKind(k),
        ),
        ..._kindList(k, lists[k]!.take(k == StoreKind.packages ? 2 : _peek).toList()),
        const SizedBox(height: 8),
      ],
    ];
  }

  List<Widget> _kindList(StoreKind k, List<StoreNote> items) {
    if (k == StoreKind.packages) {
      return [for (final p in items) ...[_PackageTile(package: p, onTap: () => _open(p)), const SizedBox(height: 12)]];
    }
    return [
      LayoutBuilder(builder: (context, c) {
        const gap = 12.0;
        final w = (c.maxWidth - gap) / 2;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final n in items) SizedBox(width: w, child: StoreNoteTile(note: n, onTap: () => _open(n))),
        ]);
      }),
      const SizedBox(height: 12),
    ];
  }
}

class _SectionHead extends StatelessWidget {
  const _SectionHead({required this.title, required this.onMore, this.more});
  final String title;
  final String? more;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 0, 10),
        child: Row(children: [
          Expanded(child: NText(title, size: 18, weight: 1000, maxLines: 1)),
          if (more != null)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onMore,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  NText(more!, size: 13, weight: 800, color: AppColors.gray, maxLines: 1),
                  const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.gray),
                ]),
              ),
            ),
        ]),
      );
}

class _SubjectChip extends StatelessWidget {
  const _SubjectChip({required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 13),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: on ? AppColors.black1 : const Color(0xFFDADDE3), width: 1.3),
          ),
          child: NText(label, size: 12, weight: on ? 900 : 700, color: on ? AppColors.black1 : AppColors.gray, maxLines: 1),
        ),
      );
}

/// The banner: what's new in the store, with the newest covers fanned out.
class _Banner extends StatelessWidget {
  const _Banner({required this.notes, required this.onOpen});

  final List<StoreNote> notes;
  final void Function(StoreNote) onOpen;

  @override
  Widget build(BuildContext context) {
    final first = notes.first;
    final meta = [
      if (first.sectionCount > 0) 'درسنامه',
      if (first.questionCount > 0) 'تست',
      if (first.cardCount > 0) 'کارت مرور',
    ];
    return GestureDetector(
      onTap: () => onOpen(first),
      child: Container(
        height: 196,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: const LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF171A2E), Color(0xFF1B1D33), Color(0xFF3E2229)],
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          // The fanned covers, on the left.
          for (var i = notes.length - 1; i >= 0; i--)
            Positioned(
              left: 18.0 + i * 26,
              top: 34.0 + i * 4,
              child: Transform.rotate(
                angle: (i - (notes.length - 1) / 2) * -0.16,
                child: BookCover(cover: notes[i].coverUrl, title: notes[i].title, subject: notes[i].subject, width: 92, showLabel: i == 0),
              ),
            ),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 20, 0, 18),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      height: 28,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(color: const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(100)),
                      child: const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.auto_awesome_rounded, size: 13, color: Color(0xFFFF8A66)),
                        SizedBox(width: 5),
                        NText('تازه رسید', size: 11.5, weight: 800, color: Colors.white, maxLines: 1),
                      ]),
                    ),
                    const SizedBox(height: 10),
                    NText(first.title, size: 20, weight: 1000, color: Colors.white, maxLines: 2, height: 1.5),
                    if (meta.isNotEmpty) NText(meta.join('، '), size: 12, weight: 600, color: const Color(0xB3FFFFFF), maxLines: 1),
                    const Spacer(),
                    Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(100)),
                      child: const Row(mainAxisSize: MainAxisSize.min, children: [
                        NText('ببین', size: 14, weight: 900, color: Colors.white, maxLines: 1),
                        SizedBox(width: 6),
                        Icon(Icons.arrow_forward_rounded, size: 18, color: Colors.white),
                      ]),
                    ),
                  ]),
                ),
                SizedBox(width: 92.0 + math.min(notes.length - 1, 2) * 26 + 24),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// One note in the store grid.
class StoreNoteTile extends StatelessWidget {
  const StoreNoteTile({super.key, required this.note, required this.onTap});

  final StoreNote note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Widget price;
    if (note.owned) {
      price = const NPill('خریدی', background: kRightSoft, color: kRightInk, icon: SolarIconsBold.checkCircle);
    } else if (note.isFree) {
      price = const NText('رایگان', size: 15, weight: 1000, color: kRightInk, maxLines: 1);
    } else {
      price = NText(faNum(note.priceToman), size: 15, weight: 1000, maxLines: 1);
    }
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(28), boxShadow: notesSoftShadow),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          LayoutBuilder(builder: (context, c) {
            return Center(child: BookCover(cover: note.coverUrl, title: note.title, subject: note.subject, width: c.maxWidth * 0.72));
          }),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              NText(note.title, size: 13.5, weight: 900, maxLines: 2, height: 1.5),
              if (note.author != null) NText(note.author!.displayName, size: 11, weight: 600, color: AppColors.gray, maxLines: 1),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: price)),
                if (note.isExam) const NPill('آزمون', background: kBlueSoft, color: kBlueInk),
                if (note.isDeck) NPill('${faNum(note.cardCount)} کارت', background: Kit.yellow, color: Kit.yellowInk),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// A package in the store: a wide pastel card with what it holds.
class _PackageTile extends StatelessWidget {
  const _PackageTile({required this.package, required this.onTap});

  final StoreNote package;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = package.package;
    final separate = t?.separateToman ?? 0;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        decoration: BoxDecoration(color: Kit.blue, borderRadius: BorderRadius.circular(28)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const NPill('بسته', background: Colors.white, color: Kit.blueInk),
              const SizedBox(height: 8),
              NText(package.title, size: 16, weight: 1000, maxLines: 2, height: 1.5),
              if (package.author != null) NText(package.author!.displayName, size: 11.5, weight: 600, color: Kit.muted, maxLines: 1),
              if (t != null) ...[
                const SizedBox(height: 6),
                NText(packageChips(t).join('، '), size: 12, weight: 700, color: Kit.blueInk, maxLines: 2, height: 1.7),
              ],
              const SizedBox(height: 10),
              Row(children: [
                if (package.owned)
                  const NPill('خریدی', background: kRightSoft, color: kRightInk, icon: SolarIconsBold.checkCircle)
                else ...[
                  NText(package.isFree ? 'رایگان' : faNum(package.priceToman), size: 16, weight: 1000, maxLines: 1),
                  if (separate > package.priceToman && !package.isFree) ...[
                    const SizedBox(width: 8),
                    NText('جدا جدا ${faNum(separate)}', size: 11.5, weight: 600, color: Kit.muted, maxLines: 1),
                  ],
                ],
              ]),
            ]),
          ),
          const SizedBox(width: 10),
          BookCover(cover: package.coverUrl, title: package.title, subject: package.subject, width: 78),
        ]),
      ),
    );
  }
}

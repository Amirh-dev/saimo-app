import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_search.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/note_detail_screen.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/presentation/screens/notes/package_screens.dart';
import 'package:simo_learn/presentation/screens/notes/pastel_cover.dart';
import 'package:simo_learn/presentation/screens/notes/store_filter_sheet.dart';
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
/// notes, exam sets, card decks); the subject chips and the tag filter (grade,
/// major, chapter, type) narrow any of them. «همه»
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

  /// The card decks bought: one thin row that opens on a tap.
  List<StoreNote> _bought = const [];
  bool _boughtOpen = false;
  List<String> _subjects = const [];

  /// The tags in [_subject] that can be filtered by, and the ones picked.
  List<NoteTag> _tags = const [];
  Set<NoteTag> _picked = const {};
  bool _searching = false;
  bool _failed = false;
  int _request = 0;

  /// In «همه», how many of each kind before «همه رو ببین».
  static const _peek = 4;

  @override
  void initState() {
    super.initState();
    load();
    _loadTags();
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

  /// The filter's choices for the chosen subject; a server without tags (or
  /// any error) leaves the store without the filter.
  Future<void> _loadTags() async {
    final subject = _subject;
    try {
      final tags = await NotesStore.instance.repository?.storeTags(subject: subject) ?? const <NoteTag>[];
      if (mounted && subject == _subject) setState(() => _tags = [for (final t in tags) if (t.kind != NoteTagKind.subject) t]);
    } catch (_) {}
  }

  Future<void> _openFilter() async {
    final picked = await showStoreFilterSheet(context, tags: _tags, picked: _picked, subject: _subject);
    if (picked != null && mounted) _setTags(picked);
  }

  void _setTags(Set<NoteTag> tags) {
    setState(() => _picked = tags);
    load();
  }

  Future<void> load() async {
    final repo = NotesStore.instance.repository;
    if (repo == null) return;
    final request = ++_request;
    setState(() => _failed = false);
    final search = _search.text.trim().isEmpty ? null : _search.text.trim();
    final subject = _subject;
    final kind = _kind;
    final tags = _picked.toList();
    bool want(StoreKind k) => kind == StoreKind.all || kind == k;
    const none = <StoreNote>[];
    try {
      final (notes, exams, packages, decks, bought) = await (
        want(StoreKind.notes) ? repo.store(subject: subject, search: search, tags: tags) : Future.value(none),
        want(StoreKind.exams) ? repo.store(subject: subject, search: search, tags: tags, exams: true) : Future.value(none),
        want(StoreKind.packages) ? _safe(() => repo.packages(subject: subject, search: search, tags: tags)) : Future.value(none),
        want(StoreKind.decks) ? _safe(() => repo.decks(subject: subject, search: search, tags: tags)) : Future.value(none),
        want(StoreKind.decks) ? _safe(repo.myDecks) : Future.value(none),
      ).wait;
      if (!mounted || request != _request) return;
      setState(() {
        final mine = {for (final d in bought) d.id};
        _bought = [
          for (final d in bought)
            if ((subject == null || d.subject == subject) && (search == null || searchMatch('${d.title} ${d.subject}', search) != null)) d
        ];
        _lists = {
          StoreKind.notes: notes,
          StoreKind.exams: exams,
          StoreKind.packages: packages,
          // Bought ones have their own row.
          StoreKind.decks: [for (final d in decks) if (!mine.contains(d.id)) d],
        };
        if (kind == StoreKind.all && subject == null && search == null && tags.isEmpty) _newest = notes.where((n) => !n.owned).take(3).toList();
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
    if (s == _subject) return;
    setState(() {
      _subject = s;
      // A chapter belongs to its subject; the other tags stay.
      _picked = {for (final t in _picked) if (t.kind != NoteTagKind.chapter) t};
    });
    load();
    _loadTags();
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
                        decoration: BoxDecoration(color: _kind == k ? AppColors.inverse : Colors.transparent, borderRadius: BorderRadius.circular(100)),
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
        if (_subjects.isNotEmpty || _tags.isNotEmpty)
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              children: [
                if (_tags.isNotEmpty || _picked.isNotEmpty) ...[
                  _FilterChip(on: _picked.isNotEmpty, onTap: _openFilter),
                  const SizedBox(width: 6),
                  for (final t in _picked) ...[
                    _PickedTag(label: t.title, onRemove: () => _setTags({..._picked}..remove(t))),
                    const SizedBox(width: 6),
                  ],
                ],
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
                  NMessage(title: 'فروشگاه باز نشد', body: 'اینترنت خود را بررسی کنید.', action: 'دوباره امتحان کنید', onAction: load)
                else if (lists == null)
                  const Padding(padding: EdgeInsets.all(40), child: Center(child: ReDotsLoader(color: AppColors.black1)))
                else if (_kind == StoreKind.all)
                  ..._all(lists, searching)
                else ...[
                  if (_kind == StoreKind.decks && _bought.isNotEmpty) ...[_boughtRow(), const SizedBox(height: 12)],
                  if (lists[_kind]!.isNotEmpty)
                    ..._kindList(_kind, lists[_kind]!)
                  else if (_kind != StoreKind.decks || _bought.isEmpty)
                    _empty(searching),
                ],
              ],
            ),
          ),
        ),
      ]),
    );
  }

  Widget _empty(bool searching) => NMessage(
        title: 'چیزی پیدا نشد',
        body: searching
            ? 'کلمهٔ دیگری را امتحان کنید.'
            : _picked.isNotEmpty
                ? 'با این فیلترها چیزی نداریم؛ یکی از آن‌ها را بردارید.'
                : 'این‌جا هنوز چیزی نیست؛ درس یا بخش دیگری را ببینید.',
        icon: SolarIconsOutline.magnifier,
      );

  /// «همه»: the banner, then a few of each kind that has any.
  List<Widget> _all(Map<StoreKind, List<StoreNote>> lists, bool searching) {
    final kinds = [StoreKind.packages, StoreKind.notes, StoreKind.exams, StoreKind.decks].where((k) => lists[k]!.isNotEmpty || (k == StoreKind.decks && _bought.isNotEmpty)).toList();
    if (kinds.isEmpty) return [_empty(searching)];
    return [
      if (_newest.isNotEmpty && !_searching && _picked.isEmpty) ...[
        _Banner(notes: _newest, onOpen: _open),
        const SizedBox(height: 8),
      ],
      for (final k in kinds) ...[
        _SectionHead(
          title: k.label,
          more: lists[k]!.length > (k == StoreKind.packages ? 2 : _peek) ? 'دیدن همه' : null,
          onMore: () => _setKind(k),
        ),
        if (k == StoreKind.decks && _bought.isNotEmpty) ...[_boughtRow(), const SizedBox(height: 12)],
        ..._kindList(k, lists[k]!.take(k == StoreKind.packages ? 2 : _peek).toList()),
        const SizedBox(height: 8),
      ],
    ];
  }

  Widget _boughtRow() => _BoughtDecks(decks: _bought, open: _boughtOpen, onToggle: () => setState(() => _boughtOpen = !_boughtOpen), onOpen: _open);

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

/// «خریدهای من»: closed it is one thin row; a tap lists the bought decks.
class _BoughtDecks extends StatelessWidget {
  const _BoughtDecks({required this.decks, required this.open, required this.onToggle, required this.onOpen});
  final List<StoreNote> decks;
  final bool open;
  final VoidCallback onToggle;
  final ValueChanged<StoreNote> onOpen;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(22), boxShadow: notesSoftShadow),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Semantics(
              button: true,
              expanded: open,
              label: 'خریدهای من، ${faNum(decks.length)} دسته',
              excludeSemantics: true,
              child: GestureDetector(
                key: const ValueKey('bought-decks'),
                behavior: HitTestBehavior.opaque,
                onTap: onToggle,
                child: SizedBox(
                  height: 44,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(children: [
                      const Icon(SolarIconsBold.checkCircle, size: 18, color: kRightInk),
                      const SizedBox(width: 8),
                      const Expanded(child: NText('خریدهای من', size: 13.5, weight: 900, maxLines: 1)),
                      NText('${faNum(decks.length)} دسته', size: 12, weight: 700, color: AppColors.gray, maxLines: 1),
                      const SizedBox(width: 4),
                      AnimatedRotation(
                        turns: open ? 0.5 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: const Icon(Icons.expand_more_rounded, size: 20, color: AppColors.gray),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
            if (open)
              for (final d in decks)
                Semantics(
                  button: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onOpen(d),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 14),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: const BoxDecoration(border: Border(top: BorderSide(color: ThemeColor(0xFFF0F0F4, 0xFF2A3152)))),
                      child: Row(children: [
                        BookCover(cover: d.coverUrl, title: d.title, subject: d.subject, width: 30, showLabel: false),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            NText(d.title, size: 13.5, weight: 900, maxLines: 1),
                            NText('${faNum(d.cardCount)} کارت', size: 11.5, weight: 600, color: AppColors.gray, maxLines: 1),
                          ]),
                        ),
                        const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.gray),
                      ]),
                    ),
                  ),
                ),
          ]),
        ),
      );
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
            color: on ? AppColors.whiteSec : Colors.transparent,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: on ? AppColors.black1 : const ThemeColor(0xFFDADDE3, 0xFF2A3152), width: 1.3),
          ),
          child: NText(label, size: 12, weight: on ? 900 : 700, color: on ? AppColors.black1 : AppColors.gray, maxLines: 1),
        ),
      );
}

/// Opens the tag filter; dark while some are on.
class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.on, required this.onTap});
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: on ? AppColors.inverse : AppColors.whiteSec, borderRadius: BorderRadius.circular(100), boxShadow: notesSoftShadow),
            child: Row(children: [
              Icon(Icons.tune_rounded, size: 16, color: on ? Colors.white : AppColors.black1),
              const SizedBox(width: 5),
              NText('فیلتر', size: 12, weight: 900, color: on ? Colors.white : AppColors.black1, maxLines: 1),
            ]),
          ),
        ),
      );
}

/// A tag that is on; a tap takes it off.
class _PickedTag extends StatelessWidget {
  const _PickedTag({required this.label, required this.onRemove});
  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'برداشتن فیلتر',
        child: GestureDetector(
          onTap: onRemove,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11),
            decoration: BoxDecoration(color: Kit.blue, borderRadius: BorderRadius.circular(100)),
            child: Row(children: [
              NText(label, size: 12, weight: 900, color: Kit.blueInk, maxLines: 1),
              const SizedBox(width: 4),
              const Icon(Icons.close_rounded, size: 14, color: Kit.blueInk),
            ]),
          ),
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
                        NText('ببینید', size: 14, weight: 900, color: Colors.white, maxLines: 1),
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
    } else if (note.comesWithNote) {
      // No price of its own: not free, sold inside a package.
      price = const NText('فقط در بسته', size: 13, weight: 900, color: AppColors.gray, maxLines: 1);
    } else if (note.isFree) {
      price = const NText('رایگان', size: 15, weight: 1000, color: kRightInk, maxLines: 1);
    } else {
      final amount = NText(faNum(note.priceToman), size: 15, weight: 1000, maxLines: 1);
      price = note.listPriceToman > note.priceToman
          ? Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(fit: BoxFit.scaleDown, child: DiscountLine(note: note, size: 12, short: true)),
              amount,
            ])
          : amount;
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
              const NPill('بسته', background: AppColors.whiteSec, color: Kit.blueInk),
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
                  if (package.listPriceToman > package.priceToman && !package.isFree) ...[
                    const SizedBox(width: 8),
                    Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: DiscountLine(note: package, color: Kit.muted))),
                  ] else if (separate > package.priceToman && !package.isFree) ...[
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

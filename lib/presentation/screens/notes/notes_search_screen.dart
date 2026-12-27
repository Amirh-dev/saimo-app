import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simo_learn/features/notes/notes_cache.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_search.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/notes/note_detail_screen.dart';
import 'package:simo_learn/presentation/screens/notes/note_reader_screen.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_note_screen.dart';
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';

/// «توی جزوه‌ها و کارت‌هات بگرد»: one search over the backpack (see
/// notes_search.dart). What's kept on the phone is searched at once; the
/// rest comes in from the server while the student types.
class NotesSearchScreen extends StatefulWidget {
  const NotesSearchScreen({super.key});

  @override
  State<NotesSearchScreen> createState() => _NotesSearchScreenState();
}

class _NotesSearchScreenState extends State<NotesSearchScreen> {
  final _field = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;

  /// What can be found, by where it comes from (own note id, bought note id,
  /// or «cards»), so a fresher copy replaces the old one.
  final Map<String, List<SearchDoc>> _docs = {};
  int _loading = 0;
  List<SearchHit> _hits = const [];
  SearchKind? _filter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _offline => NotesStore.instance.offline;

  void _put(String key, List<SearchDoc> docs) {
    if (!mounted) return;
    _docs[key] = docs;
    _run();
  }

  Future<void> _track(Future<void> Function() job) async {
    if (mounted) setState(() => _loading++);
    try {
      await job();
    } catch (_) {
      // Whatever didn't come is just not searched.
    } finally {
      if (mounted) setState(() => _loading--);
    }
  }

  Future<void> _load() async {
    await NotesCache.instance.open();
    // What's on the phone first.
    for (final n in OwnNotesRepository.cachedList() ?? const <OwnNote>[]) {
      final full = OwnNotesRepository.cached(n.id);
      _put('own:${n.id}', full == null ? [SearchDoc(kind: SearchKind.own, noteId: n.id, source: 'جزوهٔ خودم', text: n.title)] : ownNoteDocs(full));
    }
    for (final n in NotesRepository.cachedMyNotes() ?? const <StoreNote>[]) {
      _put('bought:${n.id}', boughtNoteDocs(n, NotesRepository.cachedDetail(n.id)?.sections ?? const []));
    }
    final cards = NotesRepository.cachedCards();
    if (cards != null) _put('cards', cardDocs(cards.where((c) => !c.ownNote).toList()));
    if (_offline) return;

    final own = NotesStore.instance.own;
    final repo = NotesStore.instance.repository;
    await Future.wait([
      if (own != null)
        _track(() async {
          final list = await own.list();
          await Future.wait([
            for (final n in list)
              _track(() async {
                final kept = OwnNotesRepository.cached(n.id);
                final full = kept != null && kept.updatedAt == n.updatedAt ? kept : await own.open(n.id);
                _put('own:${n.id}', ownNoteDocs(full));
              }),
          ]);
        }),
      if (repo != null) ...[
        _track(() async {
          final list = await repo.myNotes();
          await Future.wait([
            for (final n in list)
              _track(() async {
                _put('bought:${n.id}', boughtNoteDocs(n, NotesRepository.cachedDetail(n.id)?.sections ?? const []));
                if (!NotesRepository.detailFresh(n.id, const Duration(hours: 12))) {
                  final d = await repo.detail(n.id);
                  _put('bought:${n.id}', boughtNoteDocs(n, d.sections));
                }
              }),
          ]);
        }),
        _track(() async {
          final all = await repo.reviewCards();
          _put('cards', cardDocs(all.where((c) => !c.ownNote).toList()));
        }),
      ],
    ]);
  }

  void _typed(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 180), _run);
    setState(() {});
  }

  void _run() {
    if (!mounted) return;
    // Own notes first, then bought ones, then cards.
    final docs = [
      for (final k in SearchKind.values)
        for (final list in _docs.values)
          for (final d in list)
            if (d.kind == k) d
    ];
    setState(() => _hits = searchDocs(docs, _field.text, limit: 120));
  }

  // ---------------------------------------------------------------- opening

  Future<void> _open(SearchHit hit) async {
    final d = hit.doc;
    final nav = Navigator.of(context);
    switch (d.kind) {
      case SearchKind.own:
        await nav.push(MaterialPageRoute<void>(builder: (_) => OwnNoteScreen(noteId: d.noteId, jumpTo: d.blockId)));
      case SearchKind.bought:
        await _openBought(d.noteId, d.sectionKey);
      case SearchKind.card:
        final c = d.card!;
        final go = await _showCard(c);
        if (go == true && mounted) await _openBought(c.noteId, c.sectionKey);
    }
  }

  Future<void> _openBought(String noteId, String? sectionKey) async {
    final nav = Navigator.of(context);
    final repo = NotesStore.instance.repository;
    if (sectionKey != null && repo != null) {
      if (_offline) {
        showReToast(context, 'خوندن جزوه اینترنت می‌خواد.', ReToastType.info);
        return;
      }
      try {
        final detail = NotesRepository.cachedDetail(noteId) ?? await repo.detail(noteId);
        if (!mounted) return;
        await nav.push(MaterialPageRoute<void>(builder: (_) => NoteReaderScreen(detail: detail, sectionKey: sectionKey)));
        return;
      } catch (_) {
        // The note's page instead.
      }
    }
    if (!mounted) return;
    await nav.push(MaterialPageRoute<void>(builder: (_) => NoteDetailScreen(noteId: noteId)));
  }

  /// A card's two sides; true to go to the lesson it comes from.
  Future<bool?> _showCard(ReviewItem c) {
    final question = c.kind == ReviewKind.cloze ? c.cloze.map((p) => p.blank ? '…' : p.text).join() : c.front;
    final answer = c.kind == ReviewKind.cloze ? c.cloze.where((p) => p.blank).map((p) => p.text).join('، ') : c.back;
    final canGo = !c.free && c.noteId.isNotEmpty;
    return showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(
                  width: 40,
                  height: 5,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(9))),
            ),
            NText(c.noteTitle.isEmpty ? 'فلش‌کارت' : c.noteTitle, size: 12.5, weight: 800, color: AppColors.gray, maxLines: 1),
            const SizedBox(height: 10),
            _Side(label: 'سوال', text: question, fill: const ThemeColor(0xFFF3F3F7, 0xFF141930)),
            const SizedBox(height: 8),
            _Side(label: 'جواب', text: answer, fill: const ThemeColor(0xFFEAF6EE, 0xFF214042)),
            if (canGo) ...[
              const SizedBox(height: 14),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  shape: const StadiumBorder(),
                  side: const BorderSide(color: ThemeColor(0xFFDADDE3, 0xFF2A3152), width: 1.5),
                ),
                onPressed: () => Navigator.of(context).pop(true),
                icon: const Icon(Icons.menu_book_rounded, size: 18, color: AppColors.black1),
                label: const NText('برو سر درسش', size: 14, weight: 900, maxLines: 1),
              ),
            ],
          ]),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final q = _field.text.trim();
    final counts = {for (final k in SearchKind.values) k: _hits.where((h) => h.doc.kind == k).length};
    final shown = _filter == null ? _hits : _hits.where((h) => h.doc.kind == _filter).toList();
    return Scaffold(
      backgroundColor: const ThemeColor(0xFFF3F3F7, 0xFF141930),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          bottom: false,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
              child: Row(children: [
                NRoundButton(label: 'برگشت', icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).maybePop()),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    height: 50,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: AppColors.whiteSec,
                      borderRadius: BorderRadius.circular(100),
                      border: Border.all(color: AppColors.black1, width: 2),
                    ),
                    child: Row(children: [
                      const Icon(Icons.search_rounded, size: 22, color: AppColors.black1),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _field,
                          focusNode: _focus,
                          autofocus: true,
                          textDirection: TextDirection.rtl,
                          textInputAction: TextInputAction.search,
                          cursorColor: AppColors.primary,
                          style: _style(15, 800),
                          onChanged: _typed,
                          onSubmitted: (_) => _run(),
                          decoration: InputDecoration(
                            isCollapsed: true,
                            border: InputBorder.none,
                            hintText: 'توی جزوه‌ها و کارت‌هات بگرد',
                            hintStyle: _style(14, 700, color: AppColors.gray),
                          ),
                        ),
                      ),
                      if (_field.text.isNotEmpty)
                        Semantics(
                          button: true,
                          label: 'پاک کردن',
                          excludeSemantics: true,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              _field.clear();
                              _focus.requestFocus();
                              _run();
                            },
                            child: const SizedBox(width: 36, height: 44, child: Icon(Icons.close_rounded, size: 20, color: AppColors.gray)),
                          ),
                        ),
                    ]),
                  ),
                ),
              ]),
            ),
            if (q.length >= 2 && _hits.isNotEmpty)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  _Filter(label: 'همه ${faNum(_hits.length)}', on: _filter == null, onTap: () => setState(() => _filter = null)),
                  for (final (k, label) in const [(SearchKind.own, 'جزوه‌های من'), (SearchKind.bought, 'خریدها'), (SearchKind.card, 'کارت‌ها')])
                    if (counts[k]! > 0) ...[
                      const SizedBox(width: 6),
                      _Filter(label: '$label ${faNum(counts[k]!)}', on: _filter == k, onTap: () => setState(() => _filter = _filter == k ? null : k)),
                    ],
                ]),
              ),
            if (_loading > 0)
              const Padding(padding: EdgeInsets.only(top: 8), child: Center(child: ReDotsLoader(color: AppColors.gray, dotRadius: 3.5))),
            Expanded(child: _results(q, shown)),
          ]),
        ),
      ),
    );
  }

  Widget _results(String q, List<SearchHit> shown) {
    if (q.length < 2) {
      return _Note(
        icon: Icons.search_rounded,
        title: q.isEmpty ? 'دنبال چی می‌گردی؟' : 'یه حرف دیگه هم بنویس',
        body: _offline
            ? 'بدون اینترنت فقط چیزهایی پیدا می‌شه که قبلاً روی گوشیت باز شده.'
            : 'جزوه‌های خودت، جزوه‌هایی که خریدی (اسم درس‌ها) و همهٔ فلش‌کارت‌های جعبه.',
      );
    }
    if (shown.isEmpty) {
      if (_loading > 0) return const SizedBox.shrink();
      return const _Note(icon: Icons.search_off_rounded, title: 'چیزی پیدا نشد', body: 'یه کلمهٔ کوتاه‌تر یا جور دیگه بنویسش.');
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: shown.length,
      itemBuilder: (_, i) => _Hit(hit: shown[i], onTap: () => _open(shown[i])),
    );
  }
}

TextStyle _style(double size, int weight, {Color color = AppColors.black1}) =>
    TextStyle(fontFamily: AppFonts.iranSansVar, fontVariations: AppFonts.fontVariations(weight), fontSize: size, color: color, height: 1.7);

class _Filter extends StatelessWidget {
  const _Filter({required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? AppColors.inverse : AppColors.whiteSec,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: on ? AppColors.black1 : const ThemeColor(0xFFDADDE3, 0xFF2A3152), width: 1.2),
          ),
          child: NText(label, size: 12.5, weight: 900, color: on ? Colors.white : AppColors.black1, maxLines: 1),
        ),
      ),
    );
  }
}

class _Hit extends StatelessWidget {
  const _Hit({required this.hit, required this.onTap});

  final SearchHit hit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = hit.doc;
    final icon = switch (d.kind) {
      SearchKind.own => Icons.description_outlined,
      SearchKind.bought => Icons.menu_book_rounded,
      SearchKind.card => Icons.style_outlined,
    };
    final base = _style(14, 700);
    final s = hit.snippet;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.whiteSec,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: const ThemeColor(0xFFDADDE3, 0xFF2A3152))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(icon, size: 15, color: AppColors.gray),
                const SizedBox(width: 5),
                Expanded(child: NText(d.source, size: 11.5, weight: 800, color: AppColors.gray, maxLines: 1)),
              ]),
              const SizedBox(height: 3),
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: s.substring(0, hit.start)),
                  TextSpan(
                    text: s.substring(hit.start, hit.end),
                    style: base.copyWith(color: AppColors.primary, fontVariations: AppFonts.fontVariations(900), backgroundColor: const ThemeColor(0xFFFFE9DF, 0xFF3B2E39)),
                  ),
                  TextSpan(text: s.substring(hit.end)),
                ]),
                style: base,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.rtl,
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({required this.label, required this.text, required this.fill});

  final String label;
  final String text;
  final Color fill;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        NText(label, size: 11.5, weight: 900, color: AppColors.gray, maxLines: 1),
        const SizedBox(height: 2),
        NText(text, size: 15, weight: 800),
      ]),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(36, 60, 36, 0),
      child: Column(children: [
        Icon(icon, size: 40, color: const ThemeColor(0xFFB5B5BD, 0xFF5B6384)),
        const SizedBox(height: 10),
        NText(title, size: 16, weight: 900, align: TextAlign.center),
        const SizedBox(height: 4),
        NText(body, size: 12.5, weight: 600, color: AppColors.gray, align: TextAlign.center, height: 1.8),
      ]),
    );
  }
}

/// The search field at the top of «کوله‌پشتی»; tapping it opens the search.
class NotesSearchBar extends StatelessWidget {
  const NotesSearchBar({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'جستجو توی جزوه‌ها و کارت‌ها',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NotesSearchScreen())),
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: AppColors.whiteSec,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: const ThemeColor(0xFFE4E4EC, 0xFF2A3152), width: 1.5),
          ),
          child: const Row(children: [
            Icon(Icons.search_rounded, size: 22, color: AppColors.gray),
            SizedBox(width: 8),
            Expanded(child: NText('توی جزوه‌ها و کارت‌هات بگرد', size: 14, weight: 700, color: AppColors.gray, maxLines: 1)),
          ]),
        ),
      ),
    );
  }
}

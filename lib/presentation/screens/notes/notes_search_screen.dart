import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simo_learn/features/notes/backpack_search.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_search.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/card_rows.dart';
import 'package:simo_learn/presentation/screens/notes/deck_cards_screen.dart';
import 'package:simo_learn/presentation/screens/notes/deck_picker.dart';
import 'package:simo_learn/presentation/screens/notes/note_detail_screen.dart';
import 'package:simo_learn/presentation/screens/notes/note_reader_screen.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_note_screen.dart';
import 'package:simo_learn/presentation/screens/notes/review_screen.dart';
import 'package:simo_learn/presentation/widgets/re_button.dart';
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';

/// «توی جزوه‌ها و کارت‌هات بگرد»: one search over the backpack (see
/// notes_search.dart), names first and then the results by deck. What's kept
/// on the phone is searched at once; what's missing comes in meanwhile (see
/// [BackpackSearch]).
class NotesSearchScreen extends StatefulWidget {
  const NotesSearchScreen({super.key});

  @override
  State<NotesSearchScreen> createState() => _NotesSearchScreenState();
}

class _NotesSearchScreenState extends State<NotesSearchScreen> {
  final _field = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;

  final _backpack = BackpackSearch.instance;
  Timer? _more;
  List<SearchHit> _hits = const [];
  _Show _show = _Show.all;

  /// How many rows the groups that were opened further show.
  final _rows = <String, int>{};

  @override
  void initState() {
    super.initState();
    _backpack.addListener(_arrived);
    unawaited(_backpack.open());
  }

  @override
  void dispose() {
    _backpack.removeListener(_arrived);
    _backpack.close();
    _debounce?.cancel();
    _more?.cancel();
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _offline => NotesStore.instance.offline;

  /// More came in: searched again, but not for every piece of it.
  void _arrived() {
    if (_more?.isActive ?? false) return;
    _more = Timer(const Duration(milliseconds: 150), _run);
  }

  void _typed(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 80), () {
      _rows.clear();
      _run();
    });
    setState(() {});
  }

  void _run() {
    if (!mounted) return;
    final q = _field.text;
    setState(() => _hits = _backpack.index.search(q));
    if (q.trim().length >= 2) unawaited(_backpack.wantTexts());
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
      case SearchKind.deck:
        await nav.push(MaterialPageRoute<void>(builder: (_) => DeckCardsScreen(deck: d.deck!)));
        await _backpack.refreshCards();
      case SearchKind.card:
        await _openCard(d.card!);
    }
  }

  Future<void> _openCard(ReviewItem c) async {
    final action = await showCardSheet(context, c, canOpenLesson: !c.free && c.noteId.isNotEmpty);
    if (!mounted) return;
    switch (action) {
      case CardSheetAction.lesson:
        await _openBought(c.noteId, c.sectionKey);
      case CardSheetAction.move:
        if (await moveCards(context, [c], onUndone: _backpack.refreshCards) != null) await _backpack.refreshCards();
      case null:
    }
  }

  Future<void> _review(List<ReviewItem> cards) async {
    if (_offline) {
      showReToast(context, 'مرور به اینترنت نیاز دارد؛ وقتی وصل شد، بزنید.', ReToastType.info);
      return;
    }
    // As they are after today's answers, so nothing is graded twice.
    final now = [for (final c in cards) NotesRepository.cardNow(c)];
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ReviewScreen(cards: now)));
    await _backpack.refreshCards();
  }

  Future<void> _openBought(String noteId, String? sectionKey) async {
    final nav = Navigator.of(context);
    final repo = NotesStore.instance.repository;
    if (sectionKey != null && repo != null) {
      if (_offline) {
        showReToast(context, 'خواندن جزوه به اینترنت نیاز دارد.', ReToastType.info);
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

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final q = _field.text.trim();
    final counts = {for (final f in _Show.values) f: _hits.where(f.has).length};
    final shown = _hits.where(_show.has).toList();
    final found = [
      for (final h in shown)
        if (h.doc.card case final c?) c
    ];
    final cards = found.length > _reviewAtMost ? found.sublist(0, _reviewAtMost) : found;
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
                  child: SearchPill(controller: _field, focusNode: _focus, hint: 'جست‌وجو در جزوه‌ها و کارت‌ها', autofocus: true, onChanged: _typed, onSubmitted: _run),
                ),
              ]),
            ),
            if (q.length >= 2 && _hits.isNotEmpty)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  for (final f in _Show.values)
                    if (f == _Show.all || counts[f]! > 0) ...[
                      if (f != _Show.all) const SizedBox(width: 6),
                      _Filter(label: '${f.label} ${faNum(counts[f]!)}', on: _show == f, onTap: () => setState(() => _show = _show == f ? _Show.all : f)),
                    ],
                ]),
              ),
            if (_backpack.busy)
              const Padding(padding: EdgeInsets.only(top: 8), child: Center(child: ReDotsLoader(color: AppColors.gray, dotRadius: 3.5))),
            Expanded(child: _results(q, shown)),
            if (q.length >= 2 && cards.isNotEmpty)
              Padding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, 12 + MediaQuery.paddingOf(context).bottom),
                child: ReButton(text: found.length > cards.length ? 'مرور ${faNum(cards.length)} کارت اول' : 'مرور همین ${faNum(cards.length)} کارت', onPressed: () => _review(cards)),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _results(String q, List<SearchHit> shown) {
    if (q.length < 2) {
      return _Note(
        icon: Icons.search_rounded,
        title: q.isEmpty ? 'دنبال چه می‌گردید؟' : 'یک حرف دیگر هم بنویسید',
        body: _offline
            ? 'بدون اینترنت فقط چیزهایی پیدا می‌شود که قبلاً روی گوشی شما باز شده است.'
            : 'جزوه‌های خودتان، جزوه‌هایی که خریده‌اید (نام درس‌ها) و همهٔ فلش‌کارت‌های جعبه.',
      );
    }
    if (shown.isEmpty) {
      if (_backpack.busy) return const SizedBox.shrink();
      return const _Note(icon: Icons.search_off_rounded, title: 'چیزی پیدا نشد', body: 'کلمهٔ کوتاه‌تری بنویسید یا آن را جور دیگری بنویسید.');
    }
    // Names on top, then the deck or the notes of the best hit.
    final groups = <String, List<SearchHit>>{};
    for (final h in shown) {
      final c = h.doc.card;
      groups.putIfAbsent(h.doc.title ? _titles : c == null ? '' : (c.free ? 'free:${c.subject.trim()}' : c.noteId), () => []).add(h);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        for (final e in groups.entries) ..._group(e.key, e.value, q, alone: groups.length == 1),
      ],
    );
  }

  static const _titles = 'titles';
  static const _reviewAtMost = 300;

  /// Rows a group starts with, and how many each «دیگه» adds.
  static const _few = 3, _step = 20;

  List<Widget> _group(String key, List<SearchHit> hits, String q, {required bool alone}) {
    final first = hits.first.doc.card;
    final titles = key == _titles;
    var rows = _rows[key] ?? (alone ? _step : (titles ? _few + 2 : _few));
    if (hits.length <= rows + 1) rows = hits.length;
    final rest = hits.length - rows;
    final (heading, unit) = switch (first) {
      _ when titles => ('اسم‌ها', 'مورد'),
      null => ('داخل جزوه‌ها', 'جا'),
      final c => (cardDeckName(c).isEmpty ? 'فلش‌کارت' : cardDeckName(c), 'کارت'),
    };
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 14, 6, 8),
        child: Row(children: [
          Expanded(
            child: NText(heading, size: 13, weight: 900, color: AppColors.gray, maxLines: 1),
          ),
          NText('${faNum(hits.length)} $unit', size: 12, weight: 700, color: AppColors.gray, maxLines: 1),
        ]),
      ),
      RowsCard(children: [
        for (final h in hits.take(rows))
          if (h.doc.card case final c?) CardRow(card: c, query: q, onTap: () => _open(h)) else _Hit(hit: h, onTap: () => _open(h)),
        if (rest > 0)
          Semantics(
            button: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _rows[key] = rows + _step),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: NText('${faNum(rest)} ${unit == 'جا' ? 'جای' : unit} دیگر', size: 12.5, weight: 900, align: TextAlign.center, maxLines: 1),
              ),
            ),
          ),
      ]),
    ];
  }
}

/// The chips over the results.
enum _Show {
  all('همه'),
  mine('کارت‌های خودم'),
  bought('خریدهای من'),
  notes('جزوه‌ها');

  const _Show(this.label);
  final String label;

  bool has(SearchHit h) => switch (this) {
        all => true,
        mine => h.doc.card?.free ?? h.doc.deck?.free ?? false,
        bought => !(h.doc.card?.free ?? h.doc.deck?.free ?? true),
        notes => h.doc.card == null && h.doc.deck == null,
      };
}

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
            border: Border.all(color: on ? AppColors.inverse : const ThemeColor(0xFFDADDE3, 0xFF2A3152), width: 1.2),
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
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(
                  switch (d.kind) { SearchKind.own => Icons.description_outlined, SearchKind.bought => Icons.menu_book_rounded, _ => Icons.style_outlined },
                  size: 15, color: AppColors.gray),
              const SizedBox(width: 5),
              Expanded(child: NText(d.deck == null ? d.source : '${d.source}، ${faNum(d.deck!.total)} کارت', size: 11.5, weight: 800, color: AppColors.gray, maxLines: 1)),
            ]),
            const SizedBox(height: 3),
            MarkedSpans(hit.snippet, marks: hit.marks, size: 14, weight: 700, maxLines: 3),
          ]),
        ),
      ),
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
      label: 'جست‌وجو در جزوه‌ها و کارت‌ها',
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
            Expanded(child: NText('جست‌وجو در جزوه‌ها و کارت‌ها', size: 14, weight: 700, color: AppColors.gray, maxLines: 1)),
          ]),
        ),
      ),
    );
  }
}

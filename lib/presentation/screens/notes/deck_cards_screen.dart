import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_search.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/card_rows.dart';
import 'package:simo_learn/presentation/screens/notes/deck_picker.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/widgets/re_button.dart';
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/utils/_utils.dart';

/// Every card of one deck, to look through without reviewing. In a deck of
/// the student's own cards a long press starts a selection, and the picked
/// cards move to another deck together.
class DeckCardsScreen extends StatefulWidget {
  const DeckCardsScreen({super.key, required this.deck});
  final ReviewBoxNote deck;

  @override
  State<DeckCardsScreen> createState() => _DeckCardsScreenState();
}

class _DeckCardsScreenState extends State<DeckCardsScreen> {
  final _search = TextEditingController();
  List<ReviewItem>? _cards;
  bool _failed = false;

  /// Null until a long press starts the selection.
  Set<String>? _picked;

  @override
  void initState() {
    super.initState();
    final kept = NotesRepository.cachedCards();
    if (kept != null) _cards = _mine(kept);
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool get _own => widget.deck.free;

  List<ReviewItem> _mine(List<ReviewItem> all) => [
        for (final c in all)
          if (_own ? c.free && c.subject.trim() == widget.deck.subject.trim() : c.noteId == widget.deck.noteId) c
      ];

  Future<void> _load() async {
    final repo = NotesStore.instance.repository;
    if (repo == null) return;
    if (_failed) setState(() => _failed = false);
    // The student's own cards change only here, and what's kept follows; a
    // note's cards also change with its note.
    if (_own && _cards != null && NotesRepository.cardsFresh()) return setState(() => _cards = _mine(NotesRepository.cachedCards()!));
    try {
      final all = await repo.reviewCards(noteId: widget.deck.noteId);
      if (mounted) setState(() => _cards = _mine(all));
    } catch (_) {
      if (mounted && _cards == null) setState(() => _failed = true);
    }
  }

  void _toggle(ReviewItem c) => setState(() {
        final p = {...?_picked};
        if (!p.remove(c.id)) p.add(c.id);
        _picked = p.isEmpty ? null : p;
      });

  Future<void> _move(List<ReviewItem> cards) async {
    final to = await moveCards(context, cards, onUndone: () {
      if (mounted) _load();
    });
    if (to == null || !mounted) return;
    final gone = {for (final c in cards) c.id};
    setState(() {
      _picked = null;
      _cards = [
        for (final c in _cards!)
          if (!gone.contains(c.id)) c
      ];
    });
  }

  Future<void> _open(ReviewItem c) async {
    final action = await showCardSheet(context, c, canOpenLesson: false);
    if (action == CardSheetAction.move && mounted) await _move([c]);
  }

  @override
  Widget build(BuildContext context) {
    final cards = _cards;
    final picked = _picked;
    final q = _search.text.trim();
    final shown = cards == null || q.isEmpty
        ? cards
        : [
            for (final c in cards)
              if (searchMatch(cardText(c), q) != null) c
          ];
    return PopScope(
      canPop: picked == null,
      onPopInvokedWithResult: (done, _) {
        if (!done) setState(() => _picked = null);
      },
      child: NotesPage(
        bottom: picked == null
            ? null
            : Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: ReButton(text: 'بردن به دستهٔ دیگر', onPressed: () => _move([for (final c in cards!) if (picked.contains(c.id)) c])),
              ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (picked == null)
            NotesTopBar(title: widget.deck.displayTitle, subtitle: cards == null ? null : '${faNum(cards.length)} کارت')
          else
            NotesTopBar(
              title: '${faNum(picked.length)} کارت انتخاب شد',
              subtitle: 'از دستهٔ «${widget.deck.displayTitle}»',
              close: true,
              trailing: TextButton(
                onPressed: () => setState(() => _picked = {for (final c in shown!) c.id}),
                child: const NText('همه', size: 14, weight: 900, maxLines: 1),
              ),
            ),
          if (cards != null && cards.length > 5)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
              child: SearchPill(controller: _search, hint: 'جست‌وجو در این دسته', accent: const ThemeColor(0xFFE4E4EC, 0xFF2A3152), onChanged: (_) => setState(() {})),
            ),
          Expanded(
            child: _failed
                ? NMessage(title: 'کارت‌ها باز نشدند', body: 'اینترنت خود را بررسی کنید.', action: 'دوباره امتحان کنید', onAction: _load)
                : shown == null
                    ? const Center(child: ReDotsLoader(color: AppColors.black1))
                    : shown.isEmpty
                        ? NMessage(
                            title: q.isEmpty ? 'این دسته خالیه' : 'چیزی پیدا نشد',
                            body: q.isEmpty ? 'کارتی این‌جا نمانده.' : 'کلمهٔ دیگری را امتحان کنید.',
                            icon: Icons.style_outlined,
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                            itemCount: shown.length + 1,
                            itemBuilder: (_, i) {
                              if (i == 0) {
                                return _own && picked == null && shown.length > 1
                                    ? const Padding(
                                        padding: EdgeInsets.fromLTRB(6, 0, 6, 8),
                                        child: NText('برای جابه‌جا کردن، روی کارت نگه دار', size: 12, weight: 700, color: AppColors.gray, maxLines: 1),
                                      )
                                    : const SizedBox.shrink();
                              }
                              final c = shown[i - 1];
                              return Padding(
                                key: ValueKey(c.id),
                                padding: const EdgeInsets.only(bottom: 10),
                                child: RowsCard(children: [
                                  CardRow(
                                    card: c,
                                    query: q,
                                    picked: picked?.contains(c.id),
                                    onTap: () => picked == null ? _open(c) : _toggle(c),
                                    onLongPress: !_own
                                        ? null
                                        : () {
                                            HapticFeedback.mediumImpact();
                                            _toggle(c);
                                          },
                                  ),
                                ]),
                              );
                            },
                          ),
          ),
        ]),
      ),
    );
  }
}

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:simo_learn/features/notes/card_limits.dart';
import 'package:simo_learn/features/notes/deck_suggest.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_card_formats.dart' show wordsOf;
import 'package:simo_learn/presentation/screens/notes/card_limit_sheet.dart';
import 'package:simo_learn/presentation/screens/notes/card_sheet_parts.dart';
import 'package:simo_learn/presentation/screens/notes/deck_picker.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/box_draw_screen.dart';
import 'package:simo_learn/presentation/screens/notes/own/formula_sheet.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_sheets.dart';
import 'package:simo_learn/presentation/widgets/math_text.dart';
import 'package:simo_learn/presentation/screens/premium/index.dart' show openPremium;
import 'package:simo_learn/presentation/widgets/net_image.dart';
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';

// «کارت تازه»: a flashcard the student writes without a note. It goes
// straight into the Leitner box, under its category (دسته) name.

/// «+ کارت», beside «دسته‌ها» and on the box page.
class NewCardButton extends StatelessWidget {
  const NewCardButton({super.key, required this.onTap, this.light = false});
  final VoidCallback onTap;

  /// White with a thin edge and «کارت تازه»: the quiet one in the
  /// flashcards tab, where «شروع مرور» is the main action.
  final bool light;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'کارت تازه',
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 13),
            decoration: light
                ? BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(100), border: Border.all(color: const ThemeColor(0xFFE2E2E8, 0xFF2A3152), width: 1.5))
                : BoxDecoration(color: AppColors.inverse, borderRadius: BorderRadius.circular(100)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.add_rounded, size: 18, color: light ? AppColors.black1 : Colors.white),
              const SizedBox(width: 4),
              NText(light ? 'کارت تازه' : 'کارت', size: 13, weight: 900, color: light ? AppColors.black1 : Colors.white, maxLines: 1),
            ]),
          ),
        ),
      );
}

/// Opens the sheet; returns how many cards were made.
Future<int> showFreeCardSheet(BuildContext context) async {
  final made = await showModalBottomSheet<int>(
    context: context,
    backgroundColor: AppColors.white,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
    builder: (context) => Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom), child: const FreeCardSheet()),
    ),
  );
  if ((made ?? 0) > 0) NotesStore.instance.changed();
  return made ?? 0;
}

enum FreeCardKind {
  question('سؤال و جواب', Icons.help_outline_rounded, 'basic'),
  blank('جای خالی', Icons.space_bar_rounded, 'cloze'),
  picture('روی عکس', Icons.image_outlined, 'occlusion');

  const FreeCardKind(this.label, this.icon, this.serverKind);
  final String label;
  final IconData icon;

  /// The server's name for the kind (limits, card content).
  final String serverKind;
}

/// The words of [text] in order (split on spaces; a $…$ formula is one word).
List<String> sentenceWords(String text) => [for (final w in wordsOf(text.trim())) w.word];

/// The picked words as blanks: neighbours join into one, (first, last).
List<(int, int)> blankGroups(Set<int> picked) {
  final out = <(int, int)>[];
  for (final i in [...picked]..sort()) {
    if (out.isNotEmpty && out.last.$2 == i - 1) {
      out.last = (out.last.$1, i);
    } else {
      out.add((i, i));
    }
  }
  return out;
}

/// The sentence with [blanks] hidden; the rest is the text around them.
List<ReviewClozePart> clozeParts(List<String> words, List<(int, int)> blanks) {
  final segs = <(String, bool)>[];
  var i = 0;
  for (final (a, b) in blanks) {
    if (a > i) segs.add((words.sublist(i, a).join(' '), false));
    segs.add((words.sublist(a, b + 1).join(' '), true));
    i = b + 1;
  }
  if (i < words.length) segs.add((words.sublist(i).join(' '), false));
  return [
    for (final (k, (text, blank)) in segs.indexed)
      ReviewClozePart(text: blank ? text : '${k > 0 ? ' ' : ''}$text${k < segs.length - 1 ? ' ' : ''}', blank: blank),
  ];
}

/// The cards [picked] words make: one per blank (neighbours are one blank),
/// or [together] one card with every blank.
List<List<ReviewClozePart>> blankCards(List<String> words, Set<int> picked, {bool together = false}) {
  final groups = blankGroups(picked.where((i) => i < words.length).toSet());
  if (groups.isEmpty) return const [];
  if (together) return [clozeParts(words, groups)];
  return [
    for (final g in groups) clozeParts(words, [g])
  ];
}

class FreeCardSheet extends StatefulWidget {
  const FreeCardSheet({super.key});

  @override
  State<FreeCardSheet> createState() => _FreeCardSheetState();
}

class _FreeCardSheetState extends State<FreeCardSheet> {
  FreeCardKind _kind = FreeCardKind.question;
  // Kit controllers: they keep $…$ formulas out of sight in the field.
  final _front = KitTextController();
  final _back = KitTextController();
  final _sentence = KitTextController();
  final _pictureQuestion = KitTextController();
  final _frontFocus = FocusNode();
  Set<int> _picked = {};
  ({String key, String url})? _picture;
  List<ReviewMask> _masks = const [];

  /// «همه در یک کارت» (blanks and pictures): one card asking every blank or
  /// place; else one card each. Kept across «بساز و بعدی».
  bool _together = false;
  bool _uploading = false;
  bool _flipped = false;

  /// Which of several cards the preview shows.
  int _previewAt = 0;
  bool _saving = false;

  /// The deck's name: a deck is only that, there is no subject to choose.
  String? _subject;
  List<DeckChoice> _decks = const [];

  /// The student chose the deck here; until then the last one stands.
  bool _chosen = false;

  /// Guesses the deck from the cards already in the box.
  DeckGuess? _guess;

  /// Free cards made and allowed, by server kind; empty = no limits (or not
  /// loaded yet: the server still refuses past the limit).
  Map<String, FreeCardLimit> _limits = const {};

  /// Cards made while the sheet is open; the last batch can be taken back.
  int _made = 0;
  List<String> _lastBatch = const [];
  FreeCardKind _lastKind = FreeCardKind.question;

  @override
  void initState() {
    super.initState();
    for (final c in [_front, _back, _sentence, _pictureQuestion]) {
      c.addListener(() => setState(() {}));
    }
    _loadSubjects();
    _loadLimits();
  }

  Future<void> _loadLimits() async {
    try {
      final limits = await NotesStore.instance.repository?.freeCardLimits();
      if (mounted && limits != null) setState(() => _limits = limits);
    } catch (_) {
      // The server checks anyway.
    }
  }

  void _countMade(FreeCardKind kind, int n) {
    final l = _limits[kind.serverKind];
    if (l != null) _limits = {..._limits, kind.serverKind: l.plus(n)};
  }

  Future<void> _showLimit({int wanted = 1}) => showCardLimitSheet(context, kind: _kind, limits: _limits, wanted: wanted);

  Future<void> _loadSubjects() async {
    final repo = NotesStore.instance.repository;
    final recent = await RecentDecks.load();
    if (!mounted) return;
    void show(List<String> extra) => setState(() {
          _decks = deckChoices(NotesStore.instance.box.notes, recent: recent, extra: extra);
          _subject ??= recent.isEmpty ? null : recent.first;
        });
    show(const []);
    unawaited(_loadGuess());
    try {
      final extra = await repo?.subjects() ?? const <String>[];
      if (mounted) show(extra);
    } catch (_) {
      // Only the student's own decks, then.
    }
  }

  Future<void> _loadGuess() async {
    try {
      final cards = NotesRepository.cachedCards() ?? await NotesStore.instance.repository?.reviewCards();
      if (cards != null && mounted) setState(() => _guess = DeckGuess(cards));
    } catch (_) {
      // No suggestion, then.
    }
  }

  void _setDeck(String? name) => setState(() {
        _subject = name;
        _chosen = true;
        if (name != null && !_decks.any((d) => d.name == name)) _decks = [DeckChoice(name: name), ..._decks];
      });

  Future<void> _pickDeck() async {
    final name = await showDeckPicker(context, decks: _decks, selected: _subject);
    if (name != null && mounted) _setDeck(name);
  }

  /// What the card says so far, for the suggestion.
  String get _said => switch (_kind) {
        FreeCardKind.question => '${_front.text} ${_back.text}',
        FreeCardKind.blank => _sentence.text,
        FreeCardKind.picture => [_pictureQuestion.text, for (final m in _masks) m.label ?? ''].join(' '),
      };

  /// The deck this card seems to belong to, unless the student has chosen.
  ({String deck, int alike})? get _suggested {
    if (_chosen) return null;
    final g = _guess?.of(_said);
    return g == null || g.deck == _subject ? null : g;
  }

  /// «تو کدوم دسته؟»: the field, a deck that fits the card, and the decks
  /// used last.
  List<Widget> _deckChoice() {
    final suggested = _suggested;
    final chips = _decks.take(5).toList();
    // The chosen one always shows.
    if (_subject != null && !chips.any((d) => d.name == _subject)) chips.insert(0, DeckChoice(name: _subject!));
    return [
      const Padding(padding: EdgeInsets.fromLTRB(6, 0, 6, 8), child: NText('در کدام دسته؟', size: 12.5, weight: 800, color: AppColors.gray, maxLines: 1)),
      Semantics(
        button: true,
        label: 'انتخاب دسته',
        excludeSemantics: true,
        child: GestureDetector(
          key: const ValueKey('deck-field'),
          onTap: _pickDeck,
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(18), border: Border.all(color: const ThemeColor(0xFFDADDE3, 0xFF2A3152), width: 1.3)),
            child: const Row(children: [
              Icon(Icons.search_rounded, size: 20, color: AppColors.gray),
              SizedBox(width: 8),
              Expanded(child: NText('نام دسته را بنویسید', size: 14, weight: 600, color: AppColors.gray, maxLines: 1)),
            ]),
          ),
        ),
      ),
      if (suggested != null) ...[
        const SizedBox(height: 8),
        DeckSuggestion(
          name: suggested.deck,
          sub: '${faNum(suggested.alike)} کارت شبیه این داره',
          onTap: () => _setDeck(suggested.deck),
        ),
      ],
      if (chips.isNotEmpty) ...[
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final d in chips) _SubjectChip(label: d.name, on: _subject == d.name, onTap: () => _setDeck(_subject == d.name ? null : d.name)),
        ]),
      ],
    ];
  }

  @override
  void dispose() {
    for (final c in [_front, _back, _sentence, _pictureQuestion]) {
      c.dispose();
    }
    _frontFocus.dispose();
    super.dispose();
  }

  // ---------------- what the form holds

  List<String> get _words => sentenceWords(_sentence.text);

  List<CardDraft> get _drafts {
    final subject = _subject;
    switch (_kind) {
      case FreeCardKind.question:
        final f = _front.text.trim(), b = _back.text.trim();
        return f.isEmpty || b.isEmpty ? const [] : [CardDraft.basic(front: f, back: b, subject: subject)];
      case FreeCardKind.blank:
        final words = _words;
        final picked = _picked.where((i) => i < words.length).toSet();
        return [for (final parts in blankCards(words, picked, together: _together)) CardDraft.cloze(cloze: parts, subject: subject)];
      case FreeCardKind.picture:
        final p = _picture;
        if (p == null || _masks.isEmpty) return const [];
        final q = _pictureQuestion.text.trim();
        return [
          for (final card in occlusionCards(_masks, together: _together))
            CardDraft.occlusion(image: p.key, masks: card, front: q.isEmpty ? null : q, subject: subject),
        ];
    }
  }

  bool get _empty => switch (_kind) {
        FreeCardKind.question => _front.text.trim().isEmpty && _back.text.trim().isEmpty,
        FreeCardKind.blank => _sentence.text.trim().isEmpty,
        FreeCardKind.picture => _picture == null,
      };

  /// What's still missing, said plainly; null when the card is ready.
  String? get _missing => switch (_kind) {
        FreeCardKind.question => _front.text.trim().isEmpty
            ? 'سؤال را بنویسید'
            : _back.text.trim().isEmpty
                ? 'جواب را بنویسید'
                : null,
        FreeCardKind.blank => _sentence.text.trim().isEmpty
            ? 'یک جمله بنویسید'
            : _picked.isEmpty
                ? 'روی کلمه‌ای که باید جای خالی شود بزنید'
                : null,
        FreeCardKind.picture => _picture == null
            ? 'یک عکس بگذارید'
            : _masks.isEmpty
                ? 'جاهایی از عکس را که باید یادتان بماند بپوشانید'
                : null,
      };

  void _clear() {
    _front.clear();
    _back.clear();
    _sentence.clear();
    _pictureQuestion.clear();
    _picked = {};
    _picture = null;
    _masks = const [];
    _flipped = false;
    _previewAt = 0;
  }

  // ---------------- actions

  Future<bool> _save() async {
    final repo = NotesStore.instance.repository;
    final drafts = _drafts;
    if (repo == null || drafts.isEmpty || _saving) return false;
    final kind = _kind;
    final left = _limits[kind.serverKind]?.left;
    if (left != null && drafts.length > left) {
      await _showLimit(wanted: drafts.length);
      return false;
    }
    setState(() => _saving = true);
    final ids = <String>[];
    try {
      for (final d in drafts) {
        ids.add((await repo.createFreeCard(d)).id);
      }
      if (_subject != null) await RecentDecks.used(_subject!);
      if (!mounted) return true;
      setState(() {
        _made += ids.length;
        _lastBatch = ids;
        _lastKind = kind;
        _countMade(kind, ids.length);
        _clear();
      });
      return true;
    } catch (e) {
      // Cards made before the error stay; say how far it got.
      if (ids.isNotEmpty && mounted) {
        setState(() {
          _made += ids.length;
          _lastBatch = ids;
          _lastKind = kind;
          _countMade(kind, ids.length);
        });
      }
      if (isFreeCardLimitError(e)) {
        // The phone's count was behind: take the server's and show the lock
        // (the button stops spinning first).
        if (mounted) setState(() => _saving = false);
        await _loadLimits();
        if (mounted) await _showLimit(wanted: drafts.length - ids.length);
        return false;
      }
      if (mounted) showReToast(context, errorText(e, 'کارت ساخته نشد. دوباره امتحان کنید.'), ReToastType.error);
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveAndNext() async {
    if (await _save() && mounted && _kind == FreeCardKind.question) _frontFocus.requestFocus();
  }

  Future<void> _saveAndClose() async {
    if (_empty && _made > 0) {
      Navigator.of(context).pop(_made);
      return;
    }
    if (await _save() && mounted) Navigator.of(context).pop(_made);
  }

  Future<void> _undo() async {
    final repo = NotesStore.instance.repository;
    final ids = _lastBatch;
    if (repo == null || ids.isEmpty) return;
    setState(() => _lastBatch = const []);
    try {
      await repo.deleteReviewCards(ids);
      if (mounted) {
        setState(() {
          _made -= ids.length;
          _countMade(_lastKind, -ids.length);
        });
      }
    } catch (e) {
      if (mounted) showReToast(context, errorText(e, 'برنگشت. دوباره امتحان کنید.'), ReToastType.error);
    }
  }

  Future<void> _pickPicture() async {
    final own = NotesStore.instance.own;
    if (own == null) return;
    // No free picture card left: say so before the upload, not after.
    if (_limits[FreeCardKind.picture.serverKind]?.left == 0) {
      await _showLimit();
      return;
    }
    final source = await showImageSourceSheet(context);
    if (source == null) return;
    final file = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 85);
    if (file == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      final up = await own.uploadImage(await file.readAsBytes());
      if (!mounted) return;
      setState(() {
        _picture = up;
        _masks = const [];
      });
      await _drawMasks();
    } catch (e) {
      if (mounted) showReToast(context, '$e', ReToastType.error);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _drawMasks() async {
    final p = _picture;
    if (p == null) return;
    final drawn = await Navigator.of(context).push<BoxDrawResult>(
      MaterialPageRoute(builder: (_) => BoxDrawScreen(imageUrl: p.url, initial: _masks, askMode: true, together: _together)),
    );
    if (drawn != null && mounted) {
      setState(() {
        _masks = drawn.masks;
        _together = drawn.together;
        _flipped = false;
        _previewAt = 0;
      });
    }
  }

  // ---------------- build

  @override
  Widget build(BuildContext context) {
    final drafts = _drafts;
    final ready = drafts.isNotEmpty;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(9)))),
        const SizedBox(height: 12),
        Row(children: [
          const Expanded(child: NText('کارت تازه', size: 19, weight: 1000, maxLines: 1)),
          Semantics(
            button: true,
            label: 'بستن',
            excludeSemantics: true,
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(_made),
              child: Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(color: AppColors.gray1, shape: BoxShape.circle),
                child: const Icon(Icons.close_rounded, size: 20, color: AppColors.black1),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 14),
        if (_made > 0) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: kRightSoft, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              const Icon(Icons.check_circle_rounded, size: 20, color: kRightInk),
              const SizedBox(width: 8),
              Expanded(child: NText('${faNum(_made)} کارت ساختید و به جعبه رفت', size: 13, weight: 800, color: kRightInk, maxLines: 1)),
              if (_lastBatch.isNotEmpty) GestureDetector(onTap: _undo, child: const NText('برگرداندن', size: 12.5, weight: 900, color: kRightInk, maxLines: 1)),
            ]),
          ),
          const SizedBox(height: 12),
        ],
        _KindBar(
          kind: _kind,
          onChanged: (k) => setState(() {
            _kind = k;
            _flipped = false;
          }),
        ),
        if (CardsLeftHint.shows(_limits[_kind.serverKind])) ...[
          const SizedBox(height: 10),
          CardsLeftHint(kind: _kind, limit: _limits[_kind.serverKind], onPremium: () => openPremium(context, source: 'cards')),
        ],
        const SizedBox(height: 14),
        ...switch (_kind) {
          FreeCardKind.question => _question(),
          FreeCardKind.blank => _blank(),
          FreeCardKind.picture => _pictureForm(),
        },
        const SizedBox(height: 14),
        _preview(drafts),
        if (_kind != FreeCardKind.question && _parts > 1) ...[
          const SizedBox(height: 10),
          TogetherSwitch(
            on: _together,
            count: _parts,
            what: _kind == FreeCardKind.blank ? 'جای خالی' : 'برچسب',
            onChanged: (v) => setState(() {
              _together = v;
              _previewAt = 0;
              _flipped = false;
            }),
          ),
        ],
        const SizedBox(height: 16),
        ..._deckChoice(),
        const SizedBox(height: 18),
        if (!ready && !(_empty && _made > 0) && _missing != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: NText(_missing!, size: 12, weight: 700, color: AppColors.gray, align: TextAlign.center, maxLines: 1),
          ),
        Row(children: [
          _Button(
            label: 'ساختن و بعدی',
            icon: Icons.add_rounded,
            filled: false,
            onTap: ready && !_saving ? _saveAndNext : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _Button(
              label: _empty && _made > 0
                  ? 'تمام'
                  : drafts.length > 1
                      ? '${faNum(drafts.length)} کارت را به جعبه ببرید'
                      : 'به جعبه ببرید',
              filled: true,
              busy: _saving,
              onTap: (ready || (_empty && _made > 0)) && !_saving ? _saveAndClose : null,
            ),
          ),
        ]),
      ]),
    );
  }

  List<Widget> _question() => [
        _Field(label: 'روی کارت: سؤال', controller: _front, focusNode: _frontFocus, hint: 'مثلاً یکای شتاب در SI چیست؟'),
        const SizedBox(height: 10),
        _Field(label: 'پشت: جواب', controller: _back, hint: 'جوابش'),
      ];

  List<Widget> _blank() {
    final words = _words;
    final groups = blankGroups(_picked.where((i) => i < words.length).toSet());
    final groupOf = <int, int>{
      for (final (g, (a, b)) in groups.indexed)
        for (var j = a; j <= b; j++) j: g,
    };
    final numbered = groups.length > 1 && !_together;
    return [
      _Field(label: 'جمله را بنویسید', controller: _sentence, hint: 'مثلاً میتوکندری انرژی یاخته را تأمین می‌کند.', lines: 2),
      if (words.isNotEmpty) ...[
        const SizedBox(height: 12),
        const Padding(
          padding: EdgeInsets.fromLTRB(6, 0, 6, 8),
          child: NText('روی کلمه‌ای که باید جای خالی شود بزنید', size: 12.5, weight: 800, color: AppColors.gray, maxLines: 1),
        ),
        Wrap(spacing: 6, runSpacing: 10, children: [
          for (var i = 0; i < words.length; i++)
            if (groupOf[i] == null)
              CardWord(text: words[i], picked: false, onTap: () => toggle(i))
            else if (groups[groupOf[i]!].$1 == i)
              CardWordGroup(
                words: [for (var j = i; j <= groups[groupOf[i]!].$2; j++) words[j]],
                number: numbered ? groupOf[i]! + 1 : null,
                onTap: (k) => toggle(i + k),
              ),
        ]),
        if (groups.length == 1)
          SheetHint(
            groups.single.$1 == groups.single.$2 ? 'از دو جای خالی به بعد: یک کارت یا چند کارت' : 'کلمه‌های کنار هم با هم یک جای خالی می‌شوند',
            icon: groups.single.$1 == groups.single.$2 ? Icons.info_outline_rounded : Icons.link_rounded,
          ),
      ],
    ];
  }

  void toggle(int i) => setState(() {
        _picked = {..._picked};
        if (!_picked.remove(i)) _picked.add(i);
        _previewAt = 0;
      });

  /// How many blanks or places the current kind has (for the switch).
  int get _parts => switch (_kind) {
        FreeCardKind.question => 0,
        FreeCardKind.blank => blankGroups(_picked.where((i) => i < _words.length).toSet()).length,
        FreeCardKind.picture => _picture == null ? 0 : _masks.length,
      };

  List<Widget> _pictureForm() {
    final p = _picture;
    if (p == null) {
      return [
        GestureDetector(
          onTap: _uploading ? null : _pickPicture,
          child: Container(
            height: 120,
            decoration: BoxDecoration(
                color: AppColors.whiteSec, borderRadius: BorderRadius.circular(22), border: Border.all(color: const ThemeColor(0xFFDADDE3, 0xFF2A3152), width: 1.3)),
            child: Center(
              child: _uploading
                  ? const ReDotsLoader(color: AppColors.black1)
                  : const Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.add_photo_alternate_outlined, size: 30, color: AppColors.black1),
                      SizedBox(height: 6),
                      NText('یک عکس بگذارید', size: 14, weight: 900, maxLines: 1),
                      NText('از گالری یا دوربین؛ بعد جاهای مهمش را می‌پوشانید', size: 12, weight: 600, color: AppColors.gray, maxLines: 1),
                    ]),
            ),
          ),
        ),
      ];
    }
    final n = _masks.length;
    return [
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            NText(n == 0 ? 'هنوز جایی پوشیده نشده' : '${faNum(n)} جا پوشیده‌ست', size: 14, weight: 900, maxLines: 1),
            NText(
              n == 0
                  ? 'روی جاهایی که باید یادتان بماند برچسب بچسبانید'
                  : _together
                      ? 'همه در یک کارت'
                      : 'هر برچسب یک کارت جدا: ${faNum(n)} کارت',
              size: 11.5,
              weight: 600,
              color: AppColors.gray,
              maxLines: 1,
            ),
            const SizedBox(height: 4),
            Row(children: [
              _Link(label: n == 0 ? 'پوشاندن' : 'ویرایش جاها', onTap: _drawMasks),
              const SizedBox(width: 14),
              _Link(label: 'عکس دیگر', gray: true, onTap: _uploading ? null : _pickPicture),
            ]),
          ]),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: _drawMasks,
          child: Container(
            width: 110,
            height: 82,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(12)),
            child: MaskedPicture(url: p.url, masks: _masks, open: false, numbered: true),
          ),
        ),
      ]),
      const SizedBox(height: 8),
      _Field(label: 'سؤال (دلخواه)', controller: _pictureQuestion, hint: 'مثلاً اسم این بخش‌ها چیست؟'),
    ];
  }

  static final _clozeStyle =
      TextStyle(fontFamily: AppFonts.iranSansVar, fontVariations: AppFonts.fontVariations(800), fontSize: 16, color: AppColors.black1, height: 1.8);

  Widget _preview(List<CardDraft> drafts) {
    final Widget face;
    final at = drafts.isEmpty ? 0 : _previewAt.clamp(0, drafts.length - 1);
    final many = drafts.length > 1;
    var label = _flipped ? 'پشت' : 'رو';
    var hint = drafts.isEmpty;
    switch (_kind) {
      case FreeCardKind.question:
        final text = _flipped ? _back.text.trim() : _front.text.trim();
        face = NText(text.isEmpty ? (_flipped ? 'جواب' : 'سؤالی که می‌نویسید') : text,
            size: 17, weight: 900, align: TextAlign.center, maxLines: 5, color: text.isEmpty ? AppColors.gray : AppColors.black1);
        hint = text.isEmpty;
      case FreeCardKind.blank:
        if (drafts.isEmpty) {
          final s = _sentence.text.trim();
          face = NText(s.isEmpty ? 'جملهٔ شما این‌جا با جای خالی دیده می‌شود' : s,
              size: 16, weight: 800, align: TextAlign.center, maxLines: 4, color: AppColors.gray);
        } else {
          final parts = drafts[at].cloze;
          face = Text.rich(
            TextSpan(children: [
              for (final p in parts)
                p.blank
                    ? TextSpan(
                        // Right-to-left marks keep the numbered blank in its place beside Latin words.
                        text: _flipped ? ' ${p.text} ' : (many && !_together ? ' $rlm……${faNum(at + 1)}$rlm ' : ' …… '),
                        style: const TextStyle(backgroundColor: ThemeColor(0xFFFFE9DF, 0xFF3B2E39), color: AppColors.primary),
                      )
                    : TextSpan(children: mathSpans(p.text, _clozeStyle)),
            ]),
            textAlign: TextAlign.center,
            maxLines: 5,
            style: _clozeStyle,
          );
        }
      case FreeCardKind.picture:
        final p = _picture;
        face = p == null
            ? const NText('جاهایی از عکس که پوشیده می‌شوند', size: 15, weight: 800, align: TextAlign.center, color: AppColors.gray, maxLines: 2)
            : drafts.isEmpty
                ? MaskedPicture(url: p.url, masks: _masks, open: _flipped)
                : OcclusionPicture(picture: NetImage(p.url, fit: BoxFit.contain), masks: drafts[at].masks, open: _flipped, radius: 12);
    }
    if (many) label = 'کارت ${faNum(at + 1)} از ${faNum(drafts.length)}';
    void go(int d) => setState(() {
          _previewAt = (at + d).clamp(0, drafts.length - 1);
          _flipped = false;
        });
    return Semantics(
      button: true,
      label: 'برگرداندن کارت',
      child: GestureDetector(
        onTap: () => setState(() => _flipped = !_flipped),
        child: Opacity(
          opacity: hint ? 0.55 : 1,
          child: CardStack(
            behind: many ? math.min(drafts.length - 1, 2) : 0,
            height: _kind == FreeCardKind.picture && _picture != null ? 210 : 140,
            child: Container(
              height: _kind == FreeCardKind.picture && _picture != null ? 210 : 140,
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
              decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(22), border: Border.all(color: Kit.blue, width: 4)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Container(width: 22, height: 5, decoration: BoxDecoration(color: Kit.blueInk, borderRadius: BorderRadius.circular(9))),
                  const Spacer(),
                  if (many) CardPageArrow(icon: Icons.chevron_left_rounded, label: 'کارت قبلی', onTap: at > 0 ? () => go(-1) : null),
                  NText(label, size: many ? 12 : 11, weight: many ? 900 : 800, color: many ? AppColors.black1 : AppColors.gray, maxLines: 1),
                  if (many) CardPageArrow(icon: Icons.chevron_right_rounded, label: 'کارت بعدی', onTap: at < drafts.length - 1 ? () => go(1) : null),
                  const SizedBox(width: 4),
                  const Icon(Icons.flip_rounded, size: 15, color: AppColors.gray),
                ]),
                const SizedBox(height: 6),
                Expanded(child: Center(child: face)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _KindBar extends StatelessWidget {
  const _KindBar({required this.kind, required this.onChanged});
  final FreeCardKind kind;
  final ValueChanged<FreeCardKind> onChanged;

  @override
  Widget build(BuildContext context) => CardKindBar(
        items: [
          for (final k in FreeCardKind.values)
            (icon: k.icon, name: k.label, label: (Color c) => NText(k.label, size: 12.5, weight: 900, color: c, maxLines: 1)),
        ],
        index: kind.index,
        onChanged: (i) => onChanged(FreeCardKind.values[i]),
      );
}

/// A labelled box; «فرمول» beside the label writes a formula into it, and
/// the formulas in it show typeset under it (a tap opens one again).
class _Field extends StatelessWidget {
  const _Field({required this.label, required this.controller, this.hint = '', this.lines = 1, this.focusNode});
  final String label;
  final KitTextController controller;
  final String hint;
  final int lines;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c, double w) => OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: c, width: w));
    final style = TextStyle(fontFamily: AppFonts.iranSansVar, fontVariations: AppFonts.fontVariations(700), fontSize: 14, color: AppColors.black1, height: 1.7);
    final math = MathText.hasMath(controller.text);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(6, 0, 0, 6),
        child: Row(children: [
          Expanded(child: NText(label, size: 12.5, weight: 800, color: AppColors.gray, maxLines: 1)),
          Semantics(
            button: true,
            label: 'فرمول، $label',
            excludeSemantics: true,
            child: GestureDetector(
              onTap: () => editFormulaIn(context, controller),
              child: Container(
                height: 28,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(100)),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.functions_rounded, size: 16, color: AppColors.black1),
                  SizedBox(width: 3),
                  NText('فرمول', size: 12, weight: 900, maxLines: 1),
                ]),
              ),
            ),
          ),
        ]),
      ),
      TextField(
        controller: controller,
        focusNode: focusNode,
        minLines: lines,
        maxLines: 4,
        maxLength: 2000,
        textDirection: TextDirection.rtl,
        style: style,
        cursorColor: AppColors.primary,
        decoration: InputDecoration(
          counterText: '',
          hintText: hint,
          hintStyle: style.copyWith(color: AppColors.gray, fontVariations: AppFonts.fontVariations(500)),
          filled: true,
          fillColor: AppColors.whiteSec,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          enabledBorder: border(const ThemeColor(0xFFDADDE3, 0xFF2A3152), 1.3),
          focusedBorder: border(AppColors.primary, 2),
        ),
      ),
      if (math) ...[
        const SizedBox(height: 6),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => editFormulaIn(context, controller, preferFirst: true),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: Kit.yellow.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(14)),
            child: NText(controller.text, size: 14, weight: 700, height: 1.7),
          ),
        ),
      ],
    ]);
  }
}


class _SubjectChip extends StatelessWidget {
  const _SubjectChip({required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 13),
            decoration: BoxDecoration(
              color: on ? AppColors.inverse : AppColors.whiteSec,
              borderRadius: BorderRadius.circular(100),
              border: on ? null : Border.all(color: const ThemeColor(0xFFDADDE3, 0xFF2A3152), width: 1.3),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              NText(label, size: 13, weight: 900, color: on ? Colors.white : AppColors.gray, maxLines: 1),
            ]),
          ),
        ),
      );
}

class _Button extends StatelessWidget {
  const _Button({required this.label, required this.filled, required this.onTap, this.icon, this.busy = false});
  final String label;
  final bool filled;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    final fill = filled ? (on || busy ? AppColors.primary : AppColors.gray2) : AppColors.gray1;
    final ink = filled ? Colors.white : (on ? AppColors.black1 : AppColors.gray);
    return Semantics(
      button: true,
      enabled: on,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(100)),
          child: Center(
            widthFactor: 1,
            child: busy
                ? const ReDotsLoader(color: Colors.white)
                : Row(mainAxisSize: MainAxisSize.min, children: [
                    if (icon != null) ...[Icon(icon, size: 19, color: ink), const SizedBox(width: 4)],
                    NText(label, size: filled ? 15 : 14, weight: 900, color: ink, maxLines: 1),
                  ]),
          ),
        ),
      ),
    );
  }
}


class _Link extends StatelessWidget {
  const _Link({required this.label, required this.onTap, this.gray = false});
  final String label;
  final VoidCallback? onTap;
  final bool gray;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: NText(label, size: 13, weight: gray ? 700 : 900, color: gray ? AppColors.gray : AppColors.black1, maxLines: 1),
          ),
        ),
      );
}

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/notes/deck_suggest.dart';
import 'package:simo_learn/features/notes/notes_search.dart';
import 'package:simo_learn/presentation/screens/notes/backpack_tabs.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/package_screens.dart';
import 'package:simo_learn/utils/_utils.dart';

/// The decks used last, newest first, kept on the phone.
class RecentDecks {
  static const key = 'free_card_decks';

  /// Where builds before 27 Dec 2026 kept the one last deck.
  static const oldKey = 'free_card_subject';
  static const _keep = 8;

  static Future<List<String>> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final list = p.getStringList(key);
      if (list != null) return list;
      final last = p.getString(oldKey);
      return [if (last != null && last.isNotEmpty) last];
    } catch (_) {
      return const [];
    }
  }

  static Future<void> used(String name) async {
    try {
      final p = await SharedPreferences.getInstance();
      final list = [name, ...(await load()).where((n) => n != name)];
      await p.setStringList(key, list.take(_keep).toList());
      await p.setString(oldKey, name);
    } catch (_) {
      // Only the order of the suggestions.
    }
  }
}

/// The longest deck name the server takes.
const kDeckNameMax = 40;

/// «تو کدوم دسته؟»: type a name and the decks that fit show at once; a name
/// with no deck makes one. Returns the name, or null when closed.
Future<String?> showDeckPicker(BuildContext context, {required List<DeckChoice> decks, String title = 'در کدام دسته؟', String? selected}) =>
    showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
          child: DeckPicker(decks: decks, title: title, selected: selected),
        ),
      ),
    );

class DeckPicker extends StatefulWidget {
  const DeckPicker({super.key, required this.decks, required this.title, this.selected});
  final List<DeckChoice> decks;
  final String title;
  final String? selected;

  @override
  State<DeckPicker> createState() => _DeckPickerState();
}

class _DeckPickerState extends State<DeckPicker> {
  final _name = TextEditingController();

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _pick(String name) => Navigator.of(context).pop(name);

  @override
  Widget build(BuildContext context) {
    final typed = _name.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final found = matchDecks(typed, widget.decks);
    final same = typed.isNotEmpty && found.isNotEmpty && deckNameKey(found.first.name) == deckNameKey(typed);
    final similar = typed.isEmpty || found.isNotEmpty ? const <DeckChoice>[] : similarDecks(typed, widget.decks);
    void submit() {
      if (typed.isEmpty) return;
      // Enter takes the deck that is there; a look-alike has to be chosen.
      if (same) {
        _pick(found.first.name);
      } else if (similar.isEmpty) {
        _pick(typed);
      }
    }

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.62,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 10),
        Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(9)))),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Row(children: [
            Expanded(child: NText(widget.title, size: 18, weight: 1000, maxLines: 1)),
            NRoundButton(icon: Icons.close_rounded, label: 'بستن', background: AppColors.gray1, onTap: () => Navigator.of(context).pop()),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SearchPill(controller: _name, hint: 'نام دسته را بنویسید', autofocus: true, maxLength: kDeckNameMax, accent: AppColors.primary, onSubmitted: submit),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              if (similar.isNotEmpty) ...[
                const Padding(padding: EdgeInsets.fromLTRB(6, 6, 6, 8), child: NText('شاید منظورتان این است', size: 12.5, weight: 800, color: AppColors.gray, maxLines: 1)),
                for (final d in similar) ...[
                  DeckSuggestion(name: d.name, sub: '${faNum(d.count)} کارت', onTap: () => _pick(d.name)),
                  const SizedBox(height: 8),
                ],
              ],
              for (final d in found) _DeckRow(deck: d, typed: typed, on: d.name == widget.selected, onTap: () => _pick(d.name)),
              if (typed.isNotEmpty && !same)
                _NewRow(label: similar.isEmpty ? 'ساختن دستهٔ «$typed»' : 'نه، دستهٔ «$typed» ساخته شود', onTap: () => _pick(typed)),
              if (typed.isEmpty && widget.decks.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(12, 30, 12, 0),
                  child: NText('هنوز دسته‌ای ندارید. یک نام بنویسید تا ساخته شود.', size: 13, weight: 600, color: AppColors.gray, align: TextAlign.center, height: 1.8),
                ),
            ],
          ),
        ),
      ]),
    );
  }
}

/// A white search capsule: magnifier, text, and a cross once there is text.
class SearchPill extends StatelessWidget {
  const SearchPill({
    super.key,
    required this.controller,
    required this.hint,
    this.focusNode,
    this.autofocus = false,
    this.maxLength,
    this.accent = AppColors.black1,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String hint;
  final FocusNode? focusNode;
  final bool autofocus;
  final int? maxLength;
  final Color accent;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmitted;

  TextStyle _style(double size, int weight, Color color) =>
      TextStyle(fontFamily: AppFonts.iranSansVar, fontVariations: AppFonts.fontVariations(weight), fontSize: size, color: color, height: 1.7);

  @override
  Widget build(BuildContext context) => Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(100), border: Border.all(color: accent, width: 2)),
        child: Row(children: [
          const Icon(Icons.search_rounded, size: 22, color: AppColors.black1),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              autofocus: autofocus,
              maxLength: maxLength,
              textDirection: TextDirection.rtl,
              textInputAction: TextInputAction.search,
              cursorColor: AppColors.primary,
              style: _style(15, 800, AppColors.black1),
              onChanged: onChanged,
              // Stays open: what Enter does is up to the page.
              onEditingComplete: onSubmitted ?? () {},
              decoration: InputDecoration(
                isCollapsed: true,
                counterText: '',
                border: InputBorder.none,
                hintText: hint,
                hintStyle: _style(14, 700, AppColors.gray),
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            Semantics(
              button: true,
              label: 'پاک کردن',
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  controller.clear();
                  onChanged?.call('');
                  focusNode?.requestFocus();
                },
                child: const SizedBox(width: 36, height: 44, child: Icon(Icons.close_rounded, size: 20, color: AppColors.gray)),
              ),
            ),
        ]),
      );
}

/// The deck's little pile of cards, named by its first word.
Widget _fan(String name) {
  final (fill, ink) = packagePalette[deckNameKey(name).codeUnits.fold(0, (a, b) => a + b) % packagePalette.length];
  return MiniFan(fill: fill, ink: ink, label: name.split(' ').first);
}

class _DeckRow extends StatelessWidget {
  const _DeckRow({required this.deck, required this.typed, required this.on, required this.onTap});
  final DeckChoice deck;
  final String typed;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: ThemeColor(0xFFF0F0F4, 0xFF2A3152)))),
            child: Row(children: [
              _fan(deck.name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  MarkedText(deck.name, query: typed, size: 14.5, weight: 900, maxLines: 1),
                  if (deck.count > 0) NText('${faNum(deck.count)} کارت', size: 12, weight: 600, color: AppColors.gray, maxLines: 1),
                ]),
              ),
              if (on) const Icon(Icons.check_rounded, size: 22, color: AppColors.black1),
            ]),
          ),
        ),
      );
}

class _NewRow extends StatelessWidget {
  const _NewRow({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: GestureDetector(
          key: const ValueKey('deck-new'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(children: [
              Container(
                width: 50,
                height: 44,
                decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.add_rounded, size: 22, color: AppColors.black1),
              ),
              const SizedBox(width: 12),
              Expanded(child: NText(label, size: 14.5, weight: 900, maxLines: 2, height: 1.6)),
            ]),
          ),
        ),
      );
}

/// A deck offered on a warm row; one tap takes it.
class DeckSuggestion extends StatelessWidget {
  const DeckSuggestion({super.key, required this.name, required this.sub, required this.onTap});
  final String name;
  final String sub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'دستهٔ $name، $sub',
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
            decoration: BoxDecoration(color: const ThemeColor(0xFFFFF4EF, 0xFF332A38), borderRadius: BorderRadius.circular(18)),
            child: Row(children: [
              _fan(name),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  NText(name, size: 14.5, weight: 900, maxLines: 1),
                  NText(sub, size: 12, weight: 600, color: AppColors.gray, maxLines: 1),
                ]),
              ),
              const SizedBox(width: 8),
              Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 15),
                decoration: BoxDecoration(color: AppColors.inverse, borderRadius: BorderRadius.circular(100)),
                child: const Center(widthFactor: 1, child: NText('همین', size: 12.5, weight: 900, color: AppColors.onDark, maxLines: 1)),
              ),
            ]),
          ),
        ),
      );
}

/// Plain text with the places of [query] marked in orange.
class MarkedText extends StatelessWidget {
  const MarkedText(this.text, {super.key, this.query = '', this.size = 14, this.weight = 800, this.color = AppColors.black1, this.maxLines});
  final String text;
  final String query;
  final double size;
  final int weight;
  final Color color;
  final int? maxLines;

  @override
  Widget build(BuildContext context) => MarkedSpans(text, marks: searchMarks(text, query), size: size, weight: weight, color: color, maxLines: maxLines);
}

class MarkedSpans extends StatelessWidget {
  const MarkedSpans(this.text, {super.key, required this.marks, this.size = 14, this.weight = 800, this.color = AppColors.black1, this.maxLines});
  final String text;
  final List<(int, int)> marks;
  final double size;
  final int weight;
  final Color color;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(fontFamily: AppFonts.iranSansVar, fontVariations: AppFonts.fontVariations(weight), fontSize: size, color: color, height: 1.7);
    final spans = <InlineSpan>[];
    var at = 0;
    for (final (a, b) in marks) {
      spans.add(TextSpan(text: text.substring(at, a)));
      spans.add(TextSpan(
        text: text.substring(a, b),
        style: base.copyWith(color: AppColors.primary, fontVariations: AppFonts.fontVariations(900), backgroundColor: const ThemeColor(0xFFFFE9DF, 0xFF3B2E39)),
      ));
      at = b;
    }
    spans.add(TextSpan(text: text.substring(at)));
    return Text.rich(
      TextSpan(children: spans),
      style: base,
      maxLines: maxLines,
      overflow: maxLines == null ? TextOverflow.visible : TextOverflow.ellipsis,
      textDirection: TextDirection.rtl,
    );
  }
}

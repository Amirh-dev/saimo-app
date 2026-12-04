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

/// The store: a banner with the newest notes, filters, and the notes as a
/// two-column grid.
class StoreScreen extends StatefulWidget {
  const StoreScreen({super.key});

  @override
  State<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends State<StoreScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  List<StoreNote>? _notes;
  List<StoreNote> _newest = const [];
  List<StoreNote> _packages = const [];
  List<String> _subjects = const [];
  // null = all notes, '' = exam sets, else a subject
  String? _filter;
  bool _searching = false;
  bool _failed = false;
  int _request = 0;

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
    final subject = _filter == null || _filter!.isEmpty ? null : _filter;
    try {
      final (notes, packages) = await (
        repo.store(subject: subject, search: search, exams: _filter == ''),
        _filter == '' ? Future.value(const <StoreNote>[]) : _packagesOf(subject, search),
      ).wait;
      if (!mounted || request != _request) return;
      setState(() {
        _notes = notes;
        _packages = packages;
        if (_filter == null && search == null) _newest = notes.where((n) => !n.owned).take(3).toList();
      });
    } catch (_) {
      if (mounted && request == _request) setState(() => _failed = true);
    }
  }

  /// Packages never stop the store from showing: on any error there are none.
  Future<List<StoreNote>> _packagesOf(String? subject, String? search) async {
    try {
      return await NotesStore.instance.repository!.packages(subject: subject, search: search);
    } catch (_) {
      return const [];
    }
  }

  Future<void> _open(StoreNote n) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NoteDetailScreen(noteId: n.id, preview: n)));
    await load();
  }

  void _setFilter(String? f) {
    setState(() => _filter = f);
    load();
  }

  @override
  Widget build(BuildContext context) {
    final notes = _notes;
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
                          hintText: 'درس یا فصل رو بنویس',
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
                  : const NText('جزوه و آزمون', size: 24, weight: 1000, maxLines: 1),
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
        Expanded(
          child: RefreshIndicator(
            color: AppColors.black1,
            onRefresh: load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
              children: [
                if (_newest.isNotEmpty && !_searching) ...[
                  _Banner(notes: _newest, onOpen: _open),
                  const SizedBox(height: 18),
                ],
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final f in <String?>[null, '', ..._subjects]) ...[
                        _Chip(
                          label: f == null ? 'همه' : (f.isEmpty ? 'آزمون‌ها' : f),
                          on: _filter == f,
                          onTap: () => _setFilter(f),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (!_failed && notes != null && _packages.isNotEmpty) ...[
                  const Padding(padding: EdgeInsets.fromLTRB(4, 0, 4, 10), child: NText('بسته‌ها', size: 18, weight: 1000, maxLines: 1)),
                  for (final p in _packages) ...[_PackageTile(package: p, onTap: () => _open(p)), const SizedBox(height: 12)],
                  const Padding(padding: EdgeInsets.fromLTRB(4, 8, 4, 10), child: NText('جزوه و آزمون', size: 18, weight: 1000, maxLines: 1)),
                ],
                if (_failed)
                  NMessage(title: 'جزوه‌ها باز نشد', body: 'اینترنتت رو چک کن.', action: 'دوباره امتحان کن', onAction: load)
                else if (notes == null)
                  const Padding(padding: EdgeInsets.all(40), child: Center(child: ReDotsLoader(color: AppColors.black1)))
                else if (notes.isEmpty)
                  const NMessage(title: 'چیزی پیدا نشد', body: 'یه کلمه دیگه رو امتحان کن.', icon: SolarIconsOutline.magnifier)
                else
                  LayoutBuilder(builder: (context, c) {
                    const gap = 12.0;
                    final w = (c.maxWidth - gap) / 2;
                    return Wrap(spacing: gap, runSpacing: gap, children: [
                      for (final n in notes) SizedBox(width: w, child: StoreNoteTile(note: n, onTap: () => _open(n))),
                    ]);
                  }),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: on ? AppColors.black1 : AppColors.whiteSec, borderRadius: BorderRadius.circular(100)),
        child: NText(label, size: 13.5, weight: on ? 900 : 700, color: on ? Colors.white : AppColors.black1, maxLines: 1),
      ),
    );
  }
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

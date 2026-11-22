import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/app_tabs_shell.dart';
import 'package:simo_learn/presentation/screens/notes/box_screen.dart';
import 'package:simo_learn/presentation/screens/notes/note_detail_screen.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/review_screen.dart';
import 'package:simo_learn/presentation/widgets/app_bottom_navigation_bar.dart';
import 'package:simo_learn/presentation/widgets/app_exit_guard.dart';
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:solar_icons/solar_icons.dart';

/// The notes tab: the student's notes with the Leitner box on top, and the
/// store.
class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> with AppTabRevisit {
  @override
  int get tabIndex => 2;

  final _myNotesKey = GlobalKey<_MyNotesViewState>();
  final _storeKey = GlobalKey<_StoreViewState>();
  int _view = 0;

  @override
  void onTabRevisited() {
    unawaited(NotesStore.instance.refresh());
    _myNotesKey.currentState?.load(quiet: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: AppExitGuard(
        child: AppBottomNavigationBar(
          currentIndex: 2,
          onTap: (index) => navigateToIndex(context, index, 2),
        ),
      ),
      backgroundColor: AppColors.gray1,
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          children: [
            Container(
              decoration: const BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
              ),
              child: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    const Directionality(textDirection: TextDirection.ltr, child: AppTabHeader('جــزوه‌ها')),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                      child: NSegment(
                        labels: const ['جزوه‌های من', 'فروشگاه'],
                        index: _view,
                        onChanged: (i) => setState(() => _view = i),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: IndexedStack(
                index: _view,
                children: [
                  _MyNotesView(key: _myNotesKey, onBrowse: () => setState(() => _view = 1)),
                  _StoreView(key: _storeKey),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

NotesRepository? _repo() => NotesStore.instance.repository;

Future<void> openNote(BuildContext context, StoreNote note) async {
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NoteDetailScreen(noteId: note.id, preview: note)));
}

// ---------------------------------------------------------------------------
// My notes

class _MyNotesView extends StatefulWidget {
  const _MyNotesView({super.key, required this.onBrowse});

  final VoidCallback onBrowse;

  @override
  State<_MyNotesView> createState() => _MyNotesViewState();
}

class _MyNotesViewState extends State<_MyNotesView> {
  List<StoreNote>? _notes;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    load();
    unawaited(NotesStore.instance.refresh());
  }

  Future<void> load({bool quiet = false}) async {
    final repo = _repo();
    if (repo == null) return;
    if (!quiet) setState(() => _failed = false);
    try {
      final notes = await repo.myNotes();
      if (mounted) setState(() => _notes = notes);
    } catch (_) {
      if (mounted && _notes == null) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final notes = _notes;
    return RefreshIndicator(
      color: AppColors.black1,
      onRefresh: () async {
        await Future.wait([load(quiet: true), NotesStore.instance.refresh(force: true)]);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 120),
        children: [
          const ReviewBoxCard(),
          const SizedBox(height: 24),
          const NText('جزوه‌های من', size: 18, weight: 800),
          const SizedBox(height: 12),
          if (_failed)
            NMessage(title: 'جزوه‌هات باز نشدن', body: 'اینترنتت رو چک کن.', action: 'دوباره امتحان کن', onAction: load)
          else if (notes == null)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: ReDotsLoader(color: AppColors.black1)))
          else if (notes.isEmpty)
            NMessage(
              title: 'هنوز جزوه‌ای نداری',
              body: 'از فروشگاه یه جزوه بردار؛ بخش اول بیشترشون رایگانه.',
              action: 'رفتن به فروشگاه',
              onAction: widget.onBrowse,
            )
          else
            for (final n in notes) ...[
              _OwnedNoteRow(note: n, onTap: () async {
                await openNote(context, n);
                await load(quiet: true);
              }),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class _OwnedNoteRow extends StatelessWidget {
  const _OwnedNoteRow({required this.note, required this.onTap});

  final StoreNote note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = note.progress;
    final Widget status;
    if (p == null || !p.pretestDone) {
      status = const NPill('اول پیش‌آزمون رو بده');
    } else if (p.sectionCount > 0 && p.sectionsRead >= p.sectionCount) {
      status = NPill(
        p.bestExamPercent != null ? 'تموم شد، آزمون ${faNum(p.bestExamPercent!)}٪' : 'درسنامه تموم شد',
        background: kRightSoft,
        color: kRightInk,
        icon: SolarIconsBold.checkCircle,
      );
    } else {
      status = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(100),
            child: LinearProgressIndicator(
              value: p.percent / 100,
              minHeight: 6,
              backgroundColor: AppColors.gray2,
              color: AppColors.black1,
            ),
          ),
          const SizedBox(height: 6),
          NText('${faNum(p.percent)}٪ خوندی${p.boxCount > 0 ? '، ${faNum(p.boxCount)} کارت تو جعبه' : ''}', size: 12, weight: 500, color: AppColors.gray, maxLines: 1),
        ],
      );
    }
    return NCard(
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        children: [
          NoteCover(url: note.coverUrl, subject: note.subject, width: 56, height: 70, radius: 14),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                NText(note.title, size: 14, weight: 800, maxLines: 2),
                const SizedBox(height: 8),
                Align(alignment: AlignmentDirectional.centerStart, child: status),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// The Leitner box card (also on the home screen)

class ReviewBoxCard extends StatelessWidget {
  const ReviewBoxCard({super.key, this.compact = false});

  /// The home screen's one-line version.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NotesStore.instance,
      builder: (context, _) {
        final store = NotesStore.instance;
        final box = store.box;
        if (compact) {
          if (!store.loaded || box.total == 0) return const SizedBox.shrink();
          return _CompactReviewCard(box: box);
        }
        return NCard(
          onTap: () => _openBox(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const NText('جعبه لایتنر', size: 16, weight: 900),
                          const SizedBox(width: 2),
                          const Icon(Icons.chevron_left_rounded, size: 20, color: AppColors.black1),
                          if (box.streakDays > 1) ...[
                            const SizedBox(width: 6),
                            NPill('${faNum(box.streakDays)} روز پشت سر هم', icon: SolarIconsBold.fire, background: const Color(0xFFFDEEE9), color: const Color(0xFFB8320F)),
                          ],
                        ]),
                        const SizedBox(height: 2),
                        NText(
                          box.total == 0
                              ? 'هنوز کارتی نداری؛ دکمه جعبه‌ی کنار جمله‌های مهم رو بزن.'
                              : box.dueToday == 0
                                  ? 'برای امروز همه رو مرور کردی.'
                                  : '${faNum(box.dueToday)} کارت امروز منتظرته',
                          size: 12,
                          weight: 500,
                          color: AppColors.gray,
                        ),
                      ],
                    ),
                  ),
                  if (box.dueToday > 0)
                    GestureDetector(
                      onTap: () => openReview(context),
                      child: Container(
                        height: 42,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(100),
                          boxShadow: const [BoxShadow(color: Color(0x47F14922), blurRadius: 12, offset: Offset(0, 6))],
                        ),
                        child: const NText('شروع مرور', size: 14, weight: 800, color: Colors.white, maxLines: 1),
                      ),
                    ),
                ],
              ),
              if (box.total > 0) ...[
                const SizedBox(height: 14),
                BoxLevelsBar(levels: box.levels),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _CompactReviewCard extends StatelessWidget {
  const _CompactReviewCard({required this.box});

  final ReviewBox box;

  @override
  Widget build(BuildContext context) {
    final due = box.dueToday;
    return GestureDetector(
      onTap: () => due > 0 ? openReview(context) : _openBox(context),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 24),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: AppColors.black1, borderRadius: BorderRadius.circular(24)),
        child: Row(
          textDirection: TextDirection.rtl,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: const BoxDecoration(color: Color(0x1FFFFFFF), shape: BoxShape.circle),
              child: const Icon(SolarIconsOutline.layers, color: Colors.white, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const NText('مرور امروز', size: 16, weight: 900, color: Colors.white),
                  NText(
                    due == 0 ? 'امروز همه رو مرور کردی' : '${faNum(due)} کارت، حدود ${faNum((due * 15 / 60).ceil().clamp(1, 999))} دقیقه',
                    size: 12,
                    weight: 500,
                    color: const Color(0xB3FFFFFF),
                  ),
                ],
              ),
            ),
            if (due > 0)
              Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(100)),
                child: const NText('شروع', size: 14, weight: 800, color: Colors.white, maxLines: 1),
              ),
          ],
        ),
      ),
    );
  }
}

/// The five compartments as bars; the last one («یاد گرفتم») is green.
class BoxLevelsBar extends StatelessWidget {
  const BoxLevelsBar({super.key, required this.levels, this.height = 40});

  final List<int> levels;
  final double height;

  @override
  Widget build(BuildContext context) {
    final most = levels.fold<int>(1, (a, b) => b > a ? b : a);
    const shades = [Color(0xFF23232B), Color(0xCC23232B), Color(0x9923232B), Color(0x6623232B)];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < 5; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 400),
                  height: 6 + (height - 6) * (levels[i] / most),
                  decoration: BoxDecoration(
                    color: i == 4 ? AppColors.success : shades[i],
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                const SizedBox(height: 4),
                NText(i == 4 ? 'یاد گرفتم' : faNum(i + 1), size: 11, weight: 600, color: AppColors.gray, align: TextAlign.center, maxLines: 1),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

void _openBox(BuildContext context) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const BoxScreen()));
}

Future<void> openReview(BuildContext context, {String? noteId}) async {
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ReviewScreen(noteId: noteId)));
  NotesStore.instance.changed();
}

// ---------------------------------------------------------------------------
// Store

class _StoreView extends StatefulWidget {
  const _StoreView({super.key});

  @override
  State<_StoreView> createState() => _StoreViewState();
}

class _StoreViewState extends State<_StoreView> {
  final _search = TextEditingController();
  Timer? _debounce;
  List<StoreNote>? _notes;
  List<String> _subjects = const [];
  String? _subject;
  bool _failed = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    load();
    unawaited(_repo()?.subjects().then((s) {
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
    final repo = _repo();
    if (repo == null) return;
    final request = ++_request;
    setState(() => _failed = false);
    try {
      final notes = await repo.store(subject: _subject, search: _search.text.trim().isEmpty ? null : _search.text.trim());
      if (mounted && request == _request) setState(() => _notes = notes);
    } catch (_) {
      if (mounted && request == _request) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final notes = _notes;
    return RefreshIndicator(
      color: AppColors.black1,
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 120),
        children: [
          Container(
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(100), boxShadow: notesSoftShadow),
            child: Row(
              children: [
                const Icon(SolarIconsOutline.magnifier, color: AppColors.gray, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _search,
                    textDirection: TextDirection.rtl,
                    textInputAction: TextInputAction.search,
                    style: TextStyle(fontFamily: AppFonts.iranSansVar, fontVariations: AppFonts.fontVariations(600), fontSize: 14, color: AppColors.black1),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      isCollapsed: true,
                      hintText: 'درس یا فصل رو بنویس',
                      hintStyle: TextStyle(fontFamily: AppFonts.iranSansVar, fontVariations: AppFonts.fontVariations(500), fontSize: 14, color: AppColors.gray),
                    ),
                    onChanged: (_) {
                      _debounce?.cancel();
                      _debounce = Timer(const Duration(milliseconds: 400), load);
                    },
                    onSubmitted: (_) => load(),
                  ),
                ),
              ],
            ),
          ),
          if (_subjects.length > 1) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final s in <String?>[null, ..._subjects]) ...[
                    GestureDetector(
                      onTap: () {
                        setState(() => _subject = s);
                        load();
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _subject == s ? AppColors.black1 : AppColors.whiteSec,
                          borderRadius: BorderRadius.circular(100),
                        ),
                        child: NText(s ?? 'همه', size: 13, weight: _subject == s ? 800 : 600, color: _subject == s ? Colors.white : AppColors.black1, maxLines: 1),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (_failed)
            NMessage(title: 'فروشگاه باز نشد', body: 'اینترنتت رو چک کن.', action: 'دوباره امتحان کن', onAction: load)
          else if (notes == null)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: ReDotsLoader(color: AppColors.black1)))
          else if (notes.isEmpty)
            const NMessage(title: 'جزوه‌ای پیدا نشد', body: 'یه کلمه دیگه رو امتحان کن.', icon: SolarIconsOutline.magnifier)
          else
            for (final n in notes) ...[
              StoreNoteRow(note: n, onTap: () async {
                await openNote(context, n);
                await load();
              }),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class StoreNoteRow extends StatelessWidget {
  const StoreNoteRow({super.key, required this.note, required this.onTap});

  final StoreNote note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final meta = [
      if (note.sectionCount > 0) '${faNum(note.sectionCount)} بخش',
      if (note.questionCount > 0) '${faNum(note.questionCount)} تست',
      if (note.cardCount > 0) '${faNum(note.cardCount)} کارت',
    ].join('، ');
    return NCard(
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NoteCover(url: note.coverUrl, subject: note.subject, width: 76, height: 96),
          const SizedBox(width: 12),
          Expanded(
            child: SizedBox(
              height: 96,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NText(note.title, size: 14, weight: 800, maxLines: 2),
                  const SizedBox(height: 2),
                  if (note.author != null) NText('نویسنده: ${note.author!.displayName}', size: 12, weight: 500, color: AppColors.gray, maxLines: 1),
                  if (meta.isNotEmpty) NText(meta, size: 12, weight: 600, color: AppColors.gray, maxLines: 1),
                  const Spacer(),
                  Row(
                    children: [
                      Expanded(
                        child: note.owned
                            ? const Align(alignment: AlignmentDirectional.centerStart, child: NPill('خریدی', background: kRightSoft, color: kRightInk, icon: SolarIconsBold.checkCircle))
                            : NText(priceLabel(note.priceToman), size: 15, weight: 900, maxLines: 1),
                      ),
                      if (!note.owned && !note.isFree) const NPill('پیش‌نمایش رایگان'),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

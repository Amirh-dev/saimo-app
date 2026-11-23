import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/app_tabs_shell.dart';
import 'package:simo_learn/presentation/screens/notes/box_screen.dart';
import 'package:simo_learn/presentation/screens/notes/note_detail_screen.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_note_screen.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_sheets.dart';
import 'package:simo_learn/presentation/screens/notes/pastel_cover.dart';
import 'package:simo_learn/presentation/screens/notes/review_screen.dart';
import 'package:simo_learn/presentation/screens/notes/store_screen.dart';
import 'package:simo_learn/presentation/widgets/app_bottom_navigation_bar.dart';
import 'package:simo_learn/presentation/widgets/app_exit_guard.dart';
import 'package:simo_learn/presentation/widgets/re_button.dart';
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:solar_icons/solar_icons.dart';

/// «منابع»: the student's shelf (notes and exams) under the Leitner box, with
/// the store one tap away.
class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> with AppTabRevisit {
  @override
  int get tabIndex => 2;

  final _shelfKey = GlobalKey<_ShelfViewState>();

  @override
  void onTabRevisited() {
    unawaited(NotesStore.instance.refresh());
    _shelfKey.currentState?.load(quiet: true);
  }

  Future<void> _openStore() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StoreScreen()));
    _shelfKey.currentState?.load(quiet: true);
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
                    const Directionality(textDirection: TextDirection.ltr, child: AppTabHeader('مــنابع')),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                      child: Row(children: [
                        _HelpButton(onTap: () => showResourcesHelp(context)),
                        const Spacer(),
                        _StoreButton(onTap: _openStore),
                      ]),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(child: _ShelfView(key: _shelfKey, onStore: _openStore)),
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

/// The one loud button on the page: the store.
class _StoreButton extends StatelessWidget {
  const _StoreButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 48,
          padding: const EdgeInsetsDirectional.fromSTEB(18, 0, 22, 0),
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(100),
            boxShadow: const [BoxShadow(color: Color(0x47F14922), blurRadius: 18, offset: Offset(0, 8))],
          ),
          child: const Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(SolarIconsOutline.bag3, color: Colors.white, size: 21),
            SizedBox(width: 8),
            NText('فروشگاه', size: 15, weight: 900, color: Colors.white, maxLines: 1),
          ]),
        ),
      ),
    );
  }
}

class _HelpButton extends StatelessWidget {
  const _HelpButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'منابع چیه؟',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 44,
          padding: const EdgeInsetsDirectional.fromSTEB(6, 0, 14, 0),
          decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(100)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: AppColors.white, shape: BoxShape.circle),
              child: const NText('؟', size: 16, weight: 1000, align: TextAlign.center, maxLines: 1),
            ),
            const SizedBox(width: 8),
            const NText('این بخش چیه؟', size: 12.5, weight: 800, color: AppColors.gray, maxLines: 1),
          ]),
        ),
      ),
    );
  }
}

/// The «؟» guide: what this section holds, in four lines.
Future<void> showResourcesHelp(BuildContext context) {
  Widget row(Widget icon, Color bg, String title, String body) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 44, height: 44, alignment: Alignment.center, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)), child: icon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              NText(title, size: 14.5, weight: 900),
              NText(body, size: 12.5, weight: 500, color: AppColors.gray, height: 1.8),
            ]),
          ),
        ]),
      );
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
    builder: (context) => Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(9)))),
            const SizedBox(height: 16),
            const NText('منابع چیه؟', size: 20, weight: 1000, align: TextAlign.center),
            const NText('هر چی برای خوندن و مرور لازم داری، یه جا.', size: 13, weight: 500, color: AppColors.gray, align: TextAlign.center),
            const SizedBox(height: 20),
            row(const Icon(SolarIconsOutline.pen2, color: Color(0xFF7A55D6), size: 22), const Color(0xFFE6DCFF), 'جزوه خودت رو بنویس',
                'بلاک به بلاک؛ تعریف، فرمول، نکته، عکس. هر بلاک رو می‌تونی کارت کنی.'),
            row(const Icon(SolarIconsOutline.bag3, color: Color(0xFFD0662A), size: 22), const Color(0xFFFFE0CC), 'جزوه آماده بردار',
                'از فروشگاه؛ با درسنامه، تست و کارت. آزمون‌هاش هم باهاش میان.'),
            row(const Icon(SolarIconsOutline.stopwatch, color: Color(0xFF3F6FD8), size: 22), const Color(0xFFD6E6FF), 'آزمون بده',
                'زمان‌دار، با جواب و پاسخ تشریحی بعدش.'),
            row(const BoxIcon(size: 22, color: Color(0xFF1C9A62)), const Color(0xFFD2F3E3), 'با جعبه لایتنر یادت بمونه',
                'هر روز فقط کارت‌های همون روز میان. یادت نبود؟ آخر مرور یه بار دیگه، بعد فردا.'),
            const SizedBox(height: 8),
            ReButton(text: 'فهمیدم', onPressed: () => Navigator.of(context).pop()),
          ]),
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// The shelf

class _ShelfView extends StatefulWidget {
  const _ShelfView({super.key, required this.onStore});

  final VoidCallback onStore;

  @override
  State<_ShelfView> createState() => _ShelfViewState();
}

class _ShelfViewState extends State<_ShelfView> {
  List<StoreNote>? _items;
  List<OwnNote> _own = const [];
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
      final own = NotesStore.instance.own;
      final results = await Future.wait([repo.myNotes(), repo.myNotes(exams: true)]);
      // Own notes are optional: an older server simply has none.
      final mine = own == null ? <OwnNote>[] : await own.list().catchError((Object _) => <OwnNote>[]);
      if (mounted) {
        setState(() {
          _items = [...results[0], ...results[1]];
          _own = mine;
        });
      }
    } catch (_) {
      if (mounted && _items == null) setState(() => _failed = true);
    }
  }

  Future<void> _write() async {
    final note = await showNewOwnNoteSheet(context, starter: starterBlocks);
    if (note == null || !mounted) return;
    await _openOwn(note, editing: true);
  }

  Future<void> _openOwn(OwnNote note, {bool editing = false}) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => OwnNoteScreen(noteId: note.id, startEditing: editing, initial: editing ? note : null),
    ));
    await load(quiet: true);
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final count = (items?.length ?? 0) + _own.length;
    return RefreshIndicator(
      color: AppColors.black1,
      onRefresh: () async {
        await Future.wait([load(quiet: true), NotesStore.instance.refresh(force: true)]);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 120),
        children: [
          const ReviewBoxCard(),
          const SizedBox(height: 28),
          Row(children: [
            const Expanded(child: NText('قفسه‌ی من', size: 18, weight: 900)),
            if (count > 0) NText('${faNum(count)} تا', size: 12.5, weight: 700, color: AppColors.gray),
          ]),
          const SizedBox(height: 14),
          if (_failed)
            NMessage(title: 'قفسه‌ت باز نشد', body: 'اینترنتت رو چک کن.', action: 'دوباره امتحان کن', onAction: load)
          else if (items == null)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: ReDotsLoader(color: AppColors.black1)))
          else if (items.isEmpty && _own.isEmpty)
            _EmptyShelf(onWrite: _write)
          else
            _ShelfGrid(
              children: [
                _NewBookTile(onTap: _write),
                for (final n in _own) _OwnBook(note: n, onTap: () => _openOwn(n)),
                for (final n in items)
                  _ShelfBook(
                    note: n,
                    onTap: () async {
                      await openNote(context, n);
                      await load(quiet: true);
                    },
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Three books a row, like a shelf.
class _ShelfGrid extends StatelessWidget {
  const _ShelfGrid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      const gap = 14.0;
      final w = (c.maxWidth - gap * 2) / 3;
      return Wrap(
        spacing: gap,
        runSpacing: 20,
        children: [for (final child in children) SizedBox(width: w, child: child)],
      );
    });
  }
}

class _ShelfBook extends StatelessWidget {
  const _ShelfBook({required this.note, required this.onTap});

  final StoreNote note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = note.progress;
    final String sub;
    if (note.isExam) {
      sub = note.comesWithNote ? 'آزمون، با جزوه‌ش' : 'آزمون';
    } else if (p == null || !p.pretestDone) {
      sub = 'شروع نکردی';
    } else if (p.sectionCount > 0 && p.sectionsRead >= p.sectionCount) {
      sub = 'تموم شد';
    } else {
      sub = '${faNum(p.percent)}٪ خوندی';
    }
    return Semantics(
      button: true,
      label: note.title,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: LayoutBuilder(builder: (context, c) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Stack(clipBehavior: Clip.none, children: [
              BookCover(cover: note.coverUrl, title: note.title, subject: note.subject, width: c.maxWidth),
              if (note.isExam)
                PositionedDirectional(
                  top: 6,
                  start: 6,
                  child: Container(
                    height: 22,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.black1, borderRadius: BorderRadius.circular(100)),
                    child: const NText('آزمون', size: 10.5, weight: 900, color: Colors.white, maxLines: 1),
                  ),
                ),
            ]),
            const SizedBox(height: 8),
            NText(note.title, size: 12.5, weight: 800, maxLines: 2, height: 1.5),
            NText(sub, size: 11, weight: 600, color: AppColors.gray, maxLines: 1),
          ]);
        }),
      ),
    );
  }
}

/// The first place on the shelf: start a note of your own.
class _NewBookTile extends StatelessWidget {
  const _NewBookTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'جزوه تازه',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: LayoutBuilder(builder: (context, c) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              height: c.maxWidth * 4 / 3,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.gray2, width: 1.5),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), shape: BoxShape.circle),
                  child: const Icon(Icons.add_rounded, color: AppColors.primary, size: 26),
                ),
              ]),
            ),
            const SizedBox(height: 8),
            const NText('جزوه تازه', size: 12.5, weight: 800, maxLines: 1),
            const NText('خودت بنویس', size: 11, weight: 600, color: AppColors.gray, maxLines: 1),
          ]);
        }),
      ),
    );
  }
}

class _OwnBook extends StatelessWidget {
  const _OwnBook({required this.note, required this.onTap});

  final OwnNote note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: note.title,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: LayoutBuilder(builder: (context, c) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            BookCover(cover: note.coverForView, title: note.title, subject: note.subject, width: c.maxWidth),
            const SizedBox(height: 8),
            NText(note.title, size: 12.5, weight: 800, maxLines: 2, height: 1.5),
            NText(note.cardCount > 0 ? 'نوشته خودت، ${faNum(note.cardCount)} کارت' : 'نوشته خودت', size: 11, weight: 600, color: AppColors.gray, maxLines: 1),
          ]);
        }),
      ),
    );
  }
}

/// An empty shelf in the app's empty-state style: a grey strip with a tinted
/// button, over ghost books.
class _EmptyShelf extends StatelessWidget {
  const _EmptyShelf({required this.onWrite});

  final VoidCallback onWrite;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 6, 6),
        decoration: BoxDecoration(color: AppColors.gray2.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(100)),
        child: Row(children: [
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              NText('قفسه‌ت هنوز خالیه', size: 13, weight: 800, maxLines: 1),
              NText('اولی رو خودت بنویس یا از فروشگاه بردار.', size: 10.5, weight: 600, color: AppColors.gray, maxLines: 1),
            ]),
          ),
          GestureDetector(
            onTap: onWrite,
            child: Container(
              height: 36,
              padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 14, 0),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(100)),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.add_rounded, size: 16, color: AppColors.primary),
                SizedBox(width: 4),
                NText('نوشتن', size: 12.5, weight: 900, color: AppColors.primary, maxLines: 1),
              ]),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      _ShelfGrid(children: [
        _NewBookTile(onTap: onWrite),
        for (var i = 0; i < 5; i++)
          LayoutBuilder(builder: (context, c) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                height: c.maxWidth * 4 / 3,
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.gray2.withValues(alpha: 0.6)),
                ),
              ),
              const SizedBox(height: 10),
              Container(height: 8, margin: EdgeInsetsDirectional.only(end: c.maxWidth * 0.3), decoration: BoxDecoration(color: AppColors.gray2.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(9))),
            ]);
          }),
      ]),
    ]);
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
        return _BoxCard(box: box);
      },
    );
  }
}

class _BoxCard extends StatelessWidget {
  const _BoxCard({required this.box});

  final ReviewBox box;

  @override
  Widget build(BuildContext context) {
    final due = box.dueToday;
    final started = box.reviewedToday > 0;
    final Widget body;
    if (box.total == 0) {
      body = Row(children: [
        Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(18)),
          child: const BoxIcon(size: 28, color: AppColors.black1),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            NText('جعبه لایتنرت خالیه', size: 16, weight: 900),
            NText('یه بلاک از جزوه‌ت رو کارت کن، یا تو جزوه‌های آماده دکمه جعبه رو بزن.', size: 12.5, weight: 500, color: AppColors.gray, height: 1.7),
          ]),
        ),
      ]);
    } else {
      final String headline;
      final String unit;
      final List<Widget> meta;
      if (due > 0) {
        headline = faNum(due);
        unit = started ? 'کارت مونده' : 'کارت';
        meta = [
          NText(started ? '${faNum(box.reviewedToday)} از ${faNum(box.reviewedToday + due)} رو مرور کردی' : 'حدود ${faNum(box.minutesToday)} دقیقه',
              size: 13, weight: 600, color: AppColors.gray, maxLines: 1),
          if (box.streakDays > 1) _Streak(days: box.streakDays),
        ];
      } else {
        headline = started ? 'امروز تموم شد' : 'امروز کارتی نداری';
        unit = '';
        meta = [
          NText(box.tomorrow > 0 ? 'فردا ${faNum(box.tomorrow)} کارت' : 'فردا هم خبری نیست', size: 13, weight: 600, color: AppColors.gray, maxLines: 1),
          if (box.streakDays > 1) _Streak(days: box.streakDays),
        ];
      }
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                BoxIcon(size: 17, color: AppColors.gray),
                SizedBox(width: 6),
                NText('مرور امروز', size: 13, weight: 700, color: AppColors.gray),
              ]),
              const SizedBox(height: 2),
              if (unit.isEmpty)
                NText(headline, size: 24, weight: 1000, maxLines: 1)
              else
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  NText(headline, size: 46, weight: 1000, height: 1.25, maxLines: 1),
                  const SizedBox(width: 6),
                  Padding(padding: const EdgeInsets.only(bottom: 8), child: NText(unit, size: 15, weight: 800, color: const Color(0xFF4A4A52), maxLines: 1)),
                ]),
              const SizedBox(height: 4),
              Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: meta),
            ]),
          ),
          const SizedBox(width: 12),
          if (due > 0)
            Semantics(
              button: true,
              label: 'شروع مرور',
              child: GestureDetector(
                onTap: () => openReview(context),
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(
                    color: AppColors.black1,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: Color(0x4023232B), blurRadius: 18, offset: Offset(0, 8))],
                  ),
                  child: const Directionality(textDirection: TextDirection.ltr, child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 34)),
                ),
              ),
            )
          else
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(color: kRightSoft, shape: BoxShape.circle),
              child: Icon(started ? Icons.check_rounded : Icons.nightlight_round, color: kRightInk, size: started ? 30 : 26),
            ),
        ]),
        if (due > 0 && box.spread > 0) ...[
          const SizedBox(height: 14),
          _Hint(
            icon: Icons.shuffle_rounded,
            text: box.spreadDays > 1
                ? '${faNum(box.spread)} کارت از قبل مونده بود؛ بین امروز و ${faNum(box.spreadDays - 1)} روز بعد پخششون کردیم. اونایی که زودتر یادت می‌ره، اول اومدن.'
                : '${faNum(box.spread)} کارت از قبل مونده بود؛ گذاشتیمشون برای امروز.',
          ),
        ] else if (due >= 30) ...[
          const SizedBox(height: 14),
          const _Hint(text: 'هر چقدر رسیدی مرور کن. بقیه آخر شب خودکار می‌رن روزهای بعد.'),
        ],
        const SizedBox(height: 16),
        const Divider(height: 1, color: AppColors.gray2),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: NText('کل جعبه ${faNum(box.total)} کارت', size: 12.5, weight: 800, color: const Color(0xFF4A4A52), maxLines: 1)),
          NText('یاد گرفتی ${faNum(box.learned)}', size: 12.5, weight: 800, color: const Color(0xFF4A4A52), maxLines: 1),
        ]),
        const SizedBox(height: 8),
        _ProgressSegments(levels: box.levels),
      ]);
    }
    return GestureDetector(
      onTap: () => _openBox(context),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFFDFDFE),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: const Color(0xFFEEEFF3)),
        ),
        child: body,
      ),
    );
  }
}

class _Streak extends StatelessWidget {
  const _Streak({required this.days});

  final int days;

  @override
  Widget build(BuildContext context) {
    return NPill('${faNum(days)} روز', icon: SolarIconsBold.fire, background: const Color(0xFFFDEEE9), color: const Color(0xFFB8320F));
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text, this.icon = SolarIconsOutline.lightbulb});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(18)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 3), child: Icon(icon, size: 17, color: AppColors.secondary)),
        const SizedBox(width: 8),
        Expanded(child: NText(text, size: 12.5, weight: 600, color: const Color(0xFF4A4A52), height: 1.8)),
      ]),
    );
  }
}

/// Where the cards are: still new (grey), on their way (lavender), learned
/// (green).
class _ProgressSegments extends StatelessWidget {
  const _ProgressSegments({required this.levels});

  final List<int> levels;

  @override
  Widget build(BuildContext context) {
    final fresh = levels.isNotEmpty ? levels[0] : 0;
    final middle = levels.length >= 4 ? levels[1] + levels[2] + levels[3] : 0;
    final learned = levels.length >= 5 ? levels[4] : 0;
    final parts = [(learned, AppColors.success), (middle, const Color(0xFFBCC6F5)), (fresh, AppColors.gray2)];
    return Row(children: [
      for (final (n, color) in parts)
        if (n > 0)
          Expanded(
            flex: n,
            child: Container(
              height: 8,
              margin: const EdgeInsetsDirectional.only(end: 3),
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(9)),
            ),
          ),
    ]);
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
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: Color(0x1FFFFFFF), shape: BoxShape.circle),
              child: const BoxIcon(color: Colors.white, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const NText('مرور امروز', size: 16, weight: 900, color: Colors.white),
                  NText(
                    due == 0
                        ? (box.reviewedToday > 0 ? 'امروز همه رو مرور کردی' : 'امروز کارتی نداری')
                        : '${faNum(due)} کارت، حدود ${faNum(box.minutesToday)} دقیقه',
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

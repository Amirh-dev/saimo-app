import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simo_learn/features/notes/binders.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/features/notes/reading_spots.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_sheets.dart';
import 'package:simo_learn/presentation/screens/notes/pastel_cover.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:solar_icons/solar_icons.dart';

/// What the binder page asks the shelf to do; the shelf reloads afterwards
/// and pushes the new binders through [BinderScreen.binders].
class BinderActions {
  const BinderActions({
    required this.openOwn,
    required this.openBought,
    required this.write,
    required this.ownActions,
    required this.addTopics,
    required this.reload,
    required this.deleteNotes,
    required this.review,
  });

  /// Today's cards of [noteIds] together; [title] names them at the end.
  final Future<void> Function(List<String> noteIds, String title) review;

  final Future<void> Function(OwnNote note) openOwn;
  final Future<void> Function(StoreNote note) openBought;

  /// A new note, in [subject] ('' = no binder); [chapter] null: the sheet
  /// offers the binder's chapters, the one written in last chosen.
  final Future<void> Function({String? subject, String? chapter}) write;

  /// A long press on an own note (edit, name, subject and chapter, delete).
  final Future<void> Function(OwnNote note, BuildContext from) ownActions;

  /// Names topics to write later: in [chapter], or in a new chapter when
  /// null.
  final Future<void> Function(String subject, String? chapter, BuildContext from) addTopics;

  /// Asks the server for the binders again (after a chapter changed).
  final Future<void> Function() reload;

  /// Deletes [notes] with an undo card on [from] saying [title].
  final void Function(List<OwnNote> notes, BuildContext from, String title) deleteNotes;
}

// ---------------------------------------------------------------------------
// The binder on the shelf

/// A subject's binder: a cover in the subject's pastel with a tab on its
/// edge for each chapter. A loose binder is «بقیه».
class BinderBook extends StatelessWidget {
  const BinderBook({super.key, required this.binder, required this.onTap, this.onLongPress});

  final Binder binder;
  final VoidCallback onTap;

  /// Rename or delete; null for «بقیه».
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final chapters = binder.namedChapters;
    final pending = binder.pendingCount, written = binder.count - pending;
    final sub = switch ((written, pending)) {
      (_, 0) => '${faNum(written)} جزوه',
      (0, _) => '${faNum(pending)} مونده',
      _ => '${faNum(written)} جزوه، ${faNum(pending)} مونده',
    };
    final label = binder.loose ? 'بقیه' : binder.label;
    return Semantics(
      button: true,
      label: binder.loose ? 'بقیه جزوه‌ها' : 'دفتر $label',
      onLongPressHint: onLongPress == null ? null : 'تغییر اسم یا پاک کردن',
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        behavior: HitTestBehavior.opaque,
        child: LayoutBuilder(builder: (context, c) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Stack(clipBehavior: Clip.none, children: [
              BinderCover(label: label, loose: binder.loose, tabs: chapters, width: c.maxWidth),
              // The binder holding the note read last.
              ValueListenableBuilder<String?>(
                valueListenable: ReadingSpots.instance.lastNote,
                builder: (context, last, _) => last != null && binder.holds(last)
                    ? PositionedDirectional(top: -5, end: -5, child: ReadDot(key: ValueKey('binder-dot-${binder.key}'), size: 16))
                    : const SizedBox.shrink(),
              ),
            ]),
            const SizedBox(height: 8),
            NText(label, size: 12.5, weight: 800, align: TextAlign.center, maxLines: 2, height: 1.5),
            NText(sub, size: 11, weight: 600, color: AppColors.gray, align: TextAlign.center, maxLines: 1),
          ]);
        }),
      ),
    );
  }
}

class BinderCover extends StatelessWidget {
  const BinderCover({super.key, required this.label, this.loose = false, this.tabs = 0, required this.width, this.showLabel = true});

  final String label;
  final bool loose;
  final int tabs;
  final double width;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final key = placeKey(label);
    final design = PastelDesign.of(null, seed: key);
    final scene = nightScene(design, key);
    final tabW = width * 0.09, tabH = width * 0.15;
    final cover = loose
        ? Container(
            width: width,
            height: width * 4 / 3,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(width * 0.14),
              border: Border.all(color: AppColors.gray2, width: 1.5),
            ),
            child: Icon(SolarIconsOutline.folderOpen, size: width * 0.3, color: AppColors.gray),
          )
        : BookCover(cover: design.preset, title: showLabel ? label : '', subject: showLabel ? 'دفتر' : '', width: width, showLabel: showLabel, seed: key);
    return Stack(clipBehavior: Clip.none, children: [
      cover,
      // Chapter tabs stick out of the page edge, fading down the stack.
      for (var i = 0; i < tabs.clamp(0, 4); i++)
        Positioned(
          left: -tabW * 0.55,
          top: width * 0.14 + i * (tabH + width * 0.04),
          child: Container(
            width: tabW,
            height: tabH,
            decoration: BoxDecoration(
              color: scene.tab.withValues(alpha: 1 - i * 0.2),
              borderRadius: BorderRadius.horizontal(left: Radius.circular(tabW * 0.5)),
            ),
          ),
        ),
    ]);
  }
}

// ---------------------------------------------------------------------------
// Inside a binder

class BinderScreen extends StatefulWidget {
  const BinderScreen({super.key, required this.binderKey, required this.binders, required this.actions});

  /// [placeKey] of the subject; empty: «بقیه».
  final String binderKey;
  final ValueListenable<List<Binder>> binders;
  final BinderActions actions;

  @override
  State<BinderScreen> createState() => _BinderScreenState();
}

class _BinderScreenState extends State<BinderScreen> {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      // The store has the cards waiting today.
      listenable: Listenable.merge([widget.binders, NotesStore.instance]),
      builder: (context, _) {
        final all = widget.binders.value;
        final due = _dueByNote();
        Binder? binder;
        for (final b in all) {
          if (b.key == widget.binderKey) binder = b;
        }
        // Its last note moved away: the page is just empty.
        final b = binder ?? Binder('');
        final loose = widget.binderKey.isEmpty;
        final chapters = b.chapters;
        return NotesPage(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 40),
            children: [
              NotesTopBar(
                title: loose ? 'بقیه جزوه‌ها' : b.label,
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (!loose) ...[
                    _BarPill(key: const ValueKey('new-chapter'), label: 'فصل تازه', onTap: () => widget.actions.addTopics(b.label, null, context)),
                    const SizedBox(width: 8),
                  ],
                  _BarPill(key: const ValueKey('new-note'), label: 'جزوه', main: true, onTap: () => widget.actions.write(subject: b.label)),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                child: ValueListenableBuilder<String?>(
                  valueListenable: ReadingSpots.instance.lastNote,
                  builder: (context, last, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _Hero(binder: b, loose: loose, due: _dueIn(b, due), onReview: () => _review(b, due)),
                    for (final c in chapters) _chapter(b, c, due, last: last),
                  ]),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static Map<String, int> _dueByNote() {
    final out = <String, int>{};
    for (final n in NotesStore.instance.box.notes) {
      if (n.due > 0) out[n.noteId] = (out[n.noteId] ?? 0) + n.due;
    }
    return out;
  }

  static Iterable<String> _ids(Binder b) => [...b.own.map((n) => n.id), ...b.bought.map((n) => n.id)];

  static int _dueIn(Binder b, Map<String, int> due) => _ids(b).fold(0, (s, id) => s + (due[id] ?? 0));

  void _review(Binder b, Map<String, int> due) => widget.actions.review(
        [
          for (final id in _ids(b))
            if ((due[id] ?? 0) > 0) id
        ],
        b.loose ? 'بقیه جزوه‌ها' : 'دفتر ${b.label}',
      );

  Widget _chapter(Binder b, BinderChapter c, Map<String, int> due, {String? last}) {
    final rows = [
      for (final n in c.own)
        isPending(n)
            ? _PendingRow(note: n, onTap: () => widget.actions.openOwn(n), onLongPress: () => widget.actions.ownActions(n, context))
            : _OwnRow(note: n, due: due[n.id] ?? 0, last: n.id == last, onTap: () => widget.actions.openOwn(n), onLongPress: () => widget.actions.ownActions(n, context)),
      for (final n in c.bought) _BoughtRow(note: n, due: due[n.id] ?? 0, last: n.id == last, onTap: () => widget.actions.openBought(n)),
    ];
    final pending = c.pending.length;
    return _Card(
      // Notes without a chapter (bought ones) need no heading.
      header: c.name.isEmpty
          ? null
          : _CardHeader(
              title: c.name,
              counter: pending > 0 ? '${faNum(c.written)} از ${faNum(c.count)} نوشته شده' : '${faNum(c.count)} جزوه',
              onMore: b.loose || c.own.isEmpty ? null : () => _chapterMenu(b, c),
            ),
      children: rows,
    );
  }

  /// A chapter's «⋯»: rename, add topics, move, delete.
  Future<void> _chapterMenu(Binder b, BinderChapter c) async {
    if (NotesStore.instance.offline) {
      showReToast(context, 'آفلاینی؛ فعلاً فقط می‌تونی جزوه‌هات رو بخونی.', ReToastType.info);
      return;
    }
    final named = b.named;
    final at = named.indexOf(c);
    final cards = c.own.fold(0, (s, n) => s + n.cardCount);
    final action = await showChapterActionsSheet(
      context,
      name: c.name,
      topics: c.count,
      written: c.written,
      cards: cards,
      canUp: at > 0,
      canDown: at >= 0 && at < named.length - 1,
    );
    if (action == null || !mounted) return;
    switch (action) {
      case ChapterAction.rename:
        final name = await showRenameChapterSheet(context, name: c.name, others: [
          for (final o in named)
            if (o != c) o.name
        ]);
        if (name == null || !mounted) return;
        await _run(() async {
          final repo = NotesStore.instance.own!;
          for (final n in c.own) {
            await repo.setPlace(n.id, subject: n.subject, chapter: name);
          }
        });
      case ChapterAction.addTopics:
        await widget.actions.addTopics(b.label, c.name, context);
      case ChapterAction.up:
      case ChapterAction.down:
        HapticFeedback.selectionClick();
        final order = [...named];
        final to = action == ChapterAction.up ? at - 1 : at + 1;
        order
          ..removeAt(at)
          ..insert(to, c);
        await _run(() => NotesStore.instance.own!.setChapterOrder([for (final o in order) o.own]));
      case ChapterAction.delete:
        widget.actions.deleteNotes(c.own, context, 'فصل «${c.name}» پاک شد');
    }
  }

  /// Sends a chapter change, then reloads the binder; says so when it fails.
  Future<void> _run(Future<void> Function() change) async {
    try {
      if (NotesStore.instance.own == null) throw const OwnNoteException('');
      await change();
    } catch (e) {
      if (mounted) {
        showReToast(
            context, e is OwnNoteException && e.message.isNotEmpty ? 'برای این کار اپ رو به‌روز کن.' : 'تغییر فصل ناموفق بود. دوباره امتحان کن.', ReToastType.error);
      }
    }
    await widget.actions.reload();
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.binder, required this.loose, required this.due, required this.onReview});

  /// Cards of this binder waiting today.
  final int due;
  final VoidCallback onReview;

  final Binder binder;
  final bool loose;

  @override
  Widget build(BuildContext context) {
    final cards = binder.own.fold(0, (s, n) => s + n.cardCount);
    final chapters = binder.namedChapters;
    final pending = binder.pendingCount;
    final parts = [
      if (chapters > 0) '${faNum(chapters)} فصل',
      '${faNum(binder.count - pending)} جزوه',
      if (pending > 0) '${faNum(pending)} مانده',
      if (cards > 0) '${faNum(cards)} کارت',
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(24), boxShadow: notesSoftShadow),
      child: Column(children: [
        Row(children: [
          BinderCover(label: binder.label, loose: loose, tabs: loose ? 0 : chapters, width: 58, showLabel: false),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              NText(loose ? 'جزوه‌های بدون درس' : 'دفتر ${binder.label}', size: 16, weight: 1000, maxLines: 1),
              NText(parts.join('، '), size: 12, weight: 700, color: AppColors.gray, maxLines: 1),
              if (loose) ...[
                const SizedBox(height: 4),
                const NText('روی جزوه نگه دارید و «درس و فصل» را بزنید تا به دفترش برود.', size: 11.5, weight: 600, color: AppColors.gray, height: 1.7),
              ],
            ]),
          ),
        ]),
        if (due > 0) ...[
          const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider(color: AppColors.gray2, height: 1)),
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                NText('${faNum(due)} کارت برای مرور امروز', size: 14, weight: 900, maxLines: 1),
                // 15 seconds a card, as everywhere.
                NText('${loose ? 'فقط از همین جزوه‌ها' : 'فقط از همین دفتر'}، حدود ${faNum((due / 4).ceil())} دقیقه', size: 11.5, weight: 600, color: AppColors.gray, maxLines: 1),
              ]),
            ),
            const SizedBox(width: 10),
            Semantics(
              container: true,
              button: true,
              label: 'مرور کارت‌های این دفتر',
              excludeSemantics: true,
              child: GestureDetector(
                key: const ValueKey('binder-review'),
                onTap: onReview,
                child: Container(
                  height: 44,
                  padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 18, 0),
                  decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(100)),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [
                    Directionality(textDirection: TextDirection.ltr, child: Icon(Icons.play_arrow_rounded, size: 20, color: Colors.white)),
                    SizedBox(width: 6),
                    NText('مرور', size: 13.5, weight: 900, color: Colors.white, maxLines: 1),
                  ]),
                ),
              ),
            ),
          ]),
        ],
      ]),
    );
  }
}

/// «۴ کارت امروز» at the end of a note's row.
class _DuePill extends StatelessWidget {
  const _DuePill(this.due);

  final int due;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(100)),
        child: NText('${faNum(due)} کارت امروز', size: 11, weight: 900, color: AppColors.primary, maxLines: 1),
      );
}

class _Card extends StatelessWidget {
  const _Card({this.header, required this.children});

  final Widget? header;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: EdgeInsets.only(top: header == null ? 8 : 0, bottom: children.isEmpty ? 0 : 8),
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(22), boxShadow: notesSoftShadow),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [if (header != null) header!, ...children]),
    );
  }
}

class _CardHeader extends StatelessWidget {
  const _CardHeader({required this.title, required this.counter, this.onMore});

  final String title;
  final String counter;

  /// The chapter's «⋯»; null for chapters that can't change.
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(16, onMore == null ? 15 : 9, onMore == null ? 16 : 8, onMore == null ? 11 : 5),
      child: Row(children: [
        Expanded(child: NText(title, size: 14.5, weight: 1000, maxLines: 2, height: 1.5)),
        NText(counter, size: 11.5, weight: 800, color: AppColors.gray, maxLines: 1),
        if (onMore != null) ...[
          const SizedBox(width: 4),
          Semantics(
            button: true,
            label: 'گزینه‌های $title',
            excludeSemantics: true,
            child: GestureDetector(
              key: ValueKey('chapter-more-$title'),
              onTap: onMore,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(color: AppColors.gray1, shape: BoxShape.circle),
                  child: const Icon(Icons.more_horiz_rounded, size: 20, color: AppColors.black1),
                ),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.lead, required this.title, this.sub, this.trailing, this.onTap, this.onLongPress, this.faded = false});

  final Widget lead;
  final String title;
  final String? sub;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool faded;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: title,
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        behavior: HitTestBehavior.opaque,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
            child: Row(children: [
              lead,
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  NText(title, size: 13.5, weight: 800, color: faded ? AppColors.gray : AppColors.black1, maxLines: 2, height: 1.5),
                  if (sub != null) NText(sub!, size: 11, weight: 600, color: AppColors.gray, maxLines: 1),
                ]),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            ]),
          ),
        ),
      ),
    );
  }
}

class _OwnRow extends StatelessWidget {
  const _OwnRow({required this.note, required this.onTap, required this.onLongPress, this.due = 0, this.last = false});

  final int due;

  final OwnNote note;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  /// The note read last: an orange dot on its icon.
  final bool last;

  @override
  Widget build(BuildContext context) {
    return _Row(
      lead: _Dotted(on: last, child: const NoteIcon(Icons.description_outlined)),
      title: note.title,
      sub: note.cardCount > 0 ? '${faNum(note.cardCount)} کارت' : 'بدون کارت',
      trailing: due > 0 ? _DuePill(due) : null,
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }
}

/// [child] with the orange «read last» dot on its corner when [on].
class _Dotted extends StatelessWidget {
  const _Dotted({required this.on, required this.child});

  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) => on
      ? Stack(clipBehavior: Clip.none, children: [
          child,
          const PositionedDirectional(top: -4, end: -4, child: ReadDot(key: ValueKey('row-dot'), size: 13)),
        ])
      : child;
}

/// The orange dot that marks where the student stopped reading.
class ReadDot extends StatelessWidget {
  const ReadDot({super.key, this.size = 12, this.ring = AppColors.whiteSec});

  final double size;
  final Color ring;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: AppColors.primary, shape: BoxShape.circle, border: Border.all(color: ring, width: size > 12 ? 3 : 2.5)),
      );
}

class _BoughtRow extends StatelessWidget {
  const _BoughtRow({required this.note, required this.onTap, this.due = 0, this.last = false});

  final int due;

  final StoreNote note;
  final VoidCallback onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return _Row(lead: _Dotted(on: last, child: const NoteIcon(Icons.auto_stories_outlined)), title: note.title, sub: 'جزوه آماده', trailing: due > 0 ? _DuePill(due) : null, onTap: onTap);
  }
}

/// A note inside a binder: an icon in a small tile. Only the binder itself
/// wears a cover.
class NoteIcon extends StatelessWidget {
  const NoteIcon(this.icon, {super.key, this.outlined = false, this.size = 38});

  final IconData icon;
  final bool outlined;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: outlined ? null : AppColors.gray1,
        borderRadius: BorderRadius.circular(size * 0.3),
        border: outlined ? Border.all(color: AppColors.gray2, width: 1.5) : null,
      ),
      child: Icon(icon, size: size * 0.5, color: outlined ? AppColors.gray : AppColors.black1),
    );
  }
}

/// A topic only named so far: faded, with «نوشتن».
class _PendingRow extends StatelessWidget {
  const _PendingRow({required this.note, required this.onTap, required this.onLongPress});

  final OwnNote note;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    return _Row(
      lead: const NoteIcon(Icons.add_rounded, outlined: true),
      title: note.title,
      faded: true,
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(100)),
        child: const NText('نوشتن', size: 12, weight: 900, maxLines: 1),
      ),
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }
}

/// «+ جزوه» (dark) and «فصل تازه» in the binder's top bar.
class _BarPill extends StatelessWidget {
  const _BarPill({super.key, required this.label, required this.onTap, this.main = false});

  final String label;
  final bool main;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = main ? Colors.white : AppColors.black1;
    return Semantics(
      button: true,
      label: main ? 'جزوهٔ تازه در این دفتر' : label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 40,
          padding: EdgeInsetsDirectional.fromSTEB(main ? 10 : 14, 0, 14, 0),
          decoration: BoxDecoration(
            color: main ? AppColors.inverse : AppColors.white,
            borderRadius: BorderRadius.circular(100),
            border: main ? null : Border.all(color: AppColors.gray2, width: 1.5),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (main) ...[Icon(Icons.add_rounded, size: 18, color: ink), const SizedBox(width: 4)],
            NText(label, size: 12.5, weight: 900, color: ink, maxLines: 1),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Subject and chapter: typed freely, suggested like tags

/// A text field with suggestion chips under it. Tapping a chip fills the
/// field; tapping the chip that matches it clears the field. Anything typed
/// is fine.
class SuggestField extends StatelessWidget {
  const SuggestField({
    super.key,
    required this.label,
    required this.controller,
    required this.hint,
    required this.suggestions,
    required this.onChanged,
    this.optional = false,
    this.maxLength = 40,
  });

  final String label;
  final TextEditingController controller;
  final String hint;
  final List<PlaceChip> suggestions;
  final VoidCallback onChanged;
  final bool optional;
  final int maxLength;

  static const _maxChips = 10;

  @override
  Widget build(BuildContext context) {
    final current = placeKey(controller.text);
    final chips = suggestions.take(_maxChips).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        NText(label, size: 14, weight: 900, maxLines: 1),
        if (optional) ...[const SizedBox(width: 6), const NText('اختیاری', size: 11.5, weight: 700, color: AppColors.gray, maxLines: 1)],
      ]),
      const SizedBox(height: 6),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
        decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(18)),
        child: TextField(
          controller: controller,
          maxLength: maxLength,
          textDirection: TextDirection.rtl,
          style: Kit.style(size: 15, weight: 800, height: 1.6),
          decoration: InputDecoration(border: InputBorder.none, counterText: '', hintText: hint, hintStyle: Kit.style(size: 14, color: Kit.ghost, height: 1.6)),
          onChanged: (_) => onChanged(),
        ),
      ),
      if (chips.isNotEmpty) ...[
        const SizedBox(height: 8),
        Wrap(spacing: 7, runSpacing: 7, children: [
          for (final s in chips)
            _Chip(
              label: s.name,
              extra: s.extra,
              on: placeKey(s.name) == current,
              onTap: () {
                final on = placeKey(s.name) == current;
                controller.text = on ? '' : s.name;
                controller.selection = TextSelection.collapsed(offset: controller.text.length);
                onChanged();
              },
            ),
        ]),
      ],
    ]);
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.on, required this.onTap, this.extra = false});

  final String label;
  final bool on;
  final bool extra;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: on,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            // The admin's names are filled; the student's own are outlined.
            color: on ? AppColors.inverse : (extra ? AppColors.white : AppColors.gray1),
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: on ? AppColors.black1 : (extra ? AppColors.gray2 : AppColors.gray1), width: 1.2),
          ),
          child: Center(widthFactor: 1, child: NText(label, size: 12.5, weight: 800, color: on ? Colors.white : AppColors.black1, maxLines: 1)),
        ),
      ),
    );
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simo_learn/features/notes/binders.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/pastel_cover.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:solar_icons/solar_icons.dart';

/// What the binder page asks the shelf to do; the shelf reloads afterwards
/// and pushes the new binders through [BinderScreen.binders].
class BinderActions {
  const BinderActions({required this.openOwn, required this.openBought, required this.write, required this.ownActions});

  final Future<void> Function(OwnNote note) openOwn;
  final Future<void> Function(StoreNote note) openBought;

  /// A new note; [nodeId] and [title] start it at an empty topic.
  final Future<void> Function({String? nodeId, String? title}) write;

  /// A long press on an own note (edit, name, move, delete).
  final Future<void> Function(OwnNote note, BuildContext from) ownActions;
}

// ---------------------------------------------------------------------------
// The binder on the shelf

/// A subject's binder: a cover in the subject's pastel with a tab on its
/// edge for each chapter that has notes. A null [binder.subject] is «بقیه».
class BinderBook extends StatelessWidget {
  const BinderBook({super.key, required this.binder, required this.index, required this.onTap});

  final Binder binder;
  final CurriculumIndex index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final chapters = binder.subject == null ? 0 : binder.chapters(index);
    final sub = chapters > 0 ? '${faNum(binder.count)} جزوه، ${faNum(chapters)} فصل' : '${faNum(binder.count)} جزوه';
    return Semantics(
      button: true,
      label: binder.subject == null ? 'بقیه جزوه‌ها' : 'دفتر ${binder.label}',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: LayoutBuilder(builder: (context, c) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            BinderCover(label: binder.label, loose: binder.subject == null, tabs: chapters, width: c.maxWidth),
            const SizedBox(height: 8),
            NText(binder.label, size: 12.5, weight: 800, align: TextAlign.center, maxLines: 2, height: 1.5),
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
    final design = PastelDesign.of(null, seed: label);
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
        : BookCover(cover: design.preset, title: showLabel ? label : '', subject: showLabel ? 'دفتر' : '', width: width, showLabel: showLabel);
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
              color: Color.lerp(design.ink, design.fill, i * 0.22),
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
  const BinderScreen({super.key, required this.subjectId, required this.index, required this.binders, required this.actions});

  /// Null: «بقیه».
  final String? subjectId;
  final CurriculumIndex index;
  final ValueListenable<List<Binder>> binders;
  final BinderActions actions;

  @override
  State<BinderScreen> createState() => _BinderScreenState();
}

class _BinderScreenState extends State<BinderScreen> {
  /// Chapters opened or closed by hand; the rest start open when they hold
  /// notes.
  final _open = <String, bool>{};

  Binder? _find(List<Binder> all) {
    for (final b in all) {
      if (b.subject?.id == widget.subjectId) return b;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<Binder>>(
      valueListenable: widget.binders,
      builder: (context, all, _) {
        final subject = widget.index.node(widget.subjectId);
        final binder = _find(all) ?? Binder(subject: subject, label: subject == null ? 'بقیه' : widget.index.label(subject));
        final layout = binder.subject == null ? null : BinderLayout(widget.index, binder);
        return NotesPage(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 40),
            children: [
              NotesTopBar(
                title: binder.subject == null ? 'بقیه جزوه‌ها' : binder.label,
                trailing: binder.subject == null
                    ? null
                    : NRoundButton(icon: Icons.add_rounded, label: 'جزوه جدید', onTap: () => widget.actions.write(nodeId: binder.subject!.id)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _Hero(binder: binder, layout: layout),
                  if (layout == null)
                    _Card(children: [for (final row in _rows(binder.own, binder.bought)) row])
                  else ...[
                    if (layout.own.isNotEmpty || layout.bought.isNotEmpty)
                      _Card(header: const _CardHeader(title: 'کل کتاب'), children: _rows(layout.own, layout.bought)),
                    for (final c in layout.chapters) _chapter(c),
                  ],
                ]),
              ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _rows(List<OwnNote> own, List<StoreNote> bought) => [
        for (final n in own) _OwnRow(note: n, onTap: () => widget.actions.openOwn(n), onLongPress: () => widget.actions.ownActions(n, context)),
        for (final n in bought) _BoughtRow(note: n, onTap: () => widget.actions.openBought(n)),
      ];

  Widget _chapter(ChapterView c) {
    final open = _open[c.chapter.id] ?? c.count > 0;
    final total = c.topics.length;
    final counter = total > 0 ? '${faNum(c.filledTopics)} از ${faNum(total)}' : (c.count > 0 ? '${faNum(c.count)} جزوه' : 'خالی');
    return _Card(
      header: _CardHeader(
        title: c.chapter.title,
        counter: counter,
        open: open,
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _open[c.chapter.id] = !open);
        },
      ),
      children: !open
          ? const []
          : [
              ..._rows(c.own, c.bought),
              for (final t in c.topics)
                if (t.count == 0)
                  _EmptyTopicRow(title: t.topic.title, onWrite: () => widget.actions.write(nodeId: t.topic.id, title: t.topic.title))
                else
                  ..._rows(t.own, t.bought),
              // A chapter with no topics: write straight into it.
              if (c.topics.isEmpty && c.count == 0) _EmptyTopicRow(title: 'هنوز جزوه‌ای نداره', onWrite: () => widget.actions.write(nodeId: c.chapter.id)),
            ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.binder, required this.layout});

  final Binder binder;
  final BinderLayout? layout;

  @override
  Widget build(BuildContext context) {
    final l = layout;
    final cards = binder.own.fold(0, (s, n) => s + n.cardCount);
    final sub = cards > 0 ? '${faNum(binder.count)} جزوه، ${faNum(cards)} کارت' : '${faNum(binder.count)} جزوه';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(24), boxShadow: notesSoftShadow),
      child: Row(children: [
        BinderCover(label: binder.label, loose: binder.subject == null, tabs: binder.subject == null ? 0 : 2, width: 58, showLabel: false),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            NText(binder.subject == null ? 'جزوه‌های بدون دفتر' : 'دفتر ${binder.label}', size: 16, weight: 1000, maxLines: 1),
            NText(sub, size: 12, weight: 700, color: AppColors.gray, maxLines: 1),
            if (l != null && l.topics > 0) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: LinearProgressIndicator(
                  value: l.filledTopics / l.topics,
                  minHeight: 7,
                  backgroundColor: AppColors.gray1,
                  color: AppColors.black1,
                ),
              ),
              const SizedBox(height: 6),
              NText('${faNum(l.filledTopics)} مبحث از ${faNum(l.topics)} مبحث کتاب', size: 11.5, weight: 700, color: AppColors.gray, maxLines: 1),
            ] else if (binder.subject == null) ...[
              const SizedBox(height: 4),
              const NText('برای مرتب کردن، جزوه رو نگه دار و «بذارش تو دفتر» رو بزن.', size: 11.5, weight: 600, color: AppColors.gray, height: 1.7),
            ],
          ]),
        ),
      ]),
    );
  }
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
  const _CardHeader({required this.title, this.counter, this.open, this.onTap});

  final String title;
  final String? counter;
  final bool? open;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      expanded: open,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 15, 16, 11),
          child: Row(children: [
            Expanded(child: NText(title, size: 14.5, weight: 1000, maxLines: 2, height: 1.5)),
            if (counter != null) NText(counter!, size: 11.5, weight: 800, color: AppColors.gray, maxLines: 1),
            if (open != null) ...[
              const SizedBox(width: 4),
              AnimatedRotation(
                turns: open! ? 0.25 : 0,
                duration: const Duration(milliseconds: 160),
                child: const Icon(Icons.chevron_left_rounded, size: 22, color: AppColors.gray),
              ),
            ],
          ]),
        ),
      ),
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
          constraints: const BoxConstraints(minHeight: 56),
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
  const _OwnRow({required this.note, required this.onTap, required this.onLongPress});

  final OwnNote note;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    return _Row(
      lead: BookCover(cover: note.coverForView, title: note.title, width: 34, showLabel: false),
      title: note.title,
      sub: note.cardCount > 0 ? 'نوشته خودت، ${faNum(note.cardCount)} کارت' : 'نوشته خودت',
      trailing: const Icon(SolarIconsOutline.pen2, size: 17, color: AppColors.gray),
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }
}

class _BoughtRow extends StatelessWidget {
  const _BoughtRow({required this.note, required this.onTap});

  final StoreNote note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = note.progress;
    final String sub;
    if (p == null || !p.pretestDone) {
      sub = 'جزوه آماده، شروع نکردی';
    } else if (p.sectionCount > 0 && p.sectionsRead >= p.sectionCount) {
      sub = 'جزوه آماده، تموم شد';
    } else {
      sub = 'جزوه آماده، ${faNum(p.percent)}٪ خوندی';
    }
    return _Row(
      lead: BookCover(cover: note.coverUrl, title: note.title, width: 34, showLabel: false),
      title: note.title,
      sub: sub,
      onTap: onTap,
    );
  }
}

class _EmptyTopicRow extends StatelessWidget {
  const _EmptyTopicRow({required this.title, required this.onWrite});

  final String title;
  final VoidCallback onWrite;

  @override
  Widget build(BuildContext context) {
    return _Row(
      lead: Container(
        width: 34,
        height: 34 * 4 / 3,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.gray2, width: 1.5)),
        child: const Icon(Icons.add_rounded, size: 18, color: AppColors.gray),
      ),
      title: title,
      faded: true,
      onTap: onWrite,
      trailing: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(100)),
        child: const NText('بنویس', size: 12, weight: 900, maxLines: 1),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Picking a place: subject, chapter, topic

/// The three chip rows of the new-note sheet. Tapping a chosen chip again
/// lets it go (and everything under it); with nothing chosen the note is
/// not filed.
class PlacePicker extends StatelessWidget {
  const PlacePicker({super.key, required this.index, required this.place, required this.onChanged, this.filled = const {}});

  final CurriculumIndex index;
  final TreePlace? place;
  final ValueChanged<TreePlace?> onChanged;

  /// Nodes that already have a note: their chips get a tick.
  final Set<String> filled;

  @override
  Widget build(BuildContext context) {
    final p = place;
    final chapters = p == null ? const <CurriculumNode>[] : index.children(p.subject.id);
    final topics = p?.chapter == null ? const <CurriculumNode>[] : index.children(p!.chapter!.id);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const _Step(n: 1, label: 'کدوم درس؟'),
      _Chips(children: [
        for (final s in index.subjects)
          _Chip(
            label: index.label(s),
            on: p?.subject.id == s.id,
            onTap: () => onChanged(p?.subject.id == s.id ? null : TreePlace(subject: s)),
          ),
      ]),
      if (chapters.isNotEmpty) ...[
        const SizedBox(height: 14),
        const _Step(n: 2, label: 'کدوم فصل؟'),
        _Chips(children: [
          for (final (i, c) in chapters.indexed)
            _Chip(
              label: '${faNum(i + 1)}. ${c.title}',
              on: p!.chapter?.id == c.id,
              done: index.children(c.id).isEmpty && filled.contains(c.id),
              onTap: () => onChanged(TreePlace(subject: p.subject, chapter: p.chapter?.id == c.id ? null : c)),
            ),
        ]),
      ],
      if (topics.isNotEmpty) ...[
        const SizedBox(height: 14),
        const _Step(n: 3, label: 'کدوم مبحث؟'),
        _Chips(children: [
          for (final t in topics)
            _Chip(
              label: t.title,
              on: p!.topic?.id == t.id,
              done: filled.contains(t.id),
              onTap: () => onChanged(TreePlace(subject: p.subject, chapter: p.chapter, topic: p.topic?.id == t.id ? null : t)),
            ),
        ]),
      ],
    ]);
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.n, required this.label});

  final int n;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: AppColors.black1, shape: BoxShape.circle),
          child: NText(faNum(n), size: 11, weight: 900, color: Colors.white, maxLines: 1),
        ),
        const SizedBox(width: 8),
        NText(label, size: 14, weight: 900, maxLines: 1),
      ]),
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: children);
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.on, required this.onTap, this.done = false});

  final String label;
  final bool on;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: on,
      label: done ? '$label، نوشتی' : label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 15),
          decoration: BoxDecoration(color: on ? AppColors.black1 : AppColors.gray1, borderRadius: BorderRadius.circular(100)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            NText(label, size: 13, weight: 800, color: on ? Colors.white : (done ? AppColors.gray : AppColors.black1), maxLines: 1),
            if (done) ...[
              const SizedBox(width: 5),
              Icon(Icons.check_rounded, size: 16, color: on ? Colors.white : AppColors.success),
            ],
          ]),
        ),
      ),
    );
  }
}

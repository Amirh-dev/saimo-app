import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simo_learn/features/notes/binders.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/presentation/screens/notes/pastel_cover.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:solar_icons/solar_icons.dart';

/// What the binder page asks the shelf to do; the shelf reloads afterwards
/// and pushes the new binders through [BinderScreen.binders].
class BinderActions {
  const BinderActions({required this.openOwn, required this.openBought, required this.write, required this.ownActions, required this.addTopics});

  final Future<void> Function(OwnNote note) openOwn;
  final Future<void> Function(StoreNote note) openBought;

  /// A new note, starting in [subject] and [chapter].
  final Future<void> Function({String? subject, String? chapter}) write;

  /// A long press on an own note (edit, name, subject and chapter, delete).
  final Future<void> Function(OwnNote note, BuildContext from) ownActions;

  /// Names topics to write later: in [chapter], or in a new chapter when
  /// null.
  final Future<void> Function(String subject, String? chapter, BuildContext from) addTopics;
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
            BinderCover(label: label, loose: binder.loose, tabs: chapters, width: c.maxWidth),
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
    final design = PastelDesign.of(null, seed: placeKey(label));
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
  const BinderScreen({super.key, required this.binderKey, required this.binders, required this.actions});

  /// [placeKey] of the subject; empty: «بقیه».
  final String binderKey;
  final ValueListenable<List<Binder>> binders;
  final BinderActions actions;

  @override
  State<BinderScreen> createState() => _BinderScreenState();
}

class _BinderScreenState extends State<BinderScreen> {
  /// Chapters closed by hand.
  final _closed = <String>{};

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<Binder>>(
      valueListenable: widget.binders,
      builder: (context, all, _) {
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
                trailing: loose ? null : NRoundButton(icon: Icons.add_rounded, label: 'جزوه جدید', onTap: () => widget.actions.write(subject: b.label)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _Hero(binder: b, loose: loose),
                  if (b.next case final next?) _Next(note: next, onTap: () => widget.actions.openOwn(next)),
                  for (final c in chapters) _chapter(b, c, alone: chapters.length == 1 && c.name.isEmpty),
                  if (!loose) _NewChapter(onTap: () => widget.actions.addTopics(b.label, null, context)),
                ]),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _chapter(Binder b, BinderChapter c, {required bool alone}) {
    final key = placeKey(c.name);
    final open = alone || !_closed.contains(key);
    final rows = [
      for (final n in c.own)
        isPending(n)
            ? _PendingRow(note: n, onTap: () => widget.actions.openOwn(n), onLongPress: () => widget.actions.ownActions(n, context))
            : _OwnRow(note: n, onTap: () => widget.actions.openOwn(n), onLongPress: () => widget.actions.ownActions(n, context)),
      for (final n in c.bought) _BoughtRow(note: n, onTap: () => widget.actions.openBought(n)),
      if (!b.loose) _AddRow(onTap: () => widget.actions.addTopics(b.label, c.name, context)),
    ];
    final pending = c.pending.length;
    return _Card(
      // Only notes without a chapter: no header needed.
      header: alone
          ? null
          : _CardHeader(
              title: c.name.isEmpty ? 'بدون فصل' : c.name,
              counter: pending > 0 ? '${faNum(c.written)} از ${faNum(c.count)} نوشته شده' : '${faNum(c.count)} جزوه',
              open: open,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => open ? _closed.add(key) : _closed.remove(key));
              },
            ),
      children: open ? rows : const [],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.binder, required this.loose});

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
      if (pending > 0) '${faNum(pending)} مونده',
      if (cards > 0) '${faNum(cards)} کارت',
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(24), boxShadow: notesSoftShadow),
      child: Row(children: [
        BinderCover(label: binder.label, loose: loose, tabs: loose ? 0 : chapters, width: 58, showLabel: false),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            NText(loose ? 'جزوه‌های بدون درس' : 'دفتر ${binder.label}', size: 16, weight: 1000, maxLines: 1),
            NText(parts.join('، '), size: 12, weight: 700, color: AppColors.gray, maxLines: 1),
            if (loose) ...[
              const SizedBox(height: 4),
              const NText('جزوه رو نگه دار و «درس و فصل» رو بزن تا بره تو دفترش.', size: 11.5, weight: 600, color: AppColors.gray, height: 1.7),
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
  const _CardHeader({required this.title, required this.counter, required this.open, required this.onTap});

  final String title;
  final String counter;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      expanded: open,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 15, 16, 11),
          child: Row(children: [
            Expanded(child: NText(title, size: 14.5, weight: 1000, maxLines: 2, height: 1.5)),
            NText(counter, size: 11.5, weight: 800, color: AppColors.gray, maxLines: 1),
            const SizedBox(width: 4),
            AnimatedRotation(
              turns: open ? 0.25 : 0,
              duration: const Duration(milliseconds: 160),
              child: const Icon(Icons.chevron_left_rounded, size: 22, color: AppColors.gray),
            ),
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
  const _OwnRow({required this.note, required this.onTap, required this.onLongPress});

  final OwnNote note;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    return _Row(
      lead: const NoteIcon(Icons.description_outlined),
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
    return _Row(lead: const NoteIcon(Icons.auto_stories_outlined), title: note.title, sub: sub, onTap: onTap);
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

/// A topic only named so far: faded, with «بنویس».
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: AppColors.black1, borderRadius: BorderRadius.circular(100)),
        child: const NText('بنویس', size: 11.5, weight: 900, color: Colors.white, maxLines: 1),
      ),
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }
}

/// «بعدی»: the first topic still to write.
class _Next extends StatelessWidget {
  const _Next({required this.note, required this.onTap});

  final OwnNote note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'بعدی: ${note.title}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(top: 14),
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          decoration: BoxDecoration(color: AppColors.black1, borderRadius: BorderRadius.circular(20)),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                NText('بعدی: ${note.title}', size: 13.5, weight: 900, color: Colors.white, maxLines: 1),
                NText(note.chapter.isEmpty ? 'فقط اسمش رو نوشتی' : '${note.chapter}؛ فقط اسمش رو نوشتی',
                    size: 11, weight: 700, color: const Color(0xFFB9B9C4), maxLines: 1),
              ]),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(100)),
              child: const NText('بنویس', size: 12, weight: 1000, color: Colors.white, maxLines: 1),
            ),
          ]),
        ),
      ),
    );
  }
}

/// «فصل جدید» at the foot of a binder.
class _NewChapter extends StatelessWidget {
  const _NewChapter({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'فصل جدید',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: CustomPaint(
          painter: _DashedBorder(),
          child: Container(
            margin: const EdgeInsets.only(top: 14),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: const Row(children: [
              Icon(Icons.add_rounded, size: 22, color: AppColors.gray),
              SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  NText('فصل جدید', size: 13.5, weight: 900, color: AppColors.black1, maxLines: 1),
                  NText('اسمش و موضوع‌هاش رو بنویس', size: 11, weight: 700, color: AppColors.gray, maxLines: 1),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = RRect.fromRectAndRadius(Rect.fromLTWH(0.75, 14.75, size.width - 1.5, size.height - 15.5), const Radius.circular(22));
    final paint = Paint()
      ..color = AppColors.gray2
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final metric in (Path()..addRRect(rect)).computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _AddRow extends StatelessWidget {
  const _AddRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _Row(
      lead: const NoteIcon(Icons.add_rounded, outlined: true),
      title: 'موضوع به این فصل',
      faded: true,
      onTap: onTap,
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
            color: on ? AppColors.black1 : (extra ? AppColors.white : AppColors.gray1),
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: on ? AppColors.black1 : (extra ? AppColors.gray2 : AppColors.gray1), width: 1.2),
          ),
          child: Center(widthFactor: 1, child: NText(label, size: 12.5, weight: 800, color: on ? Colors.white : AppColors.black1, maxLines: 1)),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/presentation/screens/notes/note_test_screen.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/presentation/screens/notes/package_screens.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:solar_icons/solar_icons.dart';

// What can be looked at before buying a package or an exam set.

/// «قبل از خرید ببین»: free sections, a few questions and a few card fronts.
class SamplesBlock extends StatelessWidget {
  const SamplesBlock({super.key, required this.samples, required this.onSection, this.inPackage = true});

  final List<NoteSample> samples;

  /// Opens a free section of a lesson note.
  final void Function(NoteSample) onSection;

  /// Off on an exam set's own page, where its name is already on top.
  final bool inPackage;

  @override
  Widget build(BuildContext context) {
    final rows = samples.where((s) => s.sectionKey != null || s.questions.isNotEmpty).toList();
    final decks = samples.where((s) => s.cards.isNotEmpty).toList();
    if (rows.isEmpty && decks.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Padding(padding: EdgeInsets.fromLTRB(4, 22, 4, 10), child: NText('قبل از خرید ببین', size: 18, weight: 1000, maxLines: 1)),
      if (rows.isNotEmpty)
        NCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(children: [
            for (final s in rows)
              if (s.sectionKey != null)
                _SampleRow(
                  icon: SolarIconsBold.notebook,
                  fill: Kit.blue,
                  ink: Kit.blueInk,
                  title: s.sectionTitle.isEmpty ? s.title : s.sectionTitle,
                  sub: 'از «${s.title}»',
                  action: 'بخون',
                  onTap: () => onSection(s),
                )
              else
                _SampleRow(
                  icon: SolarIconsBold.clipboardCheck,
                  fill: Kit.mint,
                  ink: Kit.mintInk,
                  title: '${faNum(s.questions.length)} سوال نمونه',
                  sub: inPackage ? 'از «${s.title}»' : 'از ${faNum(s.total)} سوال این آزمون',
                  action: 'ببین',
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SampleQuestionsScreen(sample: s))),
                ),
          ]),
        ),
      for (final s in decks) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 10),
          child: NText('${faNum(s.cards.length)} کارت از «${s.title}»', size: 12.5, weight: 700, color: AppColors.gray, maxLines: 1),
        ),
        LayoutBuilder(builder: (context, box) {
          const gap = 12.0;
          final w = (box.maxWidth - gap * 2) / 3;
          return Wrap(spacing: gap, children: [
            for (final c in s.cards)
              CardThumb(card: PickedCard(s.noteId, c, packagePalette[4].$1, packagePalette[4].$2), width: w, height: w * 1.2, toggle: false),
          ]);
        }),
      ],
    ]);
  }
}

class _SampleRow extends StatelessWidget {
  const _SampleRow({
    required this.icon,
    required this.fill,
    required this.ink,
    required this.title,
    required this.sub,
    required this.action,
    required this.onTap,
  });

  final IconData icon;
  final Color fill;
  final Color ink;
  final String title;
  final String sub;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(13)),
                child: Icon(icon, size: 21, color: ink),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  NText(title, size: 14, weight: 900, maxLines: 1),
                  NText(sub, size: 12, weight: 600, color: AppColors.gray, maxLines: 1),
                ]),
              ),
              const SizedBox(width: 8),
              NPill(action, color: ink, background: fill),
            ]),
          ),
        ),
      );
}

/// An exam set's first questions, only to look at: no answers here.
class SampleQuestionsScreen extends StatelessWidget {
  const SampleQuestionsScreen({super.key, required this.sample});

  final NoteSample sample;

  @override
  Widget build(BuildContext context) => NotesPage(
        child: Column(children: [
          NotesTopBar(title: 'سوال‌های نمونه', subtitle: sample.title),
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 32), children: [
              for (var i = 0; i < sample.questions.length; i++) ...[
                _question(i, sample.questions[i]),
                const SizedBox(height: 24),
              ],
              NText(
                sample.total > sample.questions.length
                    ? 'این ${faNum(sample.questions.length)} تا از ${faNum(sample.total)} سوال آزمونه. بقیه‌ش، با جواب و راه‌حل، بعد از خرید باز می‌شه.'
                    : 'جواب و راه‌حل سوال‌ها بعد از خرید باز می‌شه.',
                size: 12.5,
                weight: 600,
                color: AppColors.gray,
                height: 1.9,
              ),
            ]),
          ),
        ]),
      );

  Widget _question(int i, NoteQuestion q) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        NCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              NText('سوال ${faNum(i + 1)}', size: 12, weight: 800, color: AppColors.gray, maxLines: 1),
              const SizedBox(width: 8),
              Expanded(child: NoteMetaPills(question: q)),
            ]),
            const SizedBox(height: 8),
            NText(q.text, size: 15, weight: 800, height: 1.9),
            if (q.imageUrl != null) ...[const SizedBox(height: 12), NoteImage(q.imageUrl!, height: 170)],
          ]),
        ),
        for (var o = 0; o < q.options.length; o++) ...[
          const SizedBox(height: 10),
          NoteOptionTile(index: o, option: q.options[o]),
        ],
      ]);
}

import 'package:flutter/material.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/presentation/screens/notes/note_test_screen.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/presentation/screens/notes/package_screens.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:solar_icons/solar_icons.dart';

// What can be looked at before buying a package or an exam set.

/// «قبل از خرید ببین»: free sections, a few questions and a few cards.
class SamplesBlock extends StatelessWidget {
  const SamplesBlock({super.key, required this.samples, this.cardSamples = const [], required this.onSection, this.inPackage = true});

  final List<NoteSample> samples;

  /// Whole cards of each deck; without them (an older server) the card fronts
  /// of [samples] are shown.
  final List<NoteSample> cardSamples;

  /// Opens a free section of a lesson note.
  final void Function(NoteSample) onSection;

  /// Off on an exam set's own page, where its name is already on top.
  final bool inPackage;

  @override
  Widget build(BuildContext context) {
    final rows = samples.where((s) => s.sectionKey != null || s.questions.isNotEmpty).toList();
    final decks = cardSamples.isNotEmpty ? const <NoteSample>[] : samples.where((s) => s.cards.isNotEmpty).toList();
    if (rows.isEmpty && decks.isEmpty && cardSamples.isEmpty) return const SizedBox.shrink();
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
      if (cardSamples.isNotEmpty) ...[
        if (rows.isNotEmpty) const SizedBox(height: 14),
        CardSamples(samples: cardSamples),
      ],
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

/// What tells the [samples] apart in their titles.
List<String> sampleNames(List<NoteSample> samples) => distinctNames([for (final s in samples) s.title]);

/// What tells [titles] like «… | فصل ۲ | …» apart: the parts between bars that
/// the others don't share.
List<String> distinctNames(List<String> titles) {
  List<String> parts(String t) => [for (final p in t.split('|')) if (p.trim().isNotEmpty) p.trim()];
  if (titles.length < 2) return titles;
  final shared = titles.map((t) => parts(t).toSet()).reduce((a, b) => a.intersection(b));
  return [
    for (final t in titles)
      if (parts(t).where((p) => !shared.contains(p)).join('، ') case final name) name.isEmpty ? t : name,
  ];
}

/// A few whole cards of each deck (one deck per chapter, usually): pick a
/// deck, swipe its cards, and tap one to turn it over in the gallery.
class CardSamples extends StatefulWidget {
  const CardSamples({super.key, required this.samples});

  final List<NoteSample> samples;

  @override
  State<CardSamples> createState() => _CardSamplesState();
}

class _CardSamplesState extends State<CardSamples> {
  int _deck = 0;

  @override
  Widget build(BuildContext context) {
    final samples = widget.samples;
    final names = sampleNames(samples);
    final at = _deck.clamp(0, samples.length - 1);
    // Every deck's cards in one run, so the gallery goes on to the next one.
    final all = <PickedCard>[];
    var start = 0;
    for (var i = 0; i < samples.length; i++) {
      if (i == at) start = all.length;
      final (fill, ink) = packagePalette[i % packagePalette.length];
      all.addAll([for (final c in samples[i].cards) PickedCard(samples[i].noteId, c, fill, ink)]);
    }
    final count = samples[at].cards.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
        child: NText(
          samples.length > 1
              ? 'از هر دسته چند تا کارت بازه. بزن روشون تا جوابشون رو هم ببینی.'
              : '${faNum(count)} کارت از ${faNum(samples[at].total)} تا بازه. بزن روشون تا جوابشون رو هم ببینی.',
          size: 12.5,
          weight: 600,
          color: Kit.muted,
          maxLines: 2,
          height: 1.8,
        ),
      ),
      if (samples.length > 1)
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: samples.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (context, i) => Semantics(
              button: true,
              selected: i == at,
              child: GestureDetector(
                onTap: () => setState(() => _deck = i),
                child: Container(
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(color: i == at ? AppColors.inverse : AppColors.whiteSec, borderRadius: BorderRadius.circular(100)),
                  child: NText(names[i], size: 12.5, weight: i == at ? 900 : 700, color: i == at ? AppColors.onDark : AppColors.black1, maxLines: 1),
                ),
              ),
            ),
          ),
        ),
      const SizedBox(height: 12),
      SizedBox(
        height: 170,
        child: ListView.separated(
          key: ValueKey(at),
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          itemCount: count,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (context, i) => Semantics(
            button: true,
            child: GestureDetector(
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CardGalleryScreen(cards: all, start: start + i, sample: true))),
              child: CardThumb(card: all[start + i], width: 138, height: 170, toggle: false),
            ),
          ),
        ),
      ),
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

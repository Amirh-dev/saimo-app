import 'package:flutter/material.dart';
import 'package:simo_learn/features/notes/deck_suggest.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_search.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/deck_picker.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/box_draw_screen.dart' show OcclusionPicture;
import 'package:simo_learn/presentation/screens/notes/own/own_sheets.dart' show showUndoBar;
import 'package:simo_learn/presentation/widgets/net_image.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';

// Cards as rows, for the search and a deck's own page: the question, the
// answer under it and the picture beside them.

String _questionOf(ReviewItem c) {
  final q = cardQuestion(c);
  if (q.isNotEmpty) return q;
  return c.kind == ReviewKind.occlusion ? 'نام جاهای پوشیده چیست؟' : 'کارت عکس‌دار';
}

/// Rows joined in one white card, a thin line between them.
class RowsCard extends StatelessWidget {
  const RowsCard({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(22), boxShadow: notesSoftShadow),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, c) in children.indexed) ...[
            if (i > 0) const Divider(height: 1, thickness: 1, indent: 14, endIndent: 14, color: ThemeColor(0xFFF0F0F4, 0xFF2A3152)),
            c,
          ],
        ]),
      );
}

class CardRow extends StatelessWidget {
  const CardRow({super.key, required this.card, required this.onTap, this.query = '', this.onLongPress, this.picked});
  final ReviewItem card;
  final String query;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// In a selection: whether this one is in it; null outside.
  final bool? picked;

  @override
  Widget build(BuildContext context) {
    final answer = cardAnswer(card);
    final image = card.frontImageUrl ?? card.backImageUrl;
    return Semantics(
      button: true,
      selected: picked,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
          child: Row(children: [
            if (picked != null) ...[
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: picked! ? AppColors.inverse : AppColors.whiteSec,
                  shape: BoxShape.circle,
                  border: Border.all(color: picked! ? AppColors.inverse : const ThemeColor(0xFFCFCFD8, 0xFF4A5378), width: 1.8),
                ),
                child: picked! ? const Icon(Icons.check_rounded, size: 16, color: AppColors.onDark) : null,
              ),
              const SizedBox(width: 12),
            ],
            if (image != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 56,
                  height: 56,
                  color: AppColors.gray1,
                  child: NetImage(image, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image_outlined, size: 22, color: AppColors.gray)),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                MarkedText(_questionOf(card), query: query, size: 14, weight: 800, maxLines: 3),
                if (answer.isNotEmpty) MarkedText(answer, query: query, size: 13, weight: 700, color: kRightInk, maxLines: 2),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

enum CardSheetAction { lesson, move }

/// A card's two sides; what the student chose under them.
Future<CardSheetAction?> showCardSheet(BuildContext context, ReviewItem c, {required bool canOpenLesson}) => showModalBottomSheet<CardSheetAction>(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      builder: (context) {
        Widget button(IconData icon, String label, CardSheetAction a) => Padding(
              padding: const EdgeInsets.only(top: 10),
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  shape: const StadiumBorder(),
                  side: const BorderSide(color: ThemeColor(0xFFDADDE3, 0xFF2A3152), width: 1.5),
                ),
                onPressed: () => Navigator.of(context).pop(a),
                icon: Icon(icon, size: 18, color: AppColors.black1),
                label: NText(label, size: 14, weight: 900, maxLines: 1),
              ),
            );
        final question = cardQuestionRaw(c), answer = cardAnswerRaw(c);
        final deck = cardDeckName(c);
        return Directionality(
          textDirection: TextDirection.rtl,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(
                child: Container(
                    width: 40,
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(9))),
              ),
              NText(deck.isEmpty ? 'فلش‌کارت' : deck, size: 12.5, weight: 800, color: AppColors.gray, maxLines: 1),
              const SizedBox(height: 10),
              if (c.kind == ReviewKind.occlusion && c.frontImageUrl != null) ...[
                OcclusionPicture(picture: NetImage(c.frontImageUrl!, fit: BoxFit.contain), masks: c.masks, open: true),
                const SizedBox(height: 8),
              ],
              if (question.isNotEmpty || (c.kind != ReviewKind.occlusion && c.frontImageUrl != null))
                _Side(label: 'سؤال', text: question, image: c.kind == ReviewKind.occlusion ? null : c.frontImageUrl, fill: const ThemeColor(0xFFF3F3F7, 0xFF141930)),
              const SizedBox(height: 8),
              if (answer.isNotEmpty || c.backImageUrl != null) _Side(label: 'جواب', text: answer, image: c.backImageUrl, fill: const ThemeColor(0xFFEAF6EE, 0xFF214042)),
              const SizedBox(height: 4),
              if (canOpenLesson) button(Icons.menu_book_rounded, 'رفتن به درسش', CardSheetAction.lesson),
              if (c.free) button(Icons.drive_file_move_outline, 'بردن به دستهٔ دیگر', CardSheetAction.move),
            ]),
          ),
        );
      },
    );

class _Side extends StatelessWidget {
  const _Side({required this.label, required this.text, required this.fill, this.image});
  final String label;
  final String text;
  final String? image;
  final Color fill;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          NText(label, size: 11.5, weight: 900, color: AppColors.gray, maxLines: 1),
          const SizedBox(height: 2),
          if (text.isNotEmpty) NText(text, size: 15, weight: 800),
          if (image != null) ...[const SizedBox(height: 8), NoteImage(image!, height: 150)],
        ]),
      );
}

/// Asks for a deck and moves the student's own [cards] to it, with an undo.
/// Returns the deck's name once they are there, else null.
Future<String?> moveCards(BuildContext context, List<ReviewItem> cards, {VoidCallback? onUndone}) async {
  final repo = NotesStore.instance.repository;
  final own = [
    for (final c in cards)
      if (c.free) c
  ];
  if (repo == null || own.isEmpty) return null;
  if (NotesStore.instance.offline) {
    showReToast(context, 'جابه‌جا کردن کارت‌ها به اینترنت نیاز دارد.', ReToastType.info);
    return null;
  }
  final from = {for (final c in own) c.subject.trim()};
  final recent = await RecentDecks.load();
  if (!context.mounted) return null;
  final to = await showDeckPicker(
    context,
    title: own.length == 1 ? 'به کدام دسته برود؟' : 'به کدام دسته بروند؟',
    decks: [
      for (final d in deckChoices(NotesStore.instance.box.notes, recent: recent))
        // Where they all are already is no place to move to.
        if (from.length > 1 || d.name != from.single) d
    ],
  );
  if (to == null || !context.mounted || (from.length == 1 && to == from.single)) return null;
  try {
    await repo.moveFreeCards([for (final c in own) c.id], to);
  } catch (e) {
    if (context.mounted) showReToast(context, errorText(e, 'جابه‌جایی ناموفق بود. دوباره امتحان کنید.'), ReToastType.error);
    return null;
  }
  await RecentDecks.used(to);
  NotesStore.instance.changed();
  if (!context.mounted) return to;
  final title = own.length == 1 ? 'کارت به «$to» رفت' : '${faNum(own.length)} کارت به «$to» رفت';
  // Cards without a deck can't be sent back to «no deck».
  if (from.contains('')) {
    showReToast(context, title, ReToastType.success);
    return to;
  }
  showUndoBar(context, title: title, action: 'برگرداندن', onAction: () => _undoMove(repo, own, onUndone));
  return to;
}

Future<void> _undoMove(NotesRepository repo, List<ReviewItem> cards, VoidCallback? onUndone) async {
  final by = <String, List<String>>{};
  for (final c in cards) {
    by.putIfAbsent(c.subject.trim(), () => []).add(c.id);
  }
  try {
    for (final e in by.entries) {
      await repo.moveFreeCards(e.value, e.key);
    }
  } catch (_) {
    // The list shows where they really are.
  }
  NotesStore.instance.changed();
  onUndone?.call();
}

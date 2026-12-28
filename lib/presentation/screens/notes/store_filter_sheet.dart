import 'package:flutter/material.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/widgets/re_button.dart';
import 'package:simo_learn/presentation/widgets/re_modal_bottom_sheet.dart';
import 'package:simo_learn/utils/_utils.dart';

/// Picks the store's tags (grade, major, chapter, type) from [tags]; null when
/// closed without choosing. Chapters show once a subject is picked, else there
/// are too many of them.
Future<Set<NoteTag>?> showStoreFilterSheet(BuildContext context, {required List<NoteTag> tags, required Set<NoteTag> picked, String? subject}) =>
    showReModalBottomSheet<Set<NoteTag>>(
      context: context,
      builder: (_) => _StoreFilterSheet(tags: tags, picked: picked, subject: subject),
    );

class _StoreFilterSheet extends StatefulWidget {
  const _StoreFilterSheet({required this.tags, required this.picked, this.subject});
  final List<NoteTag> tags;
  final Set<NoteTag> picked;
  final String? subject;

  @override
  State<_StoreFilterSheet> createState() => _StoreFilterSheetState();
}

class _StoreFilterSheetState extends State<_StoreFilterSheet> {
  late final _picked = {...widget.picked};

  void _toggle(NoteTag t) => setState(() => _picked.contains(t) ? _picked.remove(t) : _picked.add(t));

  @override
  Widget build(BuildContext context) {
    final needSubject = widget.subject == null && widget.tags.any((t) => t.kind == NoteTagKind.chapter);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
        decoration: const BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
        child: SafeArea(
          top: false,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: AppColors.dark4Color, borderRadius: BorderRadius.circular(100)))),
            const SizedBox(height: 14),
            Row(children: [
              const Expanded(child: NText('فیلتر', size: 18, weight: 1000, maxLines: 1)),
              if (_picked.isNotEmpty)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(_picked.clear),
                  child: const Padding(padding: EdgeInsets.all(6), child: NText('پاک کردن همه', size: 13, weight: 800, color: AppColors.gray, maxLines: 1)),
                ),
            ]),
            Flexible(
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 18), children: [
                for (final k in NoteTagKind.values)
                  if (k != NoteTagKind.subject)
                    if (widget.tags.where((t) => t.kind == k).toList() case final tags when tags.isNotEmpty) ...[
                      Padding(padding: const EdgeInsets.fromLTRB(2, 14, 2, 8), child: NText(k.label, size: 14, weight: 900, maxLines: 1)),
                      if (k == NoteTagKind.chapter && needSubject)
                        const NText('برای دیدن فصل‌ها، اول از بالای فروشگاه درستان را انتخاب کنید.', size: 12.5, weight: 600, color: AppColors.gray, height: 1.8)
                      else
                        Wrap(spacing: 8, runSpacing: 8, children: [for (final t in tags) _chip(t)]),
                    ],
              ]),
            ),
            ReButton(text: 'دیدن نتیجه', onPressed: () => Navigator.of(context).pop(_picked)),
          ]),
        ),
      ),
    );
  }

  Widget _chip(NoteTag t) {
    final on = _picked.contains(t);
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        onTap: () => _toggle(t),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
          decoration: BoxDecoration(color: on ? AppColors.inverse : AppColors.gray1, borderRadius: BorderRadius.circular(100)),
          child: NText(t.title, size: 13, weight: on ? 900 : 700, color: on ? Colors.white : AppColors.black1, maxLines: 1),
        ),
      ),
    );
  }
}

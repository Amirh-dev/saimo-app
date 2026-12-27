import 'package:flutter/material.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/widgets/re_button.dart';
import 'package:simo_learn/presentation/widgets/re_modal_bottom_sheet.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';

/// Reports a broken question to the Saimo team. The student gets no reply.
Future<void> showNoteReportSheet(BuildContext context, {required String noteId, required String questionKey}) async {
  final sent = await showReModalBottomSheet<bool>(
    context: context,
    builder: (_) => _ReportSheet(noteId: noteId, questionKey: questionKey),
  );
  if (sent == true && context.mounted) {
    showReToast(context, 'ممنون! تیم سایمو بررسیش می‌کنه.', ReToastType.success);
  }
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({required this.noteId, required this.questionKey});

  final String noteId;
  final String questionKey;

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  NoteReportReason? _reason;
  final _comment = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final repo = NotesStore.instance.repository;
    final reason = _reason;
    if (repo == null || reason == null) return;
    setState(() => _sending = true);
    try {
      await repo.report(widget.noteId, widget.questionKey, reason, _comment.text.trim());
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _sending = false);
      showReToast(context, errorText(error, 'فرستادن ناموفق بود. دوباره امتحان کن.'), ReToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontFamily: AppFonts.iranSansVar, fontVariations: AppFonts.fontVariations(600), fontSize: 14, color: AppColors.black1);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Container(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          decoration: const BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                    child: Container(width: 44, height: 5, decoration: BoxDecoration(color: AppColors.dark4Color, borderRadius: BorderRadius.circular(100)))),
                const SizedBox(height: 14),
                Row(children: [
                  const Expanded(child: NText('گزارش اشکال سوال', size: 18, weight: 900)),
                  NRoundButton(icon: Icons.close_rounded, label: 'بستن', background: AppColors.gray1, onTap: () => Navigator.of(context).pop()),
                ]),
                const SizedBox(height: 12),
                const NText('چه مشکلی داره؟', size: 13, weight: 600, color: AppColors.gray),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  textDirection: TextDirection.rtl,
                  children: [
                    for (final r in NoteReportReason.values)
                      GestureDetector(
                        onTap: () => setState(() => _reason = r),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          height: 38,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(color: _reason == r ? AppColors.inverse : AppColors.gray1, borderRadius: BorderRadius.circular(100)),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            if (_reason == r) ...[const Icon(Icons.check_rounded, size: 15, color: Colors.white), const SizedBox(width: 4)],
                            NText(r.label, size: 13, weight: _reason == r ? 800 : 600, color: _reason == r ? Colors.white : AppColors.black1, maxLines: 1),
                          ]),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                const NText('توضیح (اختیاری)', size: 13, weight: 600, color: AppColors.gray),
                const SizedBox(height: 6),
                TextField(
                  controller: _comment,
                  maxLines: 3,
                  maxLength: 500,
                  textDirection: TextDirection.rtl,
                  style: style,
                  cursorColor: AppColors.primary,
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'مثلا: تو کتاب درسی گفته ۲ ATP',
                    hintStyle: style.copyWith(color: AppColors.gray),
                    filled: true,
                    fillColor: AppColors.whiteSec,
                    contentPadding: const EdgeInsets.all(14),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: AppColors.gray2)),
                    focusedBorder:
                        OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: AppColors.primary, width: 1.4)),
                  ),
                ),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(child: ReButton(text: 'فرستادن', isLoading: _sending, onPressed: _reason == null ? null : _send)),
                  const SizedBox(width: 10),
                  SizedBox(
                      width: 110,
                      child: ReButton(text: 'لغو', background: AppColors.gray2, textColor: AppColors.black1, onPressed: () => Navigator.of(context).pop())),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

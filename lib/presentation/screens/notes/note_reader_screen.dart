import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/lesson/lesson_view.dart';
import 'package:simo_learn/presentation/screens/notes/note_detail_screen.dart';
import 'package:simo_learn/presentation/screens/notes/note_test_screen.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_sheets.dart';
import 'package:simo_learn/presentation/screens/notes/report_sheet.dart';
import 'package:simo_learn/presentation/widgets/re_button.dart';
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';

/// Reads one lesson page: a section of the note, or (with [directUrl]) the
/// prerequisites recap or a worked solution.
class NoteReaderScreen extends StatefulWidget {
  const NoteReaderScreen({super.key, required this.detail, this.sectionKey, this.directUrl, this.directTitle});

  final NoteDetail detail;
  final String? sectionKey;
  final String? directUrl;
  final String? directTitle;

  @override
  State<NoteReaderScreen> createState() => _NoteReaderScreenState();
}

class _NoteReaderScreenState extends State<NoteReaderScreen> {
  final _lesson = LessonViewController();
  String? _url;
  bool _failed = false;
  bool _loading = true;
  late String? _sectionKey = widget.sectionKey;

  NoteDetail get d => widget.detail;
  bool get _owned => d.note.owned;
  int get _index => d.sections.indexWhere((s) => s.key == _sectionKey);
  NoteSection? get _section => _index >= 0 ? d.sections[_index] : null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.directUrl != null) {
      setState(() => _url = widget.directUrl);
      return;
    }
    final repo = NotesStore.instance.repository;
    if (repo == null || _sectionKey == null) return;
    setState(() {
      _failed = false;
      _loading = true;
      _url = null;
    });
    try {
      final page = await repo.page(d.note.id, sectionKey: _sectionKey);
      if (mounted) setState(() => _url = page.url);
    } catch (error) {
      if (!mounted) return;
      setState(() => _failed = true);
      showReToast(context, errorText(error, 'این بخش باز نشد.'), ReToastType.error);
    }
  }

  void _goSection(String key) {
    final target = d.sections.where((s) => s.key == key).firstOrNull;
    if (target == null) return;
    if (target.locked && !(target.free)) {
      showReToast(context, _owned ? 'اول پیش‌آزمون رو بده.' : 'برای این بخش اول جزوه رو بخر.', ReToastType.info);
      return;
    }
    // The recap and worked solutions show a fixed page ([directUrl]); a link
    // from there to a section opens that section in its place.
    if (widget.directUrl != null) {
      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
        builder: (_) => NoteReaderScreen(detail: d, sectionKey: key),
      ));
      return;
    }
    setState(() => _sectionKey = key);
    _load();
  }

  Future<void> _onMessage(Map<String, dynamic> m) async {
    final repo = NotesStore.instance.repository;
    if (repo == null) return;
    switch (m['type']) {
      case 'add':
      case 'remove':
        final on = m['type'] == 'add';
        final kind = m['kind'] == 'question' ? 'question' : 'card';
        final key = m['key'] as String? ?? '';
        if (!_owned) {
          _lesson.setAdded(kind, key, !on);
          showReToast(context, 'برای ساختن جعبه‌ت اول جزوه رو بخر.', ReToastType.info);
          return;
        }
        try {
          await repo.setInBox(d.note.id, kind == 'question' ? ReviewSource.question : ReviewSource.card, key, on);
          NotesStore.instance.changed();
        } catch (_) {
          _lesson.setAdded(kind, key, !on);
          if (mounted) showReToast(context, 'کار ناموفق بود. دوباره امتحان کن.', ReToastType.error);
        }
      case 'copy':
        final key = m['key'] as String?;
        if (key == null || !_owned || !mounted) return;
        final note = await showCopyToOwnSheet(context, noteId: d.note.id, cardKey: key);
        if (note != null && mounted) showReToast(context, 'رفت ته «${note.title}».', ReToastType.success);
      case 'answer':
        if (!_owned) return;
        unawaited(repo.practiceAnswer(d.note.id, m['key'] as String? ?? '', m['answer']).catchError((Object _) => false));
      case 'report':
        final key = m['key'] as String?;
        if (key != null && mounted) unawaited(showNoteReportSheet(context, noteId: d.note.id, questionKey: key));
      case 'open':
        final key = m['section'] as String?;
        if (key != null) _goSection(key);
      case 'note':
        // <a data-note="<note id>"> in a page, e.g. the exams in «پیشنهاد ما».
        final id = m['id'] as String?;
        if (id != null && id.isNotEmpty && mounted) {
          unawaited(Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NoteDetailScreen(noteId: id))));
        }
      case 'read':
        final key = _sectionKey;
        if (_owned && key != null) unawaited(repo.markRead(d.note.id, key).catchError((Object _) {}));
    }
  }

  @override
  Widget build(BuildContext context) {
    final section = _section;
    final title = widget.directTitle ?? section?.title ?? '';
    return NotesPage(
      background: const ThemeColor(0xFFF5F5F9, 0xFF141930),
      bottom: widget.directUrl == null ? _bottom() : null,
      child: Column(
        children: [
          Container(
            decoration: const BoxDecoration(color: AppColors.whiteSec, boxShadow: [BoxShadow(color: Color(0x08000000), blurRadius: 16, offset: Offset(0, 6))]),
            child: Column(
              children: [
                NotesTopBar(
                  title: section != null ? '${faNum(_index + 1)}. $title' : title,
                  subtitle: d.note.title,
                  close: widget.directUrl != null,
                ),
                if (widget.directUrl == null && d.sections.length > 1)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: Row(children: [
                      for (var i = 0; i < d.sections.length; i++) ...[
                        if (i > 0) const SizedBox(width: 4),
                        Expanded(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            height: 4,
                            decoration: BoxDecoration(
                              color: i <= _index ? AppColors.inverse : AppColors.gray2,
                              borderRadius: BorderRadius.circular(100),
                            ),
                          ),
                        ),
                      ],
                    ]),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _failed
                ? NMessage(title: 'این بخش باز نشد', body: 'اینترنتت رو چک کن.', action: 'دوباره امتحان کن', onAction: _load)
                : _url == null
                    ? const Center(child: ReDotsLoader(color: AppColors.black1))
                    : Stack(children: [
                        Positioned.fill(
                          child: LessonView(
                            url: _url!,
                            controller: _lesson,
                            onMessage: _onMessage,
                            onLoaded: () {
                              if (mounted) setState(() => _loading = false);
                            },
                          ),
                        ),
                        if (_loading)
                          const Positioned.fill(
                            child: ColoredBox(color: ThemeColor(0xFFF5F5F9, 0xFF141930), child: Center(child: ReDotsLoader(color: AppColors.black1))),
                          ),
                      ]),
          ),
        ],
      ),
    );
  }

  Widget? _bottom() {
    final i = _index;
    if (i < 0) return null;
    final next = i + 1 < d.sections.length ? d.sections[i + 1] : null;
    final Widget main;
    if (next != null) {
      main = ReButton(text: 'بخش بعدی', onPressed: () => _goSection(next.key));
    } else if (_owned && d.examCount > 0) {
      main = ReButton(
        text: 'آزمون پایانی',
        onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
          builder: (_) => NoteTestScreen(detail: d, kind: NoteTestKind.exam),
        )),
      );
    } else {
      main = ReButton(text: 'تموم', onPressed: () => Navigator.of(context).pop());
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
      child: Row(children: [
        Expanded(child: main),
        if (i > 0) ...[
          const SizedBox(width: 10),
          SizedBox(
            width: 110,
            child: ReButton(text: 'قبلی', background: AppColors.gray2, textColor: AppColors.black1, onPressed: () => _goSection(d.sections[i - 1].key)),
          ),
        ],
      ]),
    );
  }
}

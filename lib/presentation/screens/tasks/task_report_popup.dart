import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simo_learn/core/global/global_data_model.dart';
import 'package:simo_learn/presentation/screens/tasks/tag_selection.dart';
import 'package:simo_learn/presentation/screens/tasks/task_form_widgets.dart';
import 'package:simo_learn/presentation/screens/tasks/task_mapping.dart';
import 'package:simo_learn/presentation/screens/tasks/tasks_api.dart';
import 'package:simo_learn/presentation/screens/tasks/weekly/plan_widgets.dart';
import 'package:simo_learn/presentation/widgets/_widgets.dart';
import 'package:simo_learn/presentation/widgets/app_page_transitions.dart';
import 'package:simo_learn/utils/_utils.dart';

/// Asks how a task went: a 1–5 self-rating and, optionally, a test's
/// question counts. [initial] prefills an earlier report. [onSubmit] saves it;
/// while it runs the popup waits, and if it throws the popup stays open with
/// the error so nothing typed is lost. [finishesTask] is true when saving
/// will also mark the task done. Resolves to the saved report, or null when
/// skipped.
Future<TaskReport?> showTaskReportPopup(
  BuildContext context, {
  required Future<void> Function(TaskReport report) onSubmit,
  TaskReport? initial,
  bool finishesTask = false,
  bool testTask = false,
}) {
  return showGeneralDialog<TaskReport>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'بستن',
    barrierColor: AppColors.scrim.withValues(alpha: 0.28),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (context, animation, secondary) => _TaskReportPopup(
      initial: initial,
      finishesTask: finishesTask,
      onSubmit: onSubmit,
      testTask: testTask,
    ),
    transitionBuilder: (context, animation, secondary, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: AppMotion.settle,
        reverseCurve: Curves.easeIn,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// What a free study session was, as the student names it after stopping:
/// a task title and its tags, as quick add picks them.
typedef FreeStudyDetails = ({String title, List<String> tags});

/// After a free study session: first what it was (a title and its tags, saved
/// by [onDetails] onto the session's task), then the usual report. One popup,
/// two steps; «بعداً» leaves the session as «مطالعه آزاد» and goes on to the
/// report. Resolves to the saved report, or null when that was skipped.
Future<TaskReport?> showFreeStudyPopup(
  BuildContext context, {
  required Duration studied,
  required Future<void> Function(FreeStudyDetails details) onDetails,
  required Future<void> Function(TaskReport report) onSubmit,
  Future<List<String>> Function(String title)? suggestTags,
  TagCatalog Function()? tagCatalog,
  bool testTask = false,
}) {
  return showGeneralDialog<TaskReport>(
    context: context,
    // A tap beside it must not lose what was typed.
    barrierDismissible: false,
    barrierLabel: 'بستن',
    barrierColor: AppColors.scrim.withValues(alpha: 0.28),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (context, animation, secondary) => _TaskReportPopup(
      initial: null,
      finishesTask: false,
      onSubmit: onSubmit,
      testTask: testTask,
      free: _FreeStudy(
        studied: studied,
        onDetails: onDetails,
        suggestTags: suggestTags,
        tagCatalog: tagCatalog,
      ),
    ),
    transitionBuilder: (context, animation, secondary, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: AppMotion.settle,
        reverseCurve: Curves.easeIn,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// A finished free session left unnamed, tapped in the task list: only the
/// «چی خوندی؟» step of [showFreeStudyPopup], no report. True when saved.
Future<bool> showNameFreeStudyPopup(
  BuildContext context, {
  required Duration studied,
  required Future<void> Function(FreeStudyDetails details) onDetails,
  Future<List<String>> Function(String title)? suggestTags,
  TagCatalog Function()? tagCatalog,
}) async {
  var saved = false;
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'بستن',
    barrierColor: AppColors.scrim.withValues(alpha: 0.28),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (context, animation, secondary) => _TaskReportPopup(
      initial: null,
      finishesTask: false,
      onSubmit: (_) async {},
      free: _FreeStudy(
        studied: studied,
        onDetails: (details) async {
          await onDetails(details);
          saved = true;
        },
        suggestTags: suggestTags,
        tagCatalog: tagCatalog,
        nameOnly: true,
      ),
    ),
    transitionBuilder: (context, animation, secondary, child) {
      final curved = CurvedAnimation(parent: animation, curve: AppMotion.settle, reverseCurve: Curves.easeIn);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(scale: Tween<double>(begin: 0.94, end: 1).animate(curved), child: child),
      );
    },
  );
  return saved;
}

class _FreeStudy {
  const _FreeStudy({
    required this.studied,
    required this.onDetails,
    required this.suggestTags,
    required this.tagCatalog,
    this.nameOnly = false,
  });

  /// Only naming: no step bar, no report; saving or «بعداً» closes it.
  final bool nameOnly;
  final Duration studied;
  final Future<void> Function(FreeStudyDetails details) onDetails;
  final Future<List<String>> Function(String title)? suggestTags;
  final TagCatalog Function()? tagCatalog;
}

/// «۴۷ دقیقه», «۱ ساعت», «۱ ساعت و ۲۰ دقیقه»; never under a minute.
String studiedLabel(Duration studied) {
  final minutes = studied.inMinutes < 1 ? 1 : studied.inMinutes;
  final h = minutes ~/ 60, m = minutes % 60;
  final text = h == 0
      ? '$m دقیقه'
      : m == 0
          ? '$h ساعت'
          : '$h ساعت و $m دقیقه';
  return convertToPersianNumbers(text);
}

class _TaskReportPopup extends StatefulWidget {
  const _TaskReportPopup({
    required this.initial,
    required this.finishesTask,
    required this.onSubmit,
    this.free,
    this.testTask = false,
  });

  /// A «تست و سوال» task: the question counts are asked straight away,
  /// with no «تست زدم» box to tick first.
  final bool testTask;

  final TaskReport? initial;
  final bool finishesTask;
  final Future<void> Function(TaskReport report) onSubmit;

  /// Set after a free study session: the popup first asks what it was.
  final _FreeStudy? free;

  @override
  State<_TaskReportPopup> createState() => _TaskReportPopupState();
}

class _TaskReportPopupState extends State<_TaskReportPopup> {
  late int? _rating = widget.initial?.rating;
  late bool _tookTest = widget.initial?.tookTest ?? widget.testTask;
  late final TextEditingController _total = TextEditingController(
    text: _digits(widget.initial?.totalQuestions),
  );
  late final TextEditingController _correct = TextEditingController(
    text: _digits(widget.initial?.correctAnswers),
  );
  late final TextEditingController _note =
      TextEditingController(text: widget.initial?.note ?? '');
  late bool _showNote = widget.initial?.note != null;
  bool _saving = false;
  String? _error;

  // The free study step: what the session was.
  late bool _naming = widget.free != null;
  final TextEditingController _title = TextEditingController();
  String? _titleError;
  int _titleErrorTick = 0;

  /// The title once saved, shown over the report.
  String? _named;
  late final TagSelection _tags = TagSelection(
    suggest: widget.free?.suggestTags,
    readCatalog: widget.free?.tagCatalog,
  );

  static String _digits(int? value) =>
      value == null ? '' : convertToPersianNumbers(value.toString());

  static int? _parse(TextEditingController controller) =>
      int.tryParse(convertToEnglishNumbers(controller.text.trim()));

  /// Correct answers as a share of the questions, once both make sense.
  double? get _accuracy {
    final total = _parse(_total);
    final correct = _parse(_correct);
    if (total == null || correct == null || total <= 0 || correct > total) {
      return null;
    }
    return correct / total;
  }

  @override
  void initState() {
    super.initState();
    _title.addListener(() {
      if (_titleError != null && _title.text.trim().isNotEmpty) {
        setState(() => _titleError = null);
      }
      _tags.titleChanged(_title.text);
    });
  }

  @override
  void dispose() {
    _total.dispose();
    _correct.dispose();
    _note.dispose();
    _title.dispose();
    _tags.dispose();
    super.dispose();
  }

  Future<void> _saveDetails() async {
    if (_saving) return;
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() {
        _titleError = 'بنویس چی خوندی، یا «بعداً» رو بزن.';
        _titleErrorTick++;
      });
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.free!
          .onDetails((title: title, tags: List.unmodifiable(_tags.selected)));
      if (!mounted) return;
      HapticFeedback.lightImpact();
      if (widget.free!.nameOnly) {
        Navigator.of(context).pop();
        return;
      }
      setState(() {
        _saving = false;
        _named = title;
        _naming = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = taskFailureMessage(
          error,
          fallback: 'ثبت مشخصات ناموفق بود. دوباره امتحان کن.',
        );
      });
    }
  }

  void _later() {
    FocusScope.of(context).unfocus();
    if (widget.free!.nameOnly) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _naming = false;
      _error = null;
    });
  }

  /// The report as entered, or why it cannot be saved yet.
  (TaskReport?, String?) _validate() {
    final rating = _rating;
    if (rating == null) return (null, 'به عملکردت در این تسک امتیاز بده.');
    final note = _note.text.trim().isEmpty ? null : _note.text.trim();
    if (!_tookTest) return (TaskReport(rating: rating, note: note), null);
    // Asked unasked on a test task: left empty, it is a report without counts.
    if (widget.testTask && _total.text.trim().isEmpty && _correct.text.trim().isEmpty) {
      return (TaskReport(rating: rating, note: note), null);
    }

    final total = _parse(_total);
    final correct = _parse(_correct);
    if (total == null || total <= 0) {
      return (null, 'تعداد کل سوالات را وارد کن.');
    }
    if (correct == null) return (null, 'تعداد پاسخ‌های صحیح را وارد کن.');
    if (correct > total) {
      return (null, 'پاسخ صحیح نمی‌تونه از کل سوال‌ها بیشتر باشه.');
    }
    return (
      TaskReport(
        rating: rating,
        totalQuestions: total,
        correctAnswers: correct,
        note: note,
      ),
      null,
    );
  }

  Future<void> _submit() async {
    if (_saving) return;
    final (report, error) = _validate();
    if (report == null) {
      setState(() => _error = error);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSubmit(report);
      if (mounted) Navigator.of(context).pop(report);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = taskFailureMessage(
          error,
          fallback: 'ثبت گزارش ناموفق بود. دوباره امتحان کن.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: EdgeInsets.only(bottom: keyboard),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Material(
                key: const ValueKey('task-report-popup'),
                color: AppColors.whiteSec,
                borderRadius: BorderRadius.circular(28),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SuccessHeader(
                        text: widget.free != null
                            ? '${studiedLabel(widget.free!.studied)} درس خوندی.'
                            : widget.finishesTask
                                ? 'با ثبت گزارش، تسک تموم می‌شه.'
                                : 'تسک تموم شد.',
                        subtitle: widget.free == null || widget.free!.nameOnly
                            ? null
                            : _named ?? 'به آمار امروزت اضافه شد.',
                      ),
                      if (widget.free?.nameOnly ?? false)
                        const _NameWarning().tMargin(10),
                      if (widget.free != null && !widget.free!.nameOnly)
                        _Steps(current: _naming ? 0 : 1).tMargin(14),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: _naming ? _buildDetails() : _buildReport(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Step one after free study: what it was, as quick add asks it.
  Widget _buildDetails() {
    return Column(
      key: const ValueKey('free-study-details'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TaskSectionLabel('چی خوندی؟'),
            TaskTextField(
              fieldKey: const ValueKey('free-study-title'),
              controller: _title,
              hint: 'مثلاً «حل تست حرکت‌شناسی»',
              textInputAction: TextInputAction.done,
              error: _titleError,
              errorTick: _titleErrorTick,
              onSubmitted: (_) => _saveDetails(),
            ),
            TagTitleHint(selection: _tags, keyPrefix: 'free-study'),
            TaskSectionLabel(
              'تگ‌ها',
              trailing: TagSuggestionStatus(
                  selection: _tags, keyPrefix: 'free-study'),
            ),
            TagSelectionChips(selection: _tags, keyPrefix: 'free-study'),
          ],
        ).hMargin(8),
        if (_error != null)
          ReText(
            _error!,
            key: const ValueKey('free-study-error'),
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: AppColors.errorColor,
            textAlign: TextAlign.center,
          ).tMargin(14).hMargin(16),
        const SizedBox(height: 24),
        _PopupButton(
          key: const ValueKey('free-study-save'),
          text: 'ثبت مشخصات',
          background: AppColors.secondary,
          textColor: AppColors.onDark,
          loading: _saving,
          onTap: _saveDetails,
        ).hMargin(8),
        const SizedBox(height: 10),
        _PopupButton(
          key: const ValueKey('free-study-later'),
          text: 'بعداً',
          background: AppColors.whiteSec,
          textColor: AppColors.black1,
          borderColor: AppColors.gray2,
          onTap: _saving ? null : _later,
        ).hMargin(8),
      ],
    );
  }

  Widget _buildReport() {
    return Column(
      key: const ValueKey('task-report-step'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: widget.free == null ? 24 : 32),
        _RatingCard(
          question: widget.free == null
              ? 'به عملکرد خودت در این تسک چه امتیازی می‌دی؟'
              : 'به تمرکزت تو این مطالعه چه امتیازی می‌دی؟',
          rating: _rating,
          onChanged: _saving
              ? null
              : (value) => setState(() {
                    _rating = value;
                    _error = null;
                  }),
        ).hMargin(8),
        const SizedBox(height: 20),
        if (widget.testTask)
          const _TestHeader().hMargin(8)
        else
        _TestCheckbox(
          checked: _tookTest,
          onTap: _saving
              ? null
              : () => setState(() {
                    _tookTest = !_tookTest;
                    _error = null;
                  }),
        ).hMargin(8),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _tookTest
              ? _TestFields(
                  total: _total,
                  correct: _correct,
                  enabled: !_saving,
                  accuracy: _accuracy,
                  // Rebuilds the live percentage too.
                  onChanged: () => setState(() => _error = null),
                ).tMargin(12).hMargin(8)
              : const SizedBox(width: double.infinity),
        ),
        _NoteField(
          controller: _note,
          expanded: _showNote,
          enabled: !_saving,
          onExpand: () => setState(() => _showNote = true),
        ).tMargin(14).hMargin(8),
        if (_error != null)
          ReText(
            _error!,
            key: const ValueKey('task-report-error'),
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: AppColors.errorColor,
            textAlign: TextAlign.center,
          ).tMargin(14).hMargin(16),
        const SizedBox(height: 24),
        _PopupButton(
          key: const ValueKey('task-report-submit'),
          text: 'ثبت گزارش',
          background: AppColors.secondary,
          textColor: AppColors.onDark,
          loading: _saving,
          onTap: _submit,
        ).hMargin(8),
        const SizedBox(height: 10),
        _PopupButton(
          key: const ValueKey('task-report-skip'),
          text: 'رد کردن',
          background: AppColors.whiteSec,
          textColor: AppColors.black1,
          borderColor: AppColors.gray2,
          onTap: _saving ? null : () => Navigator.of(context).pop(),
        ).hMargin(8),
      ],
    );
  }
}

/// Two short bars: which of the free study popup's steps this is.
class _Steps extends StatelessWidget {
  const _Steps({required this.current});

  final int current;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'مرحله‌ی ${convertToPersianNumbers('${current + 1}')} از ۲',
      excludeSemantics: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < 2; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: i == current ? 22 : 8,
              height: 6,
              decoration: BoxDecoration(
                color: i <= current ? AppColors.inverse : AppColors.gray2,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The green banner with a check badge sitting on its top edge.
class _SuccessHeader extends StatelessWidget {
  const _SuccessHeader({required this.text, this.subtitle});

  final String text;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 40, 16, 22),
          decoration: BoxDecoration(
            color: AppColors.success.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            children: [
              ReText(
                text,
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: AppColors.success,
                textAlign: TextAlign.center,
              ),
              if (subtitle != null)
                ReText(
                  subtitle!,
                  key: const ValueKey('task-report-subtitle'),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.black1.withValues(alpha: 0.6),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                ).tMargin(4),
            ],
          ),
        ),
        Positioned(
          top: -22,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.success,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.whiteSec, width: 3),
              boxShadow: [
                BoxShadow(
                  color: AppColors.success.withValues(alpha: 0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(Icons.check_rounded,
                size: 22, color: AppColors.onDark),
          ),
        ),
      ],
    );
  }
}

class _RatingCard extends StatelessWidget {
  const _RatingCard({
    required this.question,
    required this.rating,
    required this.onChanged,
  });

  final String question;

  final int? rating;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(14, 22, 14, 16),
          decoration: BoxDecoration(
            color: AppColors.simoCoin.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            children: [
              ReText(
                question,
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppColors.black1,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              // Ascending left to right, as in the design.
              Row(
                textDirection: TextDirection.ltr,
                children: [
                  for (var value = 1; value <= 5; value++) ...[
                    if (value > 1) const SizedBox(width: 8),
                    Expanded(
                      child: _RatingChip(
                        value: value,
                        selected: rating == value,
                        onTap:
                            onChanged == null ? null : () => onChanged!(value),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        Positioned(
          top: -12,
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: AppColors.inverse,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.star_rounded,
                size: 15, color: AppColors.onDark),
          ),
        ),
      ],
    );
  }
}

class _RatingChip extends StatelessWidget {
  const _RatingChip({
    required this.value,
    required this.selected,
    required this.onTap,
  });

  final int value;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'امتیاز ${convertToPersianNumbers('$value')}',
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('task-report-rating-$value'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: AspectRatio(
          aspectRatio: 1,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            alignment: Alignment.center,
            constraints: const BoxConstraints(maxWidth: 52, maxHeight: 52),
            decoration: BoxDecoration(
              color: selected ? AppColors.simoCoin : AppColors.whiteSec,
              shape: BoxShape.circle,
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: AppColors.simoCoin.withValues(alpha: 0.45),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ]
                  : null,
            ),
            child: ReText(
              convertToPersianNumbers('$value'),
              fontSize: selected ? 20 : 16,
              fontWeight: FontWeight.w900,
              color: selected ? AppColors.onLight : AppColors.black1,
            ),
          ),
        ),
      ),
    );
  }
}

class _TestCheckbox extends StatelessWidget {
  const _TestCheckbox({required this.checked, required this.onTap});

  final bool checked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: checked,
      label: 'تست زدم',
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('task-report-took-test'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: AppColors.whiteSec,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: checked ? AppColors.primary : AppColors.gray2,
                  width: 1.4,
                ),
              ),
              child: checked
                  ? const Icon(Icons.check_rounded,
                      size: 18, color: AppColors.primary)
                  : null,
            ),
            const SizedBox(width: 10),
            const ReText(
              'تست زدم',
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.black1,
            ),
          ],
        ).vPadding(6),
      ),
    );
  }
}

class _TestFields extends StatelessWidget {
  const _TestFields({
    required this.total,
    required this.correct,
    required this.enabled,
    required this.accuracy,
    required this.onChanged,
  });

  final TextEditingController total;
  final TextEditingController correct;
  final bool enabled;
  final double? accuracy;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.gray2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _field(
            key: const ValueKey('task-report-total'),
            label: 'تعداد کل سوالات',
            placeholder: 'تعداد کل سوالات',
            controller: total,
            action: TextInputAction.next,
          ),
          const SizedBox(height: 16),
          _field(
            key: const ValueKey('task-report-correct'),
            label: 'پاسخ صحیح',
            placeholder: 'مثلاً ۹۰',
            controller: correct,
            action: TextInputAction.done,
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            child: accuracy == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: _AccuracyBar(accuracy: accuracy!),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _field({
    required Key key,
    required String label,
    required String placeholder,
    required TextEditingController controller,
    required TextInputAction action,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ReText(
          label,
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: AppColors.black1,
        ).rMargin(6).bMargin(8),
        ReTextField(
          key: key,
          controller: controller,
          placeholder: placeholder,
          isEnabled: enabled,
          keyboardType: TextInputType.number,
          textInputAction: action,
          maxLength: 4,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩]')),
            const PersianDigitsInputFormatter(),
          ],
          onChanged: (_) => onChanged(),
        ),
      ],
    );
  }
}

/// An optional note: a small link until tapped, then a multiline field.
class _NoteField extends StatelessWidget {
  const _NoteField({
    required this.controller,
    required this.expanded,
    required this.enabled,
    required this.onExpand,
  });

  final TextEditingController controller;
  final bool expanded;
  final bool enabled;
  final VoidCallback onExpand;

  /// Matches the server's limit on a report note.
  static const int maxLength = 500;

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: expanded
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ReText(
                  'یادداشت',
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppColors.black1,
                ).rMargin(6).bMargin(8),
                ReTextField(
                  key: const ValueKey('task-report-note'),
                  controller: controller,
                  placeholder: 'چی سخت بود؟ دفعه‌ی بعد چی کار می‌کنی؟',
                  isEnabled: enabled,
                  autofocus: controller.text.isEmpty,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  maxLines: 3,
                  height: 108,
                  maxLength: maxLength,
                  borderRadius: 24,
                ),
              ],
            )
          : Align(
              alignment: AlignmentDirectional.centerStart,
              child: GestureDetector(
                key: const ValueKey('task-report-add-note'),
                behavior: HitTestBehavior.opaque,
                onTap: enabled ? onExpand : null,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_rounded, size: 18, color: AppColors.black1),
                    SizedBox(width: 6),
                    ReText(
                      'افزودن یادداشت',
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.black1,
                    ),
                    SizedBox(width: 6),
                    ReText(
                      '(اختیاری)',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.gray,
                    ),
                  ],
                ).vPadding(6),
              ),
            ),
    );
  }
}

/// "درصد پاسخ صحیح ۸۴٪" over a thin green bar.
class _AccuracyBar extends StatelessWidget {
  const _AccuracyBar({required this.accuracy});

  final double accuracy;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('task-report-accuracy'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const ReText(
              'درصد پاسخ صحیح',
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.gray,
            ),
            const Spacer(),
            ReText(
              formatPercent(accuracy),
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: AppColors.success,
            ),
          ],
        ).hMargin(6),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(100),
          child: LinearProgressIndicator(
            value: accuracy,
            minHeight: 6,
            backgroundColor: AppColors.gray2,
            valueColor: const AlwaysStoppedAnimation(AppColors.success),
          ),
        ),
      ],
    );
  }
}

/// [share] (0–1) as a whole Persian percentage: ۸۴٪.
String formatPercent(double share) =>
    '${convertToPersianNumbers((share * 100).round().toString())}٪';

class _PopupButton extends StatelessWidget {
  const _PopupButton({
    super.key,
    required this.text,
    required this.background,
    required this.textColor,
    required this.onTap,
    this.borderColor,
    this.loading = false,
  });

  final String text;
  final Color background;
  final Color textColor;
  final Color? borderColor;
  final VoidCallback? onTap;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: text,
      excludeSemantics: true,
      child: PressScale(
        onTap: loading ? null : onTap,
        child: Container(
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(100),
            border:
                borderColor == null ? null : Border.all(color: borderColor!),
          ),
          child: loading
              ? SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: textColor,
                  ),
                )
              : ReText(
                  text,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: textColor,
                ),
        ),
      ),
    );
  }
}

/// Why an unnamed session should be named, as a soft pastel warning (the
/// same butter yellow the task list marks it with).
class _NameWarning extends StatelessWidget {
  const _NameWarning();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('free-study-name-warning'),
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      decoration: BoxDecoration(
        color: const ThemeColor(0xFFFFF6DE, 0xFF473B36),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const ThemeColor(0xFFFBE7B5, 0xFF6F5134)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(color: ThemeColor(0xFFFFE6A8, 0xFF534135), shape: BoxShape.circle),
            child: const Icon(Icons.priority_high_rounded, size: 18, color: ThemeColor(0xFFC98A2B, 0xFFE6C189)),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: ReText(
              'بگو چی بوده تا توی آمار و برنامه‌ت معلوم باشه.',
              textAlign: TextAlign.right,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: ThemeColor(0xFF8C6A33, 0xFFD9BF96),
              maxLines: 2,
              overflow: TextOverflow.visible,
            ),
          ),
        ],
      ),
    );
  }
}

/// Over the question counts of a «تست و سوال» task, in place of the box.
class _TestHeader extends StatelessWidget {
  const _TestHeader();

  @override
  Widget build(BuildContext context) {
    return const Row(
      key: ValueKey('task-report-test-header'),
      textDirection: TextDirection.rtl,
      children: [
        Icon(Icons.fact_check_outlined, size: 20, color: AppColors.black1),
        SizedBox(width: 8),
        ReText('چند تا تست زدی؟', fontSize: 14, fontWeight: FontWeight.w900, color: AppColors.black1),
        Spacer(),
        ReText('(اختیاری)', fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.gray),
      ],
    );
  }
}

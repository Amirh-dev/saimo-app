// The student's own review of their counselor: one review per counselor,
// written or edited whenever they like, from the counselor chat's header,
// a twice-only card in that chat, and the counselor's page.

import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/presentation/screens/consultants/consultant_models.dart';
import 'package:simo_learn/presentation/screens/consultants/consultant_repository.dart';
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:simo_learn/utils/jalali_text.dart';

const Color _ink = AppColors.black1;
const Color _faint = Color(0xFF8B8B91);
const Color _star = AppColors.simoCoin;
const Color _starSoft = ThemeColor(0xFFFBF3DF, 0xFF483B36);
const Color _page = ThemeColor(0xFFF4F5F8, 0xFF141930);
const Color _line = ThemeColor(0xFFEBECF0, 0xFF2A3152);

/// Public comment limit; the server allows the same.
const int kReviewCommentMax = 300;

/// Ready-made problems offered with a score of 1 or 2 (team only).
const List<String> kReviewIssues = [
  'دیر جواب می‌ده',
  'برنامه سنگینه',
  'گزارشم رو نمی‌بینه',
  'برنامه به درسم نمی‌خوره',
];

/// One word for each score, under the stars.
String reviewScoreWord(int score) => switch (score) {
      1 => 'خیلی بد بود',
      2 => 'راضی نبودم',
      3 => 'معمولی بود',
      4 => 'خوب بود',
      5 => 'عالی بود',
      _ => '',
    };

/// Loads and keeps the student's review of one counselor.
class MyReviewController extends ChangeNotifier {
  MyReviewController(
      {required this.repository, required this.counselorProfileID});

  final ConsultantRepository repository;
  final String counselorProfileID;

  MyCounselorReview? _state;
  MyCounselorReview? get state => _state;

  CounselorReview? get review => _state?.review;
  bool get canReview => _state?.canReview ?? false;

  bool _disposed = false;

  /// A failure leaves the review spot hidden; nothing else depends on it.
  Future<void> load() async {
    try {
      final state = await repository.fetchMyReview(counselorProfileID);
      if (_disposed) return;
      _state = state;
      notifyListeners();
    } catch (_) {}
  }

  void saved(CounselorReview review) {
    _state = MyCounselorReview(review: review, canReview: true);
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Opens the review sheet; returns the saved review, or null when closed.
Future<CounselorReview?> showMyReviewSheet(
  BuildContext context, {
  required MyReviewController controller,
  required String counselorName,
  int? initialScore,
}) async {
  final saved = await showModalBottomSheet<CounselorReview>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: _ink.withValues(alpha: 0.32),
    builder: (_) => MyReviewSheet(
      repository: controller.repository,
      counselorProfileID: controller.counselorProfileID,
      counselorName: counselorName,
      existing: controller.review,
      initialScore: initialScore,
    ),
  );
  if (saved != null) controller.saved(saved);
  return saved;
}

class MyReviewSheet extends StatefulWidget {
  const MyReviewSheet({
    super.key,
    required this.repository,
    required this.counselorProfileID,
    required this.counselorName,
    this.existing,
    this.initialScore,
  });

  final ConsultantRepository repository;
  final String counselorProfileID;
  final String counselorName;
  final CounselorReview? existing;
  final int? initialScore;

  @override
  State<MyReviewSheet> createState() => _MyReviewSheetState();
}

class _MyReviewSheetState extends State<MyReviewSheet> {
  late int _score = widget.initialScore ?? widget.existing?.score ?? 0;
  late final _comment =
      TextEditingController(text: widget.existing?.comment ?? '');
  final _teamNote = TextEditingController();
  final Set<String> _issues = {};
  bool _saving = false;

  bool get _low => _score > 0 && _score <= 2;

  @override
  void dispose() {
    _comment.dispose();
    _teamNote.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_score == 0 || _saving) return;
    setState(() => _saving = true);
    try {
      final saved = await widget.repository.submitReview(
        counselorProfileID: widget.counselorProfileID,
        score: _score,
        comment: _comment.text.trim(),
        issues:
            _low ? kReviewIssues.where(_issues.contains).toList() : const [],
        teamNote: _teamNote.text.trim(),
      );
      if (!mounted) return;
      showReToast(context, 'نظرت ثبت شد. ممنون!', ReToastType.success);
      Navigator.of(context).pop(saved);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showReToast(
          context, 'ثبت نظر ناموفق بود. دوباره امتحان کن.', ReToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final nameLine = existing != null
        ? 'با نام «${existing.authorName}» نشون داده می‌شه'
        : 'با اسم کوچیکت و حرف اول فامیلیت نشون داده می‌شه';
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.92),
        decoration: const BoxDecoration(
          color: _page,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
              16,
              10,
              16,
              18 +
                  MediaQuery.viewInsetsOf(context).bottom +
                  MediaQuery.paddingOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                      color: const ThemeColor(0xFFD6D6DC, 0xFF2A3152),
                      borderRadius: BorderRadius.circular(5)),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ReText('نظرت دربارهٔ ${widget.counselorName}',
                            fontSize: 17,
                            fontWeight: 1000,
                            color: _ink,
                            textAlign: TextAlign.right,
                            maxLines: 2),
                        const SizedBox(height: 2),
                        ReText(nameLine,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _faint,
                            textAlign: TextAlign.right),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  _RoundButton(
                    key: const ValueKey('my-review-close'),
                    icon: Icons.close_rounded,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _Card(
                child: Column(
                  children: [
                    ReviewStars(
                      score: _score,
                      size: 50,
                      onPick: (score) => setState(() => _score = score),
                    ),
                    const SizedBox(height: 9),
                    ReText(
                      _score == 0
                          ? 'روی ستاره‌ها بزن'
                          : reviewScoreWord(_score),
                      fontSize: 13,
                      fontWeight: 1000,
                      color: _score >= 3 ? const ThemeColor(0xFFB58410, 0xFFF3D07C) : _faint,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              if (_low) ...[
                const SizedBox(height: 12),
                _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _Label('چی بهتر بشه؟',
                          hint: '(چند تا رو می‌تونی بزنی)'),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          for (final issue in kReviewIssues)
                            _Chip(
                              key: ValueKey('my-review-issue-$issue'),
                              label: issue,
                              selected: _issues.contains(issue),
                              onTap: () => setState(() {
                                if (!_issues.remove(issue)) _issues.add(issue);
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _Field(
                        key: const ValueKey('my-review-team-note'),
                        controller: _teamNote,
                        hint: 'اگه بخوای بیشتر توضیح بده...',
                        maxLength: 1000,
                        minLines: 2,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
                  decoration: BoxDecoration(
                      color: const ThemeColor(0xFFEEF1FD, 0xFF212B51),
                      borderRadius: BorderRadius.circular(18)),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.support_agent_rounded, size: 22, color: _ink),
                      SizedBox(width: 9),
                      Expanded(
                        child: ReText(
                          'تیم سایمو این رو می‌خونه و تا ۲۴ ساعت بهت پیام می‌ده. اگه بخوای، می‌تونی مشاورت رو هم عوض کنی.',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _ink,
                          textAlign: TextAlign.right,
                          lineHeight: 1.8,
                          overflow: TextOverflow.visible,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (_score > 0) ...[
                const SizedBox(height: 12),
                _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _Label('برای بقیهٔ دانش‌آموزها بنویس',
                          hint: '(اختیاری)'),
                      _Field(
                        key: const ValueKey('my-review-comment'),
                        controller: _comment,
                        hint: 'چی کمکت کرد؟ چی خوب بود؟',
                        maxLength: kReviewCommentMax,
                        minLines: 3,
                        showCounter: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _Label('حرفی فقط برای تیم سایمو',
                          hint: '(اختیاری)'),
                      _Field(
                        key: const ValueKey('my-review-team-note'),
                        controller: _teamNote,
                        hint: 'مشاور این رو نمی‌بینه...',
                        maxLength: 1000,
                        minLines: 2,
                      ),
                      const SizedBox(height: 9),
                      const Row(
                        children: [
                          Icon(Icons.lock_rounded, size: 15, color: _faint),
                          SizedBox(width: 6),
                          Expanded(
                            child: ReText(
                                'مشاور هیچ‌وقت نمی‌فهمه کدوم نظر مال توئه.',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: _faint,
                                textAlign: TextAlign.right),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              _MainButton(
                key: const ValueKey('my-review-save'),
                label: existing == null ? 'ثبت نظر' : 'ذخیرهٔ تغییرات',
                loading: _saving,
                onTap: _score == 0 ? null : _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Five stars; tapping one picks that score. Draws left to right.
class ReviewStars extends StatelessWidget {
  const ReviewStars(
      {super.key, required this.score, this.size = 42, this.onPick});

  final int score;
  final double size;
  final ValueChanged<int>? onPick;

  @override
  Widget build(BuildContext context) {
    return Row(
      textDirection: TextDirection.ltr,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 1; i <= 5; i++) ...[
          if (i > 1) SizedBox(width: size * 0.16),
          GestureDetector(
            key: ValueKey('review-star-$i'),
            onTap: onPick == null ? null : () => onPick!(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: i <= score ? _star : _page,
                shape: BoxShape.circle,
                boxShadow: i <= score
                    ? [
                        BoxShadow(
                            color: _star.withValues(alpha: 0.4),
                            blurRadius: 12,
                            offset: const Offset(0, 5))
                      ]
                    : null,
              ),
              child: Icon(Icons.star_rounded,
                  size: size * 0.56,
                  color: i <= score ? Colors.white : const ThemeColor(0xFFD6D6DC, 0xFF5B6384)),
            ),
          ),
        ],
      ],
    );
  }
}

/// The header pill in the counselor chat: «نظر بده», or «نظر تو ★۵».
class MyReviewHeaderButton extends StatelessWidget {
  const MyReviewHeaderButton(
      {super.key, required this.controller, required this.counselorName});

  final MyReviewController controller;
  final String counselorName;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final review = controller.review;
        if (!controller.canReview && review == null)
          return const SizedBox.shrink();
        return GestureDetector(
          key: const ValueKey('chat-my-review'),
          onTap: controller.canReview
              ? () => showMyReviewSheet(context,
                  controller: controller, counselorName: counselorName)
              : null,
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 11),
            decoration: BoxDecoration(
                color: _starSoft, borderRadius: BorderRadius.circular(100)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              textDirection: TextDirection.rtl,
              children: [
                const Icon(Icons.star_rounded, size: 16, color: _star),
                const SizedBox(width: 4),
                ReText(
                  review == null
                      ? 'نظر بده'
                      : 'نظر تو ${convertToPersianNumbers('${review.score}')}',
                  fontSize: 11.5,
                  fontWeight: 1000,
                  color: _ink,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Which twice-only prompt is due now, or null: one a week into the
/// counseling, one in its last 5 days.
String? reviewPromptStage(
    {required DateTime? start, required DateTime? end, required DateTime now}) {
  if (end != null && now.isAfter(end)) return null;
  if (end != null && end.difference(now) <= const Duration(days: 5))
    return 'end';
  if (start != null && now.difference(start) >= const Duration(days: 7))
    return 'week';
  return null;
}

/// The card in the counselor chat asking for a rating. Shows only while the
/// student has no review, once per stage; closing it hides it for good.
class MyReviewPromptCard extends StatefulWidget {
  const MyReviewPromptCard({
    super.key,
    required this.controller,
    required this.counselorName,
    required this.startDate,
    required this.endDate,
    this.now,
  });

  final MyReviewController controller;
  final String counselorName;
  final DateTime? startDate;
  final DateTime? endDate;

  /// Test seam.
  final DateTime? now;

  @override
  State<MyReviewPromptCard> createState() => _MyReviewPromptCardState();
}

class _MyReviewPromptCardState extends State<MyReviewPromptCard> {
  String? _stage;
  bool _dismissed = true;

  String get _key =>
      'review_prompt_${widget.controller.counselorProfileID}_${widget.startDate?.toUtc().toIso8601String() ?? ''}_$_stage';

  @override
  void initState() {
    super.initState();
    _stage = reviewPromptStage(
        start: widget.startDate,
        end: widget.endDate,
        now: widget.now ?? DateTime.now());
    if (_stage != null) _readDismissed();
  }

  Future<void> _readDismissed() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted) setState(() => _dismissed = prefs.getBool(_key) ?? false);
    } catch (_) {}
  }

  Future<void> _dismiss() async {
    setState(() => _dismissed = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, true);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        if (_stage == null || _dismissed || !c.canReview || c.review != null)
          return const SizedBox.shrink();
        final title = _stage == 'end'
            ? 'دوره‌ت با ${widget.counselorName} داره تموم می‌شه'
            : 'یک هفته با ${widget.counselorName} گذشت';
        return Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
          child: Container(
            key: const ValueKey('chat-review-prompt'),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            decoration: BoxDecoration(
              color: AppColors.whiteSec,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                    color: const Color(0xFF181C30).withValues(alpha: 0.07),
                    blurRadius: 20,
                    offset: const Offset(0, 6))
              ],
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: ReText(title,
                          fontSize: 14,
                          fontWeight: 1000,
                          color: _ink,
                          textAlign: TextAlign.right,
                          maxLines: 2),
                    ),
                    GestureDetector(
                      key: const ValueKey('chat-review-prompt-close'),
                      onTap: _dismiss,
                      behavior: HitTestBehavior.opaque,
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(Icons.close_rounded,
                            size: 18, color: ThemeColor(0xFFB5B5BC, 0xFF5B6384)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                const ReText(
                    'تا اینجا چقدر راضی بودی؟ بعداً هم می‌تونی عوضش کنی.',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _faint,
                    textAlign: TextAlign.right),
                const SizedBox(height: 12),
                ReviewStars(
                  score: 0,
                  size: 40,
                  onPick: (score) => showMyReviewSheet(
                    context,
                    controller: c,
                    counselorName: widget.counselorName,
                    initialScore: score,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// «نظر تو» on the counselor's page, above the other reviews: the student's
/// review with «ویرایش», or empty stars inviting one. Hidden for students
/// who never had this counselor.
class MyReviewCard extends StatelessWidget {
  const MyReviewCard(
      {super.key, required this.controller, required this.counselorName});

  final MyReviewController controller;
  final String counselorName;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final state = controller.state;
        if (state == null || !state.hadCounselor)
          return const SizedBox.shrink();
        final review = state.review;
        void open() => showMyReviewSheet(context,
            controller: controller, counselorName: counselorName);
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                key: const ValueKey('my-review-card'),
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
                decoration: BoxDecoration(
                  color: AppColors.whiteSec,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: const [
                    BoxShadow(color: ThemeColor(0xFFE6E7EC, 0xFF0A0D1A), offset: Offset(0, 5))
                  ],
                ),
                child: review == null
                    ? Column(
                        children: [
                          ReText(
                            state.canReview
                                ? 'تو هم نظر بده'
                                : 'از ${_persianDate(state.availableAt)} می‌تونی نظر بدی',
                            fontSize: 13,
                            fontWeight: 900,
                            color: state.canReview ? _ink : _faint,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 10),
                          ReviewStars(
                            score: 0,
                            size: 38,
                            onPick: state.canReview
                                ? (score) => showMyReviewSheet(context,
                                    controller: controller,
                                    counselorName: counselorName,
                                    initialScore: score)
                                : null,
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              _MiniStars(score: review.score),
                              const Spacer(),
                              if (state.canReview)
                                GestureDetector(
                                  key: const ValueKey('my-review-edit'),
                                  onTap: open,
                                  child: Container(
                                    height: 34,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                        color: AppColors.gray1,
                                        borderRadius:
                                            BorderRadius.circular(100)),
                                    child: const ReText('ویرایش',
                                        fontSize: 12,
                                        fontWeight: 1000,
                                        color: _ink),
                                  ),
                                ),
                            ],
                          ),
                          if (review.comment != null) ...[
                            const SizedBox(height: 9),
                            ReText(review.comment!,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _ink,
                                textAlign: TextAlign.right,
                                lineHeight: 1.8,
                                maxLines: null,
                                overflow: TextOverflow.visible),
                          ],
                          const SizedBox(height: 6),
                          ReText(
                            review.edited
                                ? '${_persianDate(review.createdAt)}، ویرایش‌شده'
                                : _persianDate(review.createdAt),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _faint,
                            textAlign: TextAlign.right,
                          ),
                        ],
                      ),
              ),
              Positioned(
                top: 0,
                right: 18,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 3),
                  decoration: BoxDecoration(
                      color: AppColors.inverse, borderRadius: BorderRadius.circular(100)),
                  child: const ReText('نظر تو',
                      fontSize: 11, fontWeight: 900, color: Colors.white),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

String _persianDate(DateTime? at) {
  if (at == null) return '';
  return JalaliText.dayMonth(Jalali.fromDateTime(at));
}

// --- small parts ---------------------------------------------------------------

class _MiniStars extends StatelessWidget {
  const _MiniStars({required this.score});
  final int score;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        textDirection: TextDirection.ltr,
        children: [
          for (var i = 1; i <= 5; i++)
            Icon(Icons.star_rounded,
                size: 18, color: i <= score ? _star : const ThemeColor(0xFFDCDCE1, 0xFF5B6384)),
        ],
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: AppColors.whiteSec,
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [
            BoxShadow(color: ThemeColor(0xFFE6E7EC, 0xFF0A0D1A), offset: Offset(0, 5))
          ],
        ),
        child: child,
      );
}

class _Label extends StatelessWidget {
  const _Label(this.text, {this.hint});
  final String text;
  final String? hint;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            ReText(text, fontSize: 13, fontWeight: 1000, color: _ink),
            if (hint != null) ...[
              const SizedBox(width: 6),
              ReText(hint!,
                  fontSize: 11.5, fontWeight: FontWeight.w600, color: _faint),
            ],
          ],
        ),
      );
}

class _Field extends StatelessWidget {
  const _Field({
    super.key,
    required this.controller,
    required this.hint,
    required this.maxLength,
    this.minLines = 2,
    this.showCounter = false,
  });

  final TextEditingController controller;
  final String hint;
  final int maxLength;
  final int minLines;
  final bool showCounter;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontFamily: AppFonts.iranSansVar,
      fontVariations: AppFonts.fontVariations(FontWeight.w600),
      fontSize: 13,
      height: 1.8,
      color: _ink,
    );
    return TextField(
      controller: controller,
      minLines: minLines,
      maxLines: 6,
      maxLength: maxLength,
      textDirection: TextDirection.rtl,
      style: style,
      buildCounter: (context,
              {required currentLength, required isFocused, maxLength}) =>
          showCounter
              ? Align(
                  alignment: Alignment.centerLeft,
                  child: ReText(
                    '${convertToPersianNumbers('$currentLength')} از ${convertToPersianNumbers('$maxLength')}',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _faint,
                  ),
                )
              : null,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: style.copyWith(color: const Color(0xFF9A9AA1)),
        isDense: true,
        contentPadding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: _line, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: _ink, width: 1.5),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(
      {super.key,
      required this.label,
      required this.selected,
      required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? AppColors.inverse : AppColors.whiteSec,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: selected ? AppColors.inverse : _line, width: 1.5),
          ),
          child: ReText(label,
              fontSize: 12.5,
              fontWeight: 900,
              color: selected ? Colors.white : _ink),
        ),
      );
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({super.key, required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
            color: AppColors.whiteSec,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(color: ThemeColor(0xFFE6E7EC, 0xFF0A0D1A), offset: Offset(0, 4))
            ],
          ),
          child: Icon(icon, size: 19, color: _ink),
        ),
      );
}

class _MainButton extends StatelessWidget {
  const _MainButton(
      {super.key, required this.label, required this.loading, this.onTap});
  final String label;
  final bool loading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !loading;
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: onTap == null ? 0.45 : 1,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(100),
            boxShadow: const [
              BoxShadow(color: Color(0xFFC9391A), offset: Offset(0, 5))
            ],
          ),
          child: loading
              ? const ReDotsLoader(dotRadius: 4)
              : ReText(label,
                  fontSize: 15, fontWeight: 1000, color: Colors.white),
        ),
      ),
    );
  }
}

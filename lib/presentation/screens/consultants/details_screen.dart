// ignore_for_file: deprecated_member_use

import 'package:simo_learn/presentation/widgets/net_image.dart';
import 'package:flutter/material.dart';
import 'package:simo_learn/data/analytics/analytics_events.dart';
import 'package:simo_learn/data/analytics/app_analytics.dart';
import 'package:simo_learn/presentation/screens/consultants/consultant_models.dart';
import 'package:simo_learn/presentation/screens/consultants/consultant_repository.dart';
import 'package:simo_learn/presentation/screens/consultants/my_review.dart';
import 'package:simo_learn/presentation/screens/consultants/reviews_sheet.dart';
import 'package:simo_learn/presentation/widgets/_widgets.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:simo_learn/utils/jalali_text.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:solar_icons/solar_icons.dart';

/// Opens a counselor's details page («جزئیات» on the list card). [onSelect]
/// runs after the page closes, so the purchase flow starts from the list.
Future<void> openConsultantDetails(
  BuildContext context, {
  required Consultant consultant,
  required ConsultantRepository? repository,
  required VoidCallback onSelect,
}) async {
  final selected = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      builder: (_) => ConsultantDetailsScreen(
        consultant: consultant,
        repository: repository,
      ),
    ),
  );
  if (selected == true) onSelect();
}

/// Everything a student needs to choose a counselor, top to bottom: who they
/// are with their numbers and résumé, why them and their personality, reviews,
/// what counseling with them gives, and the academic record with the verified
/// student card. Every
/// section is left out when the counselor has not filled it in. Pops `true`
/// when the student taps «انتخاب مشاور».
class ConsultantDetailsScreen extends StatefulWidget {
  const ConsultantDetailsScreen({
    super.key,
    required this.consultant,
    required this.repository,
  });

  final Consultant consultant;
  final ConsultantRepository? repository;

  @override
  State<ConsultantDetailsScreen> createState() =>
      _ConsultantDetailsScreenState();
}

class _ConsultantDetailsScreenState extends State<ConsultantDetailsScreen> {
  /// Reviews in the sideways row; the rest open in the reviews sheet.
  static const int _previewReviews = 6;

  final GlobalKey _reviewsKey = GlobalKey();
  int? _studentCount;
  List<CounselorReview> _reviews = const [];
  bool _storyOpen = false;

  /// The student's own review, for those who had this counselor.
  MyReviewController? _myReview;

  Consultant get _c => widget.consultant;

  @override
  void initState() {
    super.initState();
    final repository = widget.repository;
    if (repository != null) {
      _myReview = MyReviewController(
          repository: repository, counselorProfileID: _c.id)
        ..addListener(_onMyReview)
        ..load();
    }
    AppAnalytics.instance
      ..screen('counselor_details')
      ..counselorViewed(_c.id);
    _load();
  }

  @override
  void dispose() {
    _myReview?.dispose();
    super.dispose();
  }

  /// After the student saves, the preview list may hold the old text.
  void _onMyReview() {
    final mine = _myReview?.review;
    if (mine == null || !mounted) return;
    setState(() => _reviews = [
          for (final review in _reviews)
            if (review.id != mine.id) review,
        ]);
  }

  /// Both figures are extras: a failure only leaves them out.
  Future<void> _load() async {
    final repository = widget.repository;
    if (repository == null) return;
    try {
      final count = await repository.fetchStudentCount(_c.id);
      if (mounted) setState(() => _studentCount = count);
    } catch (_) {}
    if (_c.ratingCount == 0) return;
    try {
      final reviews =
          await repository.fetchReviews(_c.id, limit: _previewReviews);
      final mine = _myReview?.review?.id;
      if (mounted) {
        setState(() => _reviews = [
              for (final review in reviews)
                if (review.id != mine) review,
            ]);
      }
    } catch (_) {}
  }

  void _scrollToReviews() {
    final target = _reviewsKey.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOutCubic,
    );
  }

  void _openAllReviews() {
    final repository = widget.repository;
    if (repository == null) return;
    showCounselorReviewsSheet(context, repository: repository, consultant: _c);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.gray1,
      body: Column(
        children: [
          _buildHeader(context),
          Expanded(
            child: Directionality(
              textDirection: TextDirection.rtl,
              // One scroll view, not a lazy list: the rating pill scrolls to
              // the reviews, which must already be built.
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHero(),
                    if (_c.intro.isNotEmpty || _c.bio.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _buildIntro(),
                    ] else if (_c.traits.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _Section(
                        title: 'ویژگی‌های شخصیتی',
                        child: _Traits(_c.traits),
                      ),
                    ],
                    if (_c.ratingCount > 0) ...[
                      const SizedBox(height: 22),
                      _buildReviews(),
                      const SizedBox(height: 8),
                    ] else if (_myReview != null) ...[
                      const SizedBox(height: 14),
                      MyReviewCard(
                          controller: _myReview!, counselorName: _c.name),
                    ],
                    if (_c.skills.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _Section(
                        title: 'در مشاوره با من چی می‌گیری',
                        child: Column(
                          children: [
                            for (final (i, skill) in _c.skills.indexed) ...[
                              if (i > 0)
                                const Divider(
                                  height: 25,
                                  thickness: 1,
                                  color: AppColors.gray2,
                                ),
                              _SkillRow(skill: skill),
                            ],
                          ],
                        ),
                      ),
                    ],
                    if (_c.education.isNotEmpty || _c.isVerified) ...[
                      const SizedBox(height: 14),
                      _Section(
                        title: 'سوابق تحصیلی',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_c.education.isNotEmpty)
                              _Timeline(items: _c.education),
                            if (_c.education.isNotEmpty && _c.isVerified)
                              const Divider(
                                height: 29,
                                thickness: 1,
                                color: AppColors.gray2,
                              ),
                            if (_c.studentCardUrl case final url?)
                              _VerifiedRow(url: url),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildSelectBar(context),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(48),
          bottomRight: Radius.circular(48),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            const Spacer(),
            const ReText(
              'جزئیات مشاور',
              color: AppColors.black1,
              fontSize: 16,
              fontWeight: 1000,
            ),
            IconButton(
              tooltip: 'بازگشت',
              onPressed: () => Navigator.pop(context),
              icon: const Icon(
                SolarIconsOutline.altArrowRight,
                size: 22,
                color: AppColors.black1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHero() {
    final resume = _c.resume;
    final rated = _c.ratingCount > 0;
    final stats = <Widget>[
      if (rated)
        Semantics(
          button: true,
          label: 'رفتن به نظرات',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _scrollToReviews,
            child: _Stat(
              value: _c.rating,
              label:
                  'از ${convertToPersianNumbers(_c.ratingCount.toString())} نظر',
              star: true,
            ),
          ),
        ),
      if ((_c.experienceYears ?? 0) > 0)
        _Stat(
          value: '${convertToPersianNumbers(_c.experienceYears.toString())} سال',
          label: 'سابقه مشاوره',
        ),
      if ((_studentCount ?? 0) > 0)
        _Stat(
          value: convertToPersianNumbers(_studentCount.toString()),
          label: 'دانش‌آموز',
        ),
    ];
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CounselorPhoto(path: _c.avatar, width: 108, height: 126),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: ReText(
                            _c.name,
                            color: AppColors.black1,
                            fontSize: 20,
                            fontWeight: 1000,
                            textAlign: TextAlign.right,
                            maxLines: 2,
                          ),
                        ),
                        if (_c.isVerified) ...[
                          const SizedBox(width: 6),
                          const CounselorVerifiedTick(size: 20),
                        ],
                      ],
                    ),
                    if (_c.specialty.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      ReText(
                        _c.specialty,
                        color: AppColors.dark8Color,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        textAlign: TextAlign.right,
                        maxLines: 2,
                      ),
                    ],
                    if (!rated) ...[
                      const SizedBox(height: 10),
                      const Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: _SoftChip('مشاور جدید'),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (stats.isNotEmpty) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                for (final (i, stat) in stats.indexed) ...[
                  if (i > 0)
                    Container(width: 1, height: 32, color: AppColors.gray2),
                  Expanded(child: stat),
                ],
              ],
            ),
          ],
          if (resume.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
              decoration: BoxDecoration(
                color: AppColors.gray1,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                children: [
                  for (final (i, item) in resume.indexed)
                    CounselorResumeLine(item.title,
                        first: i == 0, fontSize: 13.5),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildIntro() {
    final pitch = _c.intro;
    final story = _c.bio;
    // Without a pitch the story leads, still clamped until opened.
    final storyBody = ReText(
      story,
      color: pitch.isEmpty ? AppColors.black1 : AppColors.dark8Color,
      fontSize: 13,
      fontWeight: FontWeight.w600,
      textAlign: TextAlign.right,
      lineHeight: 1.9,
      maxLines: _storyOpen ? null : 2,
      overflow: _storyOpen ? TextOverflow.visible : TextOverflow.ellipsis,
    );
    return _Section(
      title: 'چرا من مشاورت باشم',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (pitch.isNotEmpty)
            ReText(
              pitch,
              color: AppColors.black1,
              fontSize: 15,
              fontWeight: FontWeight.w800,
              textAlign: TextAlign.right,
              lineHeight: 1.9,
              maxLines: null,
              overflow: TextOverflow.visible,
            ),
          if (story.isNotEmpty) ...[
            if (pitch.isNotEmpty) const SizedBox(height: 10),
            AnimatedSize(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeInOutCubic,
              alignment: Alignment.topCenter,
              child: storyBody,
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: _TextLink(
                label: _storyOpen ? 'بستن' : 'داستان من',
                icon: _storyOpen
                    ? SolarIconsOutline.altArrowUp
                    : SolarIconsOutline.altArrowDown,
                color: AppColors.black1,
                onTap: () => setState(() => _storyOpen = !_storyOpen),
              ),
            ),
          ],
          if (_c.traits.isNotEmpty) ...[
            Divider(
              height: story.isNotEmpty ? 17 : 29,
              thickness: 1,
              color: AppColors.gray2,
            ),
            const ReText(
              'ویژگی‌های شخصیتی',
              color: AppColors.gray,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              textAlign: TextAlign.right,
            ),
            const SizedBox(height: 8),
            _Traits(_c.traits),
          ],
        ],
      ),
    );
  }

  Widget _buildReviews() {
    final count = convertToPersianNumbers(_c.ratingCount.toString());
    return Column(
      key: _reviewsKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              const Expanded(
                child: ReText(
                  'نظرات دانش‌آموزان',
                  color: AppColors.black1,
                  fontSize: 16,
                  fontWeight: 900,
                  textAlign: TextAlign.right,
                ),
              ),
              _TextLink(label: 'دیدن همه $count نظر', onTap: _openAllReviews),
            ],
          ),
        ),
        if (_reviews.isNotEmpty) ...[
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              key: const ValueKey('counselor-reviews-row'),
              scrollDirection: Axis.horizontal,
              // Cards slide out to the screen edges, past the page padding.
              clipBehavior: Clip.none,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, review) in _reviews.indexed) ...[
                      if (i > 0) const SizedBox(width: 10),
                      SizedBox(
                        // A lone review fills the row; otherwise the next
                        // one peeks in.
                        width: _reviews.length == 1
                            ? box.maxWidth
                            : box.maxWidth * 0.82,
                        child: _ReviewPreview(
                            review: review, onTap: _openAllReviews),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
        if (_myReview != null) ...[
          const SizedBox(height: 14),
          MyReviewCard(controller: _myReview!, counselorName: _c.name),
        ],
      ],
    );
  }

  Widget _buildSelectBar(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 24,
            offset: const Offset(0, -10),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
      child: SafeArea(
        top: false,
        child: ReButton(
          text: 'انتخاب مشاور',
          background: AppColors.secondary,
          borderRadius: 40,
          height: 55,
          fontSize: 15,
          fontWeight: FontWeight.w800,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ),
    );
  }
}

/// A white card on the gray page.
class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = const EdgeInsets.all(16)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.whiteSec,
        borderRadius: BorderRadius.circular(32),
        boxShadow: kCounselorCardShadow,
      ),
      child: child,
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return _Card(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReText(
            title,
            color: AppColors.black1,
            fontSize: 16,
            fontWeight: 900,
            textAlign: TextAlign.right,
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// A counselor's photo as a tall rounded tile, or a person icon when there is
/// none.
class CounselorPhoto extends StatelessWidget {
  const CounselorPhoto({
    super.key,
    required this.path,
    this.width = 84,
    this.height = 98,
  });

  final String path;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final fallback = Center(
      child: Icon(SolarIconsBold.user, size: width * 0.42, color: AppColors.gray),
    );
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.gray2,
        borderRadius: BorderRadius.circular(width * 0.27),
      ),
      clipBehavior: Clip.antiAlias,
      child: path.startsWith('http')
          ? NetImage(
              path,
              fit: BoxFit.cover,
              cacheWidth: (width * 3).round(),
              errorBuilder: (_, __, ___) => fallback,
            )
          : Image.asset(
              path,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => fallback,
            ),
    );
  }
}

/// The blue tick of a counselor whose student card was verified.
class CounselorVerifiedTick extends StatelessWidget {
  const CounselorVerifiedTick({super.key, this.size = 17});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'دانشجو بودنش تأیید شده',
      child: Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          color: AppColors.secondary,
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.check_rounded,
            size: size * 0.7, color: Colors.white),
      ),
    );
  }
}

/// One résumé item on its own line; the [first], the strongest, has the cup.
class CounselorResumeLine extends StatelessWidget {
  const CounselorResumeLine(
    this.title, {
    super.key,
    required this.first,
    this.fontSize = 12.5,
  });

  final String title;
  final bool first;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 16,
            height: 21,
            child: Center(
              child: first
                  ? const Icon(SolarIconsOutline.cupStar,
                      size: 16, color: ThemeColor(0xFFD99A12, 0xFFF4CE7B))
                  : Container(
                      width: 5,
                      height: 5,
                      decoration: const BoxDecoration(
                        color: AppColors.gray,
                        shape: BoxShape.circle,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: ReText(
              title,
              color: first ? AppColors.black1 : AppColors.dark8Color,
              fontSize: fontSize,
              fontWeight: first ? 900 : FontWeight.w600,
              textAlign: TextAlign.right,
              lineHeight: 1.6,
              maxLines: null,
              overflow: TextOverflow.visible,
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.star = false});

  final String value;
  final String label;
  final bool star;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (star) ...[
              const Icon(Icons.star_rounded,
                  size: 18, color: AppColors.simoCoin),
              const SizedBox(width: 3),
            ],
            ReText(
              value,
              color: AppColors.black1,
              fontSize: 17,
              fontWeight: 1000,
            ),
          ],
        ),
        const SizedBox(height: 2),
        ReText(
          label,
          color: AppColors.dark8Color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

/// A review in the sideways row, cut to four lines; a tap opens them all.
class _ReviewPreview extends StatelessWidget {
  const _ReviewPreview({required this.review, required this.onTap});

  final CounselorReview review;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final date = Jalali.fromDateTime(review.createdAt);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.whiteSec,
          borderRadius: BorderRadius.circular(26),
          boxShadow: kCounselorCardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: ReText(
                    review.authorName,
                    color: AppColors.black1,
                    fontSize: 14,
                    fontWeight: 900,
                    textAlign: TextAlign.right,
                  ),
                ),
                const SizedBox(width: 8),
                ReText(
                  '${JalaliText.dayMonth(date)} ${date.year}',
                  color: AppColors.gray,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                for (var i = 1; i <= 5; i++)
                  Icon(
                    Icons.star_rounded,
                    size: 17,
                    color: i <= review.score
                        ? AppColors.simoCoin
                        : AppColors.gray2,
                  ),
              ],
            ),
            if (review.comment case final comment?) ...[
              const SizedBox(height: 8),
              ReText(
                comment,
                color: AppColors.black1,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                textAlign: TextAlign.right,
                lineHeight: 1.9,
                maxLines: 4,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Dots joined by a line: the first (latest) step filled, the rest hollow.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.items});

  final List<CounselorEducation> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < items.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 14,
                  child: Column(
                    children: [
                      Container(
                        width: 14,
                        height: 14,
                        margin: const EdgeInsets.only(top: 4),
                        decoration: BoxDecoration(
                          color: i == 0 ? AppColors.inverse : AppColors.whiteSec,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.black1, width: 3),
                        ),
                      ),
                      if (i < items.length - 1)
                        Expanded(
                          child: Container(
                            width: 2,
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.gray2,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: i < items.length - 1 ? 16 : 0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ReText(
                          items[i].title,
                          color: AppColors.black1,
                          fontSize: 14,
                          fontWeight: 900,
                          textAlign: TextAlign.right,
                          maxLines: 2,
                        ),
                        if (items[i].detail.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          ReText(
                            items[i].detail,
                            color: AppColors.dark8Color,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            textAlign: TextAlign.right,
                            maxLines: 2,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _SkillRow extends StatelessWidget {
  const _SkillRow({required this.skill});

  final CounselorSkill skill;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          margin: const EdgeInsets.only(top: 2),
          decoration: BoxDecoration(
            color: AppColors.secondary.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.check_rounded,
              size: 18, color: AppColors.secondaryInk),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ReText(
                skill.title,
                color: AppColors.black1,
                fontSize: 14,
                fontWeight: 900,
                textAlign: TextAlign.right,
                maxLines: 2,
              ),
              if (skill.description.isNotEmpty) ...[
                const SizedBox(height: 2),
                ReText(
                  skill.description,
                  color: AppColors.dark8Color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  textAlign: TextAlign.right,
                  lineHeight: 1.8,
                  maxLines: null,
                  overflow: TextOverflow.visible,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Traits extends StatelessWidget {
  const _Traits(this.traits);

  final List<String> traits;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [for (final trait in traits) _SoftChip(trait)],
    );
  }
}

class _SoftChip extends StatelessWidget {
  const _SoftChip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.gray1,
        borderRadius: BorderRadius.circular(100),
      ),
      child: ReText(
        label,
        color: AppColors.black1,
        fontSize: 12,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

/// The administrator-verified student card, opened with «دیدن کارت».
class _VerifiedRow extends StatelessWidget {
  const _VerifiedRow({required this.url});

  final String url;

  void _open(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: AppColors.whiteSec,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 420),
                  child: NetImage(
                    url,
                    key: const ValueKey('student-card-photo'),
                    fit: BoxFit.contain,
                    cacheWidth: 900,
                    errorBuilder: (_, __, ___) => const SizedBox(
                      height: 160,
                      child: Center(
                        child: Icon(
                          SolarIconsOutline.gallery,
                          color: AppColors.gray,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const ReText(
                'سایمو کارت دانشجویی‌ش رو بررسی کرده.',
                color: AppColors.dark8Color,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                textAlign: TextAlign.center,
                maxLines: 2,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const CounselorVerifiedTick(size: 20),
        const SizedBox(width: 8),
        const Expanded(
          child: ReText(
            'دانشجو بودنش تأیید شده',
            color: AppColors.black1,
            fontSize: 13.5,
            fontWeight: 900,
            textAlign: TextAlign.right,
          ),
        ),
        _TextLink(label: 'دیدن کارت', onTap: () => _open(context)),
      ],
    );
  }
}

/// A quiet «… ‹» link at the end of a row.
class _TextLink extends StatelessWidget {
  const _TextLink({
    required this.label,
    required this.onTap,
    this.icon = SolarIconsOutline.altArrowLeft,
    this.color = AppColors.dark8Color,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ReText(
                label,
                color: color,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
              const SizedBox(width: 3),
              Icon(icon, size: 14, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simo_learn/data/analytics/app_analytics.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/team_chat/messages_store.dart';
import 'package:simo_learn/presentation/screens/chat/chat_repository.dart';
import 'package:simo_learn/presentation/screens/consultants/consultant_models.dart';
import 'package:simo_learn/presentation/screens/consultants/consultant_repository.dart';
import 'package:simo_learn/presentation/screens/consultants/details_screen.dart';
import 'package:simo_learn/presentation/screens/consultants/list_screen.dart';
import 'package:simo_learn/presentation/screens/consultants/plans_sheet.dart';
import 'package:simo_learn/presentation/screens/consultants/student_alert_store.dart';
import 'package:simo_learn/presentation/screens/messages/messages_screen.dart'
    show TeamChatScreen;
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';

const _bg = ThemeColor(0xFFF5F5F9, 0xFF141930);
const _ink = AppColors.black1;
const _muted = ThemeColor(0xFF6B6F80, 0xFFA5ACCB);
const _faint = Color(0xFF9A9CA8);
const _blue = AppColors.secondary;
const _navy = Color(0xFF161A2E);

/// The counseling sales page (design-previews/counselor-page/v6, without the
/// alone-vs-counselor section since Dec 2026): what each plan has, the
/// counselors, real reviews, the plans with a daily price, the first week, FAQ, and a sticky bar to pick a length and go
/// on to choosing a counselor. Static parts show at once; counselors, prices
/// and reviews come from the server and fall back quietly.
class CounselingScreen extends StatefulWidget {
  const CounselingScreen({super.key, this.repository});

  /// Test seam; the app builds one from [GraphQLRepository].
  final ConsultantRepository? repository;

  @override
  State<CounselingScreen> createState() => _CounselingScreenState();
}

class _CounselingScreenState extends State<CounselingScreen> {
  ConsultantRepository? _repo;
  List<Consultant> _counselors = const [];
  List<PublicCounselingReview> _reviews = const [];
  List<ConsultationPlan> _plans = kPlans;
  String _planType = 'PROFESSIONAL';
  int _months = 6;
  final StudentAlertStore _alerts = StudentAlertStore.instance;

  /// The «پلن را انتخاب کنید» section (lengths + cards). While it is off
  /// screen the bar shows the picked plan's monthly price and leads to it.
  final _plansKey = GlobalKey();
  final _scrollKey = GlobalKey();
  final _scroll = ScrollController();

  /// Null: the section is on screen; otherwise which way it lies.
  AxisDirection? _plansAt = AxisDirection.down;

  void _checkPlans() {
    final section = _plansKey.currentContext?.findRenderObject() as RenderBox?;
    final view = _scrollKey.currentContext?.findRenderObject() as RenderBox?;
    if (section == null || view == null || !section.attached || !view.attached) return;
    final top = section.localToGlobal(Offset.zero).dy;
    final bottom = top + section.size.height;
    final viewTop = view.localToGlobal(Offset.zero).dy;
    final viewBottom = viewTop + view.size.height;
    final at = bottom < viewTop + 60
        ? AxisDirection.up
        : top > viewBottom - 60
            ? AxisDirection.down
            : null;
    if (at != _plansAt) setState(() => _plansAt = at);
  }

  void _showPlans() {
    final section = _plansKey.currentContext;
    if (section == null) return;
    Scrollable.ensureVisible(section,
        alignment: 0.05,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic);
  }

  @override
  void initState() {
    super.initState();
    AppAnalytics.instance.screen('counseling_page');
    _repo = widget.repository ?? _repoFromContext();
    _fitSelection();
    _alerts.addListener(_onAlert);
    unawaited(_load());
    unawaited(_loadAlert());
  }

  @override
  void dispose() {
    _alerts.removeListener(_onAlert);
    _scroll.dispose();
    super.dispose();
  }

  void _onAlert() {
    if (mounted) setState(() {});
  }

  /// Shows the team's review, if any, and records that it was opened; the
  /// card stays for the visit so the student can still act on it.
  Future<void> _loadAlert() async {
    final repo = _repo;
    if (repo == null) return;
    await _alerts.refresh(repo, force: true);
    if (mounted && _alerts.unseen) await _alerts.markSeen(repo);
  }

  /// The suggested counselor with everything the list knows about them.
  Consultant? _suggested(StudentAlert alert) {
    final brief = alert.counselor;
    if (brief == null) return null;
    for (final c in _counselors) {
      if (c.id == brief.id) return c;
    }
    return brief;
  }

  ConsultantRepository? _repoFromContext() {
    try {
      return ConsultantRepository(context.read<GraphQLRepository>());
    } catch (_) {
      return null;
    }
  }

  Future<void> _load() async {
    final repo = _repo;
    if (repo == null) return;
    unawaited(repo.fetchPublicReviews().then((reviews) {
      if (mounted) setState(() => _reviews = reviews.take(2).toList());
    }).catchError((_) {}));
    try {
      final counselors = await repo.fetchCounselors();
      if (!mounted) return;
      setState(() => _counselors = counselors);
      if (counselors.isEmpty) return;
      // One catalog for everyone; any published counselor returns it.
      final offers = await repo.fetchOffers(counselors.first.id);
      if (!mounted) return;
      setState(() {
        _plans = plansFromOffers(offers);
        _fitSelection();
      });
    } catch (_) {
      // Counselors and server prices are extras here; the page still works.
    }
  }

  List<int> get _durations =>
      ({for (final plan in _plans) ...plan.prices.keys}.toList()..sort());

  /// Keeps the picked plan and length on something that is offered.
  void _fitSelection() {
    if (!_plans.any((p) => p.planType == _planType)) {
      _planType = _plans
          .firstWhere((p) => p.recommended, orElse: () => _plans.first)
          .planType;
    }
    final durations = _durations;
    if (!durations.contains(_months) && durations.isNotEmpty) {
      _months = durations.contains(6) ? 6 : durations.last;
    }
  }

  ConsultationChoice? get _choice {
    for (final plan in _plans) {
      if (plan.planType != _planType) continue;
      final price = plan.prices[_months];
      if (price != null) return ConsultationChoice(plan: plan, price: price);
    }
    return null;
  }

  void _openList({Consultant? startWith}) {
    final choice = _choice;
    if (choice == null) return;
    context.to<void>(ConsultantListScreen(choice: choice, startWith: startWith));
  }

  void _openCounselor(Consultant counselor) {
    openConsultantDetails(
      context,
      consultant: counselor,
      repository: _repo,
      onSelect: () {
        if (mounted) _openList(startWith: counselor);
      },
    );
  }

  Future<void> _ask() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.whiteSec,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheetContext) => _QuestionSheet(
        send: (text) async {
          final team = await MessagesStore.instance.ensureTeam();
          if (!mounted) return;
          await ChatRepository(context.read<GraphQLRepository>())
              .sendMessage(chatID: team.chatID, content: text);
        },
        onSent: () {
          Navigator.of(sheetContext).pop();
          context.to<void>(const TeamChatScreen());
        },
      ),
    );
  }

  /// Under each length: the picked plan's discount for it.
  String _chipNote(int m) {
    PlanPrice? price;
    for (final plan in _plans) {
      if (plan.planType == _planType) price = plan.prices[m];
    }
    final discount = price?.discountPercent ?? 0;
    if (discount < 5) return 'بدون تخفیف';
    final gift = m >= kGiftMinMonths ? ' + هدیه' : ' تخفیف';
    return convertToPersianNumbers('$discount٪$gift');
  }

  @override
  Widget build(BuildContext context) {
    final choice = _choice;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _checkPlans();
    });
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          backgroundColor: AppColors.whiteSec,
          surfaceTintColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          foregroundColor: _ink,
          title: const ReText('مشاورهٔ تحصیلی',
              fontSize: 16, fontWeight: FontWeight.w900, color: _ink),
          actions: [
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: Center(child: _AskButton(onTap: _ask)),
            ),
          ],
        ),
        body: NotificationListener<ScrollNotification>(
          onNotification: (_) {
            _checkPlans();
            return false;
          },
          // Built whole (not lazily), so the bar can find and scroll to the plans.
          child: SingleChildScrollView(
          key: _scrollKey,
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_alerts.alert case final alert?) ...[
              _TeamReviewCard(
                alert: alert,
                counselor: _suggested(alert),
                onChoose: (c) => _openList(startWith: c),
                onDetails: _openCounselor,
              ),
              const SizedBox(height: 26),
            ],
            // Prices first (user), then what each plan holds.
            Column(
              key: _plansKey,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _Heading('مشاوره را انتخاب کنید'),
                const SizedBox(height: 14),
                // Two numbered steps: the length (with its discount), then
                // the plan, priced for that length.
                if (_durations.length > 1) ...[
                  const _Step(number: 1, title: 'مدت همراهی', hint: 'هرچه بیشتر، تخفیف بیشتر'),
                  const SizedBox(height: 10),
                  Row(children: [
                    for (final (i, m) in _durations.indexed) ...[
                      if (i > 0) const SizedBox(width: 6),
                      Expanded(
                        child: _MonthChip(
                          key: ValueKey('counseling-months-$m'),
                          label: durationLabel(m),
                          note: _chipNote(m),
                          selected: m == _months,
                          onTap: () => setState(() => _months = m),
                        ),
                      ),
                    ],
                  ]),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Divider(height: 1, thickness: 1, color: ThemeColor(0xFFE3E4EA, 0xFF2A3152)),
                  ),
                  _Step(
                      number: 2,
                      title: 'پلن',
                      hint: 'قیمت‌ها برای ${durationLabel(_months)}'),
                  const SizedBox(height: 10),
                ],
                for (final plan in _plans)
                  if (plan.prices[_months] != null) ...[
                    _PlanCard(
                      plan: plan,
                      price: plan.prices[_months]!,
                      selected: plan.planType == _planType,
                      onTap: () => setState(() => _planType = plan.planType),
                    ),
                    const SizedBox(height: 12),
                  ],
              ],
            ),
            const _GiftNote(),
            const SizedBox(height: 28),
            const _Heading('در هر پلن چه چیزی هست؟'),
            const SizedBox(height: 12),
            _PlanTable(plans: _plans),
            if (_counselors.isNotEmpty) ...[
              const SizedBox(height: 28),
              _CounselorsHeader(
                  count: _counselors.length, onAll: () => _openList()),
              const SizedBox(height: 12),
              _CounselorStrip(
                  counselors: _counselors, onTap: _openCounselor),
            ],
            if (_reviews.isNotEmpty) ...[
              const SizedBox(height: 28),
              const _Heading('دانش‌آموزان چه می‌گویند؟'),
              const SizedBox(height: 4),
              const _Sub(
                  'تازه‌ترین نظرها، از دانش‌آموزانی که با مشاوران سایمو کار کرده‌اند'),
              const SizedBox(height: 12),
              for (final review in _reviews) ...[
                _ReviewCard(review),
                const SizedBox(height: 10),
              ],
            ],
            const SizedBox(height: 28),
            const _Heading('هفتهٔ اول شما با مشاور'),
            const SizedBox(height: 12),
            const _FirstWeek(),
            const SizedBox(height: 28),
            const _Heading('سؤال‌های رایج'),
            const SizedBox(height: 12),
            const _Faq(
              q: 'مشاوره چطور شروع می‌شود؟',
              a: 'بعد از پرداخت، مشاورتان در پیام‌های اپ با شما آشنا می‌شود و اولین برنامهٔ هفتگی در تقویم اپ قرار می‌گیرد.',
            ),
            const _Faq(
              q: 'برای مشاوره باید جایی بروم؟',
              a: 'نه. همهٔ مشاوره، از برنامه تا تماس و پیام، داخل همین اپ انجام می‌شود.',
            ),
            const _Faq(
              q: 'بعد از تمام شدن دوره چه می‌شود؟',
              a: 'برنامه‌ها و گزارش‌هایتان در اپ می‌مانند و هر وقت بخواهید، می‌توانید دوباره مشاوره بگیرید.',
            ),
            const SizedBox(height: 6),
            const _TrustLine(),
          ],
        ),
        ),
        ),
        bottomNavigationBar: choice == null
            ? null
            : _BuyBar(
                choice: choice,
                plansAt: _plansAt,
                onPlans: _showPlans,
                onContinue: () => _openList(),
              ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------

/// «۱ مدت همراهی … hint»: a numbered step of the plan pick.
class _Step extends StatelessWidget {
  const _Step({required this.number, required this.title, required this.hint});
  final int number;
  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) => Row(children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: AppColors.inverse, shape: BoxShape.circle),
          child: ReText(convertToPersianNumbers('$number'),
              fontSize: 12.5, fontWeight: 1000, color: Colors.white),
        ),
        const SizedBox(width: 8),
        ReText(title, fontSize: 15, fontWeight: 1000, color: _ink),
        const SizedBox(width: 8),
        Expanded(
          child: ReText(hint,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: _faint,
              textAlign: TextAlign.left,
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ),
      ]);
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: ReText(text,
            fontSize: 17,
            fontWeight: 1000,
            color: _ink,
            textAlign: TextAlign.right,
            overflow: TextOverflow.visible),
      );
}

class _Sub extends StatelessWidget {
  const _Sub(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: ReText(text,
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: _faint,
            textAlign: TextAlign.right,
            overflow: TextOverflow.visible),
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: AppColors.whiteSec,
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [
            BoxShadow(
                color: Color(0x0D14142A), blurRadius: 18, offset: Offset(0, 6))
          ],
        ),
        child: child,
      );
}

class _AskButton extends StatelessWidget {
  const _AskButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: const ThemeColor(0xFFF1F1F5, 0xFF141930),
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          key: const ValueKey('counseling-ask'),
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.headset_mic_outlined, size: 17, color: _ink),
              SizedBox(width: 6),
              ReText('سؤال دارم',
                  fontSize: 12, fontWeight: FontWeight.w900, color: _ink),
            ]),
          ),
        ),
      );
}

// --- team review -------------------------------------------------------------

const _red = Color(0xFFE5484D);

/// «تیم سایمو هفتهٔ شما را بررسی کرد»: what the team noticed, each with what a
/// counselor does about it, and the counselor they suggest.
class _TeamReviewCard extends StatelessWidget {
  const _TeamReviewCard({
    required this.alert,
    required this.counselor,
    required this.onChoose,
    required this.onDetails,
  });

  final StudentAlert alert;
  final Consultant? counselor;
  final ValueChanged<Consultant> onChoose;
  final ValueChanged<Consultant> onDetails;

  @override
  Widget build(BuildContext context) {
    final counselor = this.counselor;
    return Container(
      key: const ValueKey('counseling-team-review'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.whiteSec,
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [
          BoxShadow(
              color: Color(0x1A14142A), blurRadius: 34, offset: Offset(0, 14))
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          color: const ThemeColor(0xFFFDEEEE, 0xFF392639),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration:
                  const BoxDecoration(color: _red, shape: BoxShape.circle),
              child: const ReText('!',
                  fontSize: 18,
                  fontWeight: 1000,
                  color: Colors.white,
                  isPersian: false),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ReText('تیم سایمو هفتهٔ شما را بررسی کرد',
                        fontSize: 14.5,
                        fontWeight: 1000,
                        color: _ink,
                        textAlign: TextAlign.right,
                        overflow: TextOverflow.visible),
                    SizedBox(height: 2),
                    ReText('به نظر ما مشاور می‌تواند کمکتان کند.',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: ThemeColor(0xFF8A5A5C, 0xFFD19FA1),
                        textAlign: TextAlign.right,
                        overflow: TextOverflow.visible),
                  ]),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in alert.items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _ReviewLine(item),
                  ),
              ]),
        ),
        if (counselor != null)
          _Suggestion(
            counselor: counselor,
            reason: alert.counselorReason,
            onChoose: () => onChoose(counselor),
            onDetails: () => onDetails(counselor),
          ),
      ]),
    );
  }
}

class _ReviewLine extends StatelessWidget {
  const _ReviewLine(this.item);
  final StudentAlertItem item;

  @override
  Widget build(BuildContext context) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 7,
              height: 7,
              margin: const EdgeInsets.only(top: 9),
              decoration:
                  const BoxDecoration(color: _red, shape: BoxShape.circle),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ReText(item.problem,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: _ink,
                        lineHeight: 1.8,
                        textAlign: TextAlign.right,
                        overflow: TextOverflow.visible),
                    if (item.action.isNotEmpty)
                      ReText(item.action,
                          fontSize: 12.3,
                          fontWeight: FontWeight.w500,
                          color: _muted,
                          lineHeight: 1.85,
                          textAlign: TextAlign.right,
                          overflow: TextOverflow.visible),
                  ]),
            ),
          ]);
}

/// «پیشنهاد ما برای شما»: the counselor the team picked, with their «چرا؟».
class _Suggestion extends StatelessWidget {
  const _Suggestion({
    required this.counselor,
    required this.reason,
    required this.onChoose,
    required this.onDetails,
  });

  final Consultant counselor;
  final String? reason;
  final VoidCallback onChoose;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    final c = counselor;
    final highlight = c.resume.isEmpty ? null : c.resume.first.title;
    final firstName = c.name.split(' ').first;
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 2, 10, 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: _bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const ReText('پیشنهاد ما برای شما',
            fontSize: 12.5,
            fontWeight: FontWeight.w900,
            color: _faint,
            textAlign: TextAlign.right),
        const SizedBox(height: 10),
        Row(children: [
          CounselorAvatar(path: c.avatar, size: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ReText(c.name,
                      fontSize: 15,
                      fontWeight: 1000,
                      color: _ink,
                      textAlign: TextAlign.right),
                  const SizedBox(height: 2),
                  Row(children: [
                    if (c.specialty.isNotEmpty)
                      Flexible(
                        child: ReText(c.specialty,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: _faint),
                      ),
                    if (c.ratingCount > 0) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.star_rounded,
                          size: 14, color: ThemeColor(0xFFF5A524, 0xFFF4C67B)),
                      const SizedBox(width: 2),
                      ReText(c.rating,
                          fontSize: 11.5, fontWeight: 1000, color: _ink),
                    ],
                  ]),
                  if (highlight != null) ...[
                    const SizedBox(height: 6),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(
                          color: const ThemeColor(0xFFFFF6DC, 0xFF483B36),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: ReText(highlight,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            color: const ThemeColor(0xFF7A5A00, 0xFFF4D47B)),
                      ),
                    ),
                  ],
                ]),
          ),
        ]),
        if (reason != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
            decoration: BoxDecoration(
              color: AppColors.whiteSec,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text.rich(
              TextSpan(children: [
                TextSpan(
                    text: 'چرا $firstName؟ ',
                    style: TextStyle(
                        fontVariations:
                            AppFonts.fontVariations(FontWeight.w900))),
                TextSpan(text: reason),
              ]),
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: AppFonts.iranSansVar,
                fontVariations: AppFonts.fontVariations(FontWeight.w500),
                fontSize: 12.3,
                height: 1.85,
                color: const ThemeColor(0xFF3A3C4A, 0xFFB4BAD4),
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: SizedBox(
              height: 46,
              child: ElevatedButton(
                key: const ValueKey('counseling-review-choose'),
                onPressed: onChoose,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _blue,
                  elevation: 0,
                  shape: const StadiumBorder(),
                ),
                child: const ReText('انتخاب مشاور',
                    fontSize: 13.5, fontWeight: 1000, color: Colors.white),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 46,
            child: OutlinedButton(
              key: const ValueKey('counseling-review-details'),
              onPressed: onDetails,
              style: OutlinedButton.styleFrom(
                backgroundColor: AppColors.whiteSec,
                side: const BorderSide(color: ThemeColor(0xFFE3E3EA, 0xFF2A3152), width: 1.5),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 18),
              ),
              child: const ReText('جزئیات',
                  fontSize: 13, fontWeight: FontWeight.w900, color: _ink),
            ),
          ),
        ]),
      ]),
    );
  }
}

// --- counselors --------------------------------------------------------------

class _CounselorsHeader extends StatelessWidget {
  const _CounselorsHeader({required this.count, required this.onAll});
  final int count;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              const Expanded(child: _Heading('مشاوران سایمو')),
              GestureDetector(
                key: const ValueKey('counseling-all-counselors'),
                onTap: onAll,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: ReText(convertToPersianNumbers('همه ($count)'),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      color: _blue),
                ),
              ),
            ]),
            const SizedBox(height: 2),
            const _Sub('همه با سوابق و کارت دانشجویی بررسی‌شده'),
          ]);
}

class _CounselorStrip extends StatelessWidget {
  const _CounselorStrip({required this.counselors, required this.onTap});
  final List<Consultant> counselors;
  final ValueChanged<Consultant> onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 172,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          itemCount: counselors.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (_, i) =>
              _CounselorTile(counselors[i], onTap: () => onTap(counselors[i])),
        ),
      );
}

class _CounselorTile extends StatelessWidget {
  const _CounselorTile(this.c, {required this.onTap});
  final Consultant c;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final highlight = c.resume.isEmpty ? null : c.resume.first.title;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 150,
        padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
        decoration: BoxDecoration(
          color: AppColors.whiteSec,
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [
            BoxShadow(
                color: Color(0x0D14142A), blurRadius: 18, offset: Offset(0, 6))
          ],
        ),
        child: Column(children: [
          CounselorAvatar(path: c.avatar, size: 56),
          const SizedBox(height: 8),
          ReText(c.name,
              fontSize: 13.5,
              fontWeight: 1000,
              color: _ink,
              textAlign: TextAlign.center),
          const SizedBox(height: 2),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Flexible(
              child: ReText(c.specialty,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _faint,
                  textAlign: TextAlign.center),
            ),
            // No ★ glyph in IRANSans: the star is an icon.
            if (c.ratingCount > 0) ...[
              const SizedBox(width: 5),
              const Icon(Icons.star_rounded,
                  size: 13, color: ThemeColor(0xFFF5A524, 0xFFF4C67B)),
              const SizedBox(width: 2),
              ReText(c.rating,
                  fontSize: 11, fontWeight: 1000, color: _ink),
            ],
          ]),
          if (highlight != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const ThemeColor(0xFFFFF6DC, 0xFF483B36),
                borderRadius: BorderRadius.circular(999),
              ),
              child: ReText(highlight,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  color: const ThemeColor(0xFF7A5A00, 0xFFF4D47B),
                  textAlign: TextAlign.center),
            ),
          ],
        ]),
      ),
    );
  }
}

// --- reviews -----------------------------------------------------------------

class _ReviewCard extends StatelessWidget {
  const _ReviewCard(this.item);
  final PublicCounselingReview item;

  @override
  Widget build(BuildContext context) {
    final r = item.review;
    return _Card(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: ReText(r.authorName,
                fontSize: 13,
                fontWeight: 1000,
                color: _ink,
                textAlign: TextAlign.right),
          ),
          for (var i = 1; i <= 5; i++)
            Icon(Icons.star_rounded,
                size: 15,
                color: i <= r.score
                    ? const ThemeColor(0xFFF5A524, 0xFFF4C67B)
                    : const ThemeColor(0xFFDCDCE4, 0xFF5B6384)),
        ]),
        const SizedBox(height: 4),
        ReText('«${r.comment ?? ''}»',
            fontSize: 12.8,
            fontWeight: FontWeight.w500,
            color: const ThemeColor(0xFF3A3C4A, 0xFFB4BAD4),
            lineHeight: 2,
            textAlign: TextAlign.right,
            overflow: TextOverflow.visible),
        if (item.counselorName.isNotEmpty)
          ReText('مشاور: ${item.counselorName}',
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: _faint,
              textAlign: TextAlign.right),
      ]),
    );
  }
}

// --- plans -------------------------------------------------------------------

/// What each plan has, as rows of ✓ and —. Mirrors the features in [kPlans].
class _PlanTable extends StatelessWidget {
  const _PlanTable({required this.plans});
  final List<ConsultationPlan> plans;

  // Value per plan: NORMAL, PROFESSIONAL, ADVANCED. true = ✓, false = —,
  // a string is shown as is.
  static const _rows = <(String, List<Object>)>[
    ('برنامهٔ هفتگی و گزارش روزانه', [true, true, true]),
    ('زمان‌بندی مرور درس‌ها', [true, true, true]),
    ('تماس در هفته', ['۱', '۲', '۲']),
    ('چت هر روز', [false, true, true]),
    ('تحلیل آزمون', [false, true, true]),
    ('استرس، خواب و تغذیه', [false, true, true]),
    ('پشتیبانی فوری', [false, false, true]),
    ('گزارش و جلسه با والدین', [false, false, true]),
    ('جلسهٔ روان‌شناسی', [false, false, true]),
    ('بررسی روش مطالعه', [false, false, true]),
  ];

  static const _types = ['NORMAL', 'PROFESSIONAL', 'ADVANCED'];

  Widget _cell(Object v, {required bool bold}) {
    // IRANSans has no ✓ or dash glyph; draw them.
    if (v == true) {
      return const Icon(Icons.check_rounded,
          size: 17, color: ThemeColor(0xFF1F9D61, 0xFF88E7BA));
    }
    if (v == false) {
      return Container(
          width: 10,
          height: 2,
          decoration: BoxDecoration(
              color: const ThemeColor(0xFFD5D6DE, 0xFF2A3152),
              borderRadius: BorderRadius.circular(2)));
    }
    return ReText(v as String,
        fontSize: 12.5,
        fontWeight: bold ? 1000 : FontWeight.w600,
        color: _ink);
  }

  @override
  Widget build(BuildContext context) {
    String name(String type) => kPlans
        .firstWhere((p) => p.planType == type,
            orElse: () => kPlans.first)
        .name;
    const cellWidth = 56.0;
    return _Card(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: Column(children: [
        Row(children: [
          const Expanded(child: SizedBox()),
          for (final type in _types)
            SizedBox(
              width: cellWidth,
              child: ReText(name(type),
                  fontSize: 12,
                  fontWeight: 1000,
                  color: type == 'PROFESSIONAL' ? AppColors.primary : _ink,
                  textAlign: TextAlign.center),
            ),
        ]),
        const SizedBox(height: 6),
        for (final row in _rows)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: ThemeColor(0xFFF0F0F4, 0xFF2A3152)))),
            child: Row(children: [
              Expanded(
                child: ReText(row.$1,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _ink,
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.visible),
              ),
              for (final (i, v) in row.$2.indexed)
                SizedBox(
                    width: cellWidth,
                    child: Center(child: _cell(v, bold: i > 0))),
            ]),
          ),
      ]),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.price,
    required this.selected,
    required this.onTap,
  });

  final ConsultationPlan plan;
  final PlanPrice price;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: ValueKey('counseling-plan-${plan.planType}'),
      onTap: onTap,
      child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
          decoration: BoxDecoration(
            color: selected ? const ThemeColor(0xFFFFF6F3, 0xFF382B39) : AppColors.whiteSec,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
                color: selected ? AppColors.primary : Colors.transparent,
                width: 2),
            boxShadow: selected
                ? null
                : const [
                    BoxShadow(
                        color: Color(0x0D14142A),
                        blurRadius: 18,
                        offset: Offset(0, 6))
                  ],
          ),
          child: Row(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                    color: selected ? AppColors.primary : const ThemeColor(0xFFCFD0DA, 0xFF4A5378),
                    width: selected ? 7 : 2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // A quiet line above the name, never a pill over the edge.
                    if (plan.recommended) ...[
                      const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.star_rounded, size: 14, color: AppColors.primary),
                        SizedBox(width: 3),
                        Flexible(
                          child: ReText('پیشنهاد ما',
                              fontSize: 11.5, fontWeight: FontWeight.w900, color: AppColors.primary),
                        ),
                      ]),
                      const SizedBox(height: 3),
                    ],
                    Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ReText(plan.name,
                              fontSize: 15, fontWeight: 1000, color: _ink),
                        ]),
                    if (price.months > 1) ...[
                      const SizedBox(height: 4),
                      Wrap(
                          spacing: 5,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (price.hasDiscount)
                              ReText(formatToman(price.baseTotal),
                                  fontSize: 11,
                                  color: _faint,
                                  decoration: TextDecoration.lineThrough),
                            ReText('${formatToman(price.total)} تومان یکجا',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: _muted),
                          ]),
                    ],
                  ]),
            ),
            const SizedBox(width: 8),
            // The monthly price is the number to compare; the total is beside the name.
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              ReText(formatToman(price.monthly),
                  key: ValueKey('counseling-monthly-${plan.planType}'),
                  fontSize: 19,
                  fontWeight: 1000,
                  color: _ink),
              const ReText('تومان در ماه',
                  fontSize: 11, fontWeight: FontWeight.w700, color: _muted),
            ]),
          ]),
        ),
    );
  }
}

class _GiftNote extends StatelessWidget {
  const _GiftNote();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: const ThemeColor(0xFFFFF6DC, 0xFF483B36),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(children: [
          const Icon(Icons.card_giftcard_rounded,
              size: 20, color: ThemeColor(0xFFB07D00, 0xFFF4D17B)),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(
                    text: 'هدیهٔ پلن‌های ۱ ساله: ',
                    style: TextStyle(
                        fontVariations:
                            AppFonts.fontVariations(FontWeight.w900))),
                const TextSpan(text: kYearlyGift),
              ]),
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: AppFonts.iranSansVar,
                fontVariations: AppFonts.fontVariations(FontWeight.w600),
                fontSize: 12,
                height: 1.8,
                color: const ThemeColor(0xFF5C4300, 0xFFF4D37B),
              ),
            ),
          ),
        ]),
      );
}

// --- first week, FAQ ---------------------------------------------------------

class _FirstWeek extends StatelessWidget {
  const _FirstWeek();

  static const _steps = [
    (
      'همان روز پرداخت',
      'مشاورتان در پیام‌های اپ به شما سلام می‌کند و از هدف و وضعیت درسی‌تان می‌پرسد.',
    ),
    (
      'روز بعد',
      'اولین برنامهٔ هفتگی در تقویم اپ قرار می‌گیرد و می‌توانید تایمر تسک‌ها را بزنید.',
    ),
    (
      'پایان هفته',
      'اولین تماس تلفنی؛ مشاور هفته را با شما مرور می‌کند و برنامهٔ هفتهٔ بعد را می‌چیند.',
    ),
  ];

  @override
  Widget build(BuildContext context) => _Card(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 4),
        child: Column(children: [
          for (final (i, s) in _steps.indexed)
            IntrinsicHeight(
              child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Column(children: [
                      const SizedBox(height: 6),
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: i == 0 ? AppColors.primary : _ink,
                          shape: BoxShape.circle,
                        ),
                      ),
                      if (i < _steps.length - 1)
                        Expanded(
                          child: Container(
                            width: 2,
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            color: const ThemeColor(0xFFE3E3EA, 0xFF2A3152),
                          ),
                        ),
                    ]),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ReText(s.$1,
                                  fontSize: 13.5,
                                  fontWeight: 1000,
                                  color: _ink,
                                  textAlign: TextAlign.right),
                              const SizedBox(height: 2),
                              ReText(s.$2,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: _muted,
                                  lineHeight: 1.9,
                                  textAlign: TextAlign.right,
                                  overflow: TextOverflow.visible),
                            ]),
                      ),
                    ),
                  ]),
            ),
        ]),
      );
}

class _Faq extends StatefulWidget {
  const _Faq({required this.q, required this.a});
  final String q;
  final String a;

  @override
  State<_Faq> createState() => _FaqState();
}

class _FaqState extends State<_Faq> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GestureDetector(
          onTap: () => setState(() => _open = !_open),
          behavior: HitTestBehavior.opaque,
          child: _Card(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: AnimatedSize(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.topCenter,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      Expanded(
                        child: ReText(widget.q,
                            fontSize: 13.5,
                            fontWeight: 1000,
                            color: _ink,
                            textAlign: TextAlign.right,
                            overflow: TextOverflow.visible),
                      ),
                      AnimatedRotation(
                        turns: _open ? 0.5 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: const Icon(Icons.expand_more_rounded,
                            size: 20, color: _faint),
                      ),
                    ]),
                    if (_open) ...[
                      const SizedBox(height: 6),
                      ReText(widget.a,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: _muted,
                          lineHeight: 1.9,
                          textAlign: TextAlign.right,
                          overflow: TextOverflow.visible),
                    ],
                  ]),
            ),
          ),
        ),
      );
}

class _TrustLine extends StatelessWidget {
  const _TrustLine();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(horizontal: 6),
        child: Row(children: [
          Icon(Icons.lock_outline_rounded, size: 15, color: _faint),
          SizedBox(width: 8),
          Expanded(
            child: ReText('پرداخت از درگاه امن بانکی، بدون تمدید خودکار',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _faint,
                textAlign: TextAlign.right),
          ),
        ]),
      );
}

// --- sticky bar --------------------------------------------------------------

/// The sticky bar. With the plans on screen: the button and what it is for.
/// Otherwise: the picked plan's monthly price (tap: back to the plans)
/// beside a short button.
class _BuyBar extends StatelessWidget {
  const _BuyBar({
    required this.choice,
    required this.plansAt,
    required this.onPlans,
    required this.onContinue,
  });

  final ConsultationChoice choice;

  /// Null while the plans are on screen; else which way they lie.
  final AxisDirection? plansAt;
  final VoidCallback onPlans;
  final VoidCallback onContinue;

  Widget _button(String label) => SizedBox(
        height: 52,
        child: ElevatedButton(
          key: const ValueKey('counseling-continue'),
          onPressed: onContinue,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            shape: const StadiumBorder(),
          ),
          child: ReText(label, fontSize: 14.5, fontWeight: 1000, color: Colors.white),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final summary =
        '${choice.plan.name}، ${durationAdjective(choice.months)}، ${formatToman(choice.price.total)} تومان';
    final away = plansAt;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.whiteSec,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        boxShadow: [
          BoxShadow(
              color: Color(0x1414142A), blurRadius: 24, offset: Offset(0, -8))
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: away == null
              ? Column(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(width: double.infinity, child: _button('انتخاب مشاور و ادامه')),
                  const SizedBox(height: 6),
                  ReText(summary,
                      key: const ValueKey('counseling-summary'),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _faint,
                      textAlign: TextAlign.center),
                ])
              : Row(children: [
                  Expanded(
                    child: GestureDetector(
                      key: const ValueKey('counseling-bar-plan'),
                      onTap: onPlans,
                      child: Container(
                        height: 52,
                        padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 8, 0),
                        decoration: BoxDecoration(
                            color: const ThemeColor(0xFFF5F5F9, 0xFF141930), borderRadius: BorderRadius.circular(26)),
                        child: Row(children: [
                          Expanded(
                            child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ReText(summary,
                                      key: const ValueKey('counseling-summary'),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: _muted,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis),
                                  ReText('ماهی ${formatToman(choice.price.monthly)} تومان',
                                      fontSize: 14.5, fontWeight: 1000, color: _ink),
                                ]),
                          ),
                          Container(
                            width: 28,
                            height: 28,
                            decoration: const BoxDecoration(color: AppColors.whiteSec, shape: BoxShape.circle),
                            child: Icon(
                                away == AxisDirection.up
                                    ? Icons.keyboard_arrow_up_rounded
                                    : Icons.keyboard_arrow_down_rounded,
                                size: 20,
                                color: _muted),
                          ),
                        ]),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(width: 120, child: _button('ادامه')),
                ]),
        ),
      ),
    );
  }
}

class _MonthChip extends StatelessWidget {
  const _MonthChip({
    super.key,
    required this.label,
    required this.note,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String note;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            color: AppColors.whiteSec,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: selected ? _ink : Colors.transparent,
                width: 2),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ReText(label,
                fontSize: 13,
                fontWeight: 1000,
                color: _ink,
                textAlign: TextAlign.center),
            ReText(note,
                fontSize: 10,
                fontWeight: FontWeight.w900,
                color: note == 'بدون تخفیف' ? _faint : const ThemeColor(0xFF1F9D61, 0xFF88E7BA),
                textAlign: TextAlign.center),
          ]),
        ),
      );
}

// --- question sheet ----------------------------------------------------------

class _QuestionSheet extends StatefulWidget {
  const _QuestionSheet({required this.send, required this.onSent});

  final Future<void> Function(String text) send;
  final VoidCallback onSent;

  @override
  State<_QuestionSheet> createState() => _QuestionSheetState();
}

class _QuestionSheetState extends State<_QuestionSheet> {
  final _controller = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await widget.send(text);
      if (mounted) widget.onSent();
    } catch (_) {
      if (!mounted) return;
      setState(() => _sending = false);
      showReToast(context, 'ارسال پیام ناموفق بود. دوباره امتحان کنید.',
          ReToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
              20, 12, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
          child: SafeArea(
            top: false,
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const ThemeColor(0xFFDCDCE4, 0xFF2A3152),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const ReText('سؤالتان را بپرسید',
                      fontSize: 17,
                      fontWeight: 1000,
                      color: _ink,
                      textAlign: TextAlign.right),
                  const SizedBox(height: 4),
                  const ReText('تیم سایمو در پیام‌های اپ پاسخ می‌دهد.',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: _faint,
                      textAlign: TextAlign.right),
                  const SizedBox(height: 14),
                  TextField(
                    key: const ValueKey('counseling-question'),
                    controller: _controller,
                    autofocus: true,
                    minLines: 3,
                    maxLines: 6,
                    textDirection: TextDirection.rtl,
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(
                      fontFamily: AppFonts.iranSansVar,
                      fontVariations: AppFonts.fontVariations(FontWeight.w500),
                      fontSize: 13.5,
                      color: _ink,
                    ),
                    decoration: InputDecoration(
                      hintText: 'سؤال خودتان را بنویسید',
                      hintStyle: TextStyle(
                        fontFamily: AppFonts.iranSansVar,
                        fontVariations: AppFonts.fontVariations(FontWeight.w500),
                        fontSize: 13,
                        color: const Color(0xFFA0A2AE),
                      ),
                      contentPadding: const EdgeInsets.all(14),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: const BorderSide(
                            color: ThemeColor(0xFFE3E3EA, 0xFF2A3152), width: 1.5),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide:
                            const BorderSide(color: _ink, width: 1.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      key: const ValueKey('counseling-question-send'),
                      onPressed: _controller.text.trim().isEmpty || _sending
                          ? null
                          : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _navy,
                        disabledBackgroundColor: _navy.withAlpha(110),
                        elevation: 0,
                        shape: const StadiumBorder(),
                      ),
                      child: _sending
                          ? const ReDotsLoader(dotRadius: 4)
                          : const ReText('ارسال برای تیم سایمو',
                              fontSize: 14,
                              fontWeight: 1000,
                              color: Colors.white),
                    ),
                  ),
                ]),
          ),
        ),
      );
}

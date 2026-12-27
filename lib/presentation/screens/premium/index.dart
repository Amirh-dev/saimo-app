import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:simo_learn/data/analytics/analytics_events.dart';
import 'package:simo_learn/data/analytics/app_analytics.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/premium/premium_repository.dart';
import 'package:simo_learn/presentation/screens/consultants/payment_tab.dart';
import 'package:simo_learn/presentation/screens/consultants/payment_tab_screen.dart';
import 'package:simo_learn/presentation/screens/consultants/payment_webview_screen.dart';
import 'package:simo_learn/presentation/screens/consultants/plans_sheet.dart'
    show durationAdjective, formatToman;
import 'package:simo_learn/presentation/screens/premium/premium_welcome_screen.dart';
import 'package:simo_learn/presentation/screens/premium/sample_report.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart'
    show errorText;
import 'package:simo_learn/presentation/widgets/modal.dart'
    show showFreePremiumMessage;
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:solar_icons/solar_icons.dart';

const _bg = ThemeColor(0xFFF6F7FA, 0xFF141930);
const _ink = AppColors.black1;
const _muted = ThemeColor(0xFF6B6F80, 0xFFA5ACCB);
const _gold = Color(0xFFF0C040);
const _goldInk = Color(0xFF4A3200);

/// Build with --dart-define=PREMIUM_PREVIEW=true to see the page with sample
/// plans when the server has premium off (or predates it). Paying is blocked.
const bool kPremiumPreview = bool.fromEnvironment('PREMIUM_PREVIEW');

bool _opening = false;

/// Opens the premium page when the admin has switched premium on; otherwise
/// (or on a server from before paid premium) the old "free for now" sheet.
Future<void> openPremium(BuildContext context, {required String source}) async {
  if (_opening) return;
  _opening = true;
  try {
    final repo = PremiumRepository(context.read<GraphQLRepository>());
    PremiumStatus? status;
    try {
      status = await repo.status().timeout(const Duration(seconds: 10));
    } catch (_) {
      status = null;
    }
    if (!context.mounted) return;
    var preview = false;
    if (kPremiumPreview && (status == null || !status.enabled)) {
      status = previewPremiumStatus;
      preview = true;
    }
    if (status == null || !status.enabled) {
      showFreePremiumMessage(context);
      return;
    }
    AppAnalytics.instance.premiumViewed(source: source, active: status.active);
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PremiumPlansScreen(
          repository: repo, initial: status, preview: preview),
    ));
  } finally {
    _opening = false;
  }
}

/// Sample plans for [kPremiumPreview]; real prices come from the admin panel.
const previewPremiumStatus = PremiumStatus(
  enabled: true,
  active: false,
  plans: [
    PremiumPlan(id: 'preview-1', durationMonths: 1, basePrice: 500000, price: 500000, discountPercent: 0, monthlyPrice: 500000, isDefault: false),
    PremiumPlan(id: 'preview-6', durationMonths: 6, basePrice: 3000000, price: 2700000, discountPercent: 10, monthlyPrice: 450000, isDefault: true, badge: 'محبوب‌ترین'),
    PremiumPlan(id: 'preview-12', durationMonths: 12, basePrice: 6000000, price: 4800000, discountPercent: 20, monthlyPrice: 400000, isDefault: false, badge: 'به‌صرفه‌ترین'),
  ],
);

/// The premium sales page. Starts with what premium gives, keeps a quick-buy
/// bar at the bottom, and takes plans and prices from the admin panel.
class PremiumPlansScreen extends StatefulWidget {
  const PremiumPlansScreen(
      {super.key, this.repository, this.initial, this.preview = false});

  final PremiumRepository? repository;
  final PremiumStatus? initial;

  /// Sample plans only: nothing is loaded or bought.
  final bool preview;

  @override
  State<PremiumPlansScreen> createState() => _PremiumPlansScreenState();
}

class _PremiumPlansScreenState extends State<PremiumPlansScreen> {
  late final PremiumRepository _repo =
      widget.repository ?? PremiumRepository(context.read<GraphQLRepository>());
  PremiumStatus? _status;
  Object? _error;
  String? _selectedId;
  bool _buying = false;

  /// The discount code the student applied, and what it takes off the
  /// selected plan (checked again when the plan changes).
  String? _code;
  PremiumDiscount? _discount;

  /// The plan cards, to tell when they are scrolled out of sight; the bar then
  /// says which plan the button pays for.
  final _plansKey = GlobalKey();
  final _listKey = GlobalKey();
  final _scroll = ScrollController();
  bool _plansAway = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _checkPlans() {
    final plans = _plansKey.currentContext?.findRenderObject() as RenderBox?;
    final list = _listKey.currentContext?.findRenderObject() as RenderBox?;
    if (list == null) return;
    // A card list the ListView has dropped is far above the screen.
    final away = plans == null ||
        !plans.attached ||
        plans.localToGlobal(Offset(0, plans.size.height)).dy <
            list.localToGlobal(Offset.zero).dy + 24;
    if (away != _plansAway) setState(() => _plansAway = away);
  }

  void _showPlans() => _scroll.animateTo(0,
      duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial != null) {
      _apply(initial);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
  }

  void _apply(PremiumStatus status) {
    _status = status;
    _error = null;
    final plans = status.plans;
    if (plans.isEmpty) {
      _selectedId = null;
    } else if (!plans.any((p) => p.id == _selectedId)) {
      _selectedId =
          plans.firstWhere((p) => p.isDefault, orElse: () => plans.first).id;
    }
  }

  Future<void> _load() async {
    if (widget.preview) return;
    setState(() => _error = null);
    try {
      final status = await _repo.status();
      if (mounted) setState(() => _apply(status));
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  PremiumPlan? get _selected {
    final plans = _status?.plans ?? const <PremiumPlan>[];
    for (final p in plans) {
      if (p.id == _selectedId) return p;
    }
    return null;
  }

  Future<void> _buy() async {
    final plan = _selected;
    if (plan == null || _buying) return;
    if (widget.preview) {
      showReToast(context, 'این صفحه فقط پیش‌نمایش است و پرداخت در آن فعال نیست.',
          ReToastType.info);
      return;
    }
    setState(() => _buying = true);
    // Web: open the tab inside the tap, or the browser blocks it.
    PaymentTab? tab;
    if (kIsWeb) tab = openPaymentTab();
    try {
      final key =
          '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(0x7fffffff)}';
      final renewal = _status?.active ?? false;
      final discount = _discount?.valid == true ? _discount : null;
      AppAnalytics.instance.premiumCheckoutBegan(
          months: plan.durationMonths, amountToman: discount?.finalPrice ?? plan.price, renewal: renewal);
      final start = await _repo.purchase(plan.id, key, discountCode: discount?.code);
      if (start.succeeded) {
        tab?.close();
        _logPurchase(start, plan, renewal);
        await _bought(start);
        return;
      }
      final redirect = start.redirectUrl;
      if (redirect == null) {
        tab?.close();
        AppAnalytics.instance.premiumCheckoutEnded('error');
        if (mounted) {
          showReToast(context, 'پرداخت شروع نشد. لطفاً دوباره امتحان کنید.',
              ReToastType.error);
        }
        return;
      }
      tab?.navigate(redirect);
      if (!mounted) return;
      await Navigator.of(context).push<PaymentWebViewResult>(MaterialPageRoute(
        builder: (_) => kIsWeb
            ? PaymentTabScreen(
                redirectURL: redirect,
                tab: tab,
                checkStatus: () async =>
                    (await _repo.purchaseStatus(start.id)).status,
              )
            : PaymentWebViewScreen(redirectURL: redirect),
      ));
      // Ask the server, whatever way the payment screen closed: the bank may
      // have finished even if the student left early.
      var status = await _repo
          .purchaseStatus(start.id)
          .catchError((Object _) => start);
      for (var i = 0; i < 3 && status.pending; i++) {
        await Future<void>.delayed(const Duration(seconds: 2));
        status = await _repo
            .purchaseStatus(start.id)
            .catchError((Object _) => status);
      }
      if (!mounted) return;
      if (status.succeeded) {
        _logPurchase(status, plan, renewal);
        await _bought(status);
      } else if (status.pending) {
        AppAnalytics.instance.premiumCheckoutEnded('pending');
        showReToast(
            context,
            'پرداخت شما در حال تأیید است. چند دقیقهٔ دیگر دوباره سر بزنید.',
            ReToastType.info);
      } else {
        AppAnalytics.instance.premiumCheckoutEnded('failed');
        showReToast(context, 'پرداخت انجام نشد.', ReToastType.error);
      }
    } catch (error) {
      tab?.close();
      AppAnalytics.instance.premiumCheckoutEnded('error');
      final rejected = premiumDiscountRejection(error);
      if (rejected != null && mounted) {
        // The code changed since it was applied: drop it and say why.
        setState(() { _code = null; _discount = null; });
        showReToast(context, premiumDiscountMessage(rejected), ReToastType.error);
        return;
      }
      if (mounted) {
        showReToast(
            context,
            errorText(error, 'خرید ناموفق بود. لطفاً دوباره امتحان کنید.'),
            ReToastType.error);
      }
    } finally {
      if (mounted) setState(() => _buying = false);
    }
  }

  void _logPurchase(PremiumPurchase purchase, PremiumPlan plan, bool renewal) =>
      AppAnalytics.instance.premiumPurchased(
          transactionId: purchase.id,
          months: plan.durationMonths,
          amountToman: _discount?.valid == true ? _discount!.finalPrice : plan.price,
          renewal: renewal);

  /// Checks [code] on the selected plan; returns why it cannot be used, or
  /// null once it is applied.
  Future<String?> _applyCode(String code) async {
    final plan = _selected;
    if (plan == null) return 'ابتدا یک دوره را انتخاب کنید.';
    if (widget.preview) return 'این صفحه فقط پیش‌نمایش است.';
    try {
      final discount = await _repo.previewDiscount(plan.id, code.trim());
      AppAnalytics.instance.discountChecked(discount.status);
      if (!discount.valid) return premiumDiscountMessage(discount.status);
      if (mounted) setState(() { _code = discount.code; _discount = discount; });
      return null;
    } catch (_) {
      return 'بررسی کد تخفیف ناموفق بود. لطفاً دوباره امتحان کنید.';
    }
  }

  void _selectPlan(String id) {
    setState(() => _selectedId = id);
    final code = _code;
    if (code == null) return;
    // Another plan: the same code may take off a different amount, or not fit.
    setState(() => _discount = null);
    _applyCode(code).then((why) {
      if (why != null && mounted) {
        setState(() => _code = null);
        showReToast(context, why, ReToastType.info);
      }
    });
  }

  Future<void> _openCodeSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.whiteSec,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _CodeSheet(onApply: _applyCode),
    );
  }

  Future<void> _bought(PremiumPurchase purchase) async {
    await _load();
    if (!mounted) return;
    await PremiumWelcomeScreen.show(context, until: purchase.premiumUntil);
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    Widget body;
    if (status == null && _error == null) {
      body = const Center(
          child: ReDotsLoader(color: AppColors.primary, dotRadius: 5));
    } else if (status == null) {
      body = _ErrorView(onRetry: _load);
    } else {
      body = _content(status);
    }
    final plans = status?.plans ?? const <PremiumPlan>[];
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          backgroundColor: _bg,
          surfaceTintColor: _bg,
          elevation: 0,
          centerTitle: true,
          foregroundColor: _ink,
          title: const ReText('اشتراک ویژه',
              fontSize: 16, fontWeight: FontWeight.w800, color: _ink),
        ),
        body: body,
        bottomNavigationBar: status != null && status.enabled && plans.isNotEmpty
            ? _QuickBuyBar(
                selected: _selected,
                showPlan: _plansAway,
                onPlanTap: _showPlans,
                active: status.active,
                until: status.until,
                buying: _buying,
                discount: _discount?.valid == true ? _discount : null,
                checkingCode: _code != null && _discount == null,
                onBuy: _buy,
                onCode: widget.preview ? null : _openCodeSheet,
                onClearCode: () => setState(() { _code = null; _discount = null; }),
              )
            : null,
      ),
    );
  }

  Widget _content(PremiumStatus status) {
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _load,
      child: NotificationListener<ScrollNotification>(
        onNotification: (_) {
          _checkPlans();
          return false;
        },
        child: ListView(
        key: _listKey,
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          if (status.active) ...[
            _ActiveCard(until: status.until),
            const SizedBox(height: 18),
          ] else if (status.endedAt != null) ...[
            _EndedCard(endedAt: status.endedAt!),
            const SizedBox(height: 18),
          ],
          // Plans first: the user wants the price seen before the benefits.
          if (status.enabled && status.plans.isNotEmpty) ...[
            const SizedBox(height: 8),
            _Heading(status.active
                ? 'تمدید اشتراک'
                : 'یک دوره را انتخاب کنید'),
            const SizedBox(height: 12),
            Column(key: _plansKey, children: [
              for (final plan in status.plans) ...[
                _PlanTile(
                  plan: plan,
                  selected: plan.id == _selectedId,
                  onTap: () => _selectPlan(plan.id),
                ),
                const SizedBox(height: 10),
              ],
            ]),
          ] else ...[
            const _Note(
                'فروش اشتراک ویژه فعلاً بسته است. به‌زودی دوباره باز می‌شود.'),
          ],
          const SizedBox(height: 26),
          const _Heading('با اشتراک ویژه چه چیزهایی به دست می‌آورید؟'),
          const SizedBox(height: 12),
          const _Benefit(
            icon: SolarIconsBold.bookBookmark,
            iconBg: Color(0xFFE6DCFF),
            iconColor: Color(0xFF7A55D6),
            title: 'فلش‌کارت نامحدود',
            body:
                'بدون اشتراک می‌توانید ۵۰ کارت سؤال و جواب، ۵۰ کارت جای خالی و ۵ کارت روی عکس بسازید. با اشتراک ویژه هر چقدر بخواهید کارت می‌سازید و همه را با جعبهٔ لایتنر مرور می‌کنید.',
          ),
          const SizedBox(height: 12),
          const _Benefit(
            icon: SolarIconsBold.microphone,
            iconBg: Color(0xFFFFE0CC),
            iconColor: ThemeColor(0xFFD9622B, 0xFFE9A586),
            title: 'بلاک، ویس و عکس نامحدود در جزوه',
            body:
                'در جزوه‌هایتان می‌توانید توضیح درس را با صدای خودتان ضبط کنید یا از جزوهٔ کلاس عکس بگذارید. بدون اشتراک، در همهٔ جزوه‌ها روی هم ۱۰ ویس، ۱۰ عکس و ۲۰ بلاک مثل تعریف، نکته، جدول و تست جا دارید. ویس و عکسی که وسط متن می‌گذارید هم جزو همین تعداد حساب می‌شود؛ تیتر و متن ساده همیشه آزادند. با اشتراک ویژه این سقف‌ها برداشته می‌شود.',
          ),
          const SizedBox(height: 12),
          const _SkinsBenefit(),
          const SizedBox(height: 12),
          const _LegendBenefit(),
          const SizedBox(height: 12),
          const _ReportBenefit(),
          const SizedBox(height: 12),
          const _Benefit(
            icon: SolarIconsBold.chatRoundDots,
            iconBg: Color(0xFFFFF1D6),
            iconColor: ThemeColor(0xFFC98A00, 0xFFF4CE7B),
            title: 'پاسخ سریع‌تر',
            body: 'پیام‌های شما به تیم سایمو زودتر از بقیه بررسی می‌شود.',
          ),
          const SizedBox(height: 26),
          const _Heading('رایگان و ویژه کنار هم'),
          const SizedBox(height: 12),
          const _CompareTable(),
          const SizedBox(height: 8),
          const _TrustLine(
            icon: SolarIconsOutline.lockKeyhole,
            text: 'پرداخت از درگاه امن بانکی انجام می‌شود.',
          ),
          const _TrustLine(
            icon: SolarIconsOutline.restart,
            text:
                'تمدید خودکار ندارد؛ هر وقت خواستید، خودتان تمدید می‌کنید.',
          ),
          const SizedBox(height: 26),
          const _Heading('سؤال‌های رایج'),
          const SizedBox(height: 12),
          const _Faq(
            q: 'آیا امکانات رایگان کمتر می‌شود؟',
            a: 'نه. تایمر، برنامه، تسک‌ها، یادآورها، آمار هفته، نوشتن جزوه و مرور کارت‌ها برای همه رایگان می‌ماند.',
          ),
          const _Faq(
            q: 'اگر الان تمدید کنم، روزهای باقی‌مانده چه می‌شود؟',
            a: 'روزهای باقی‌مانده از بین نمی‌رود و به دورهٔ جدید اضافه می‌شود.',
          ),
        ],
      ),
      ),
    );
  }
}

/// «۱۵ خرداد ۱۴۰۶».
String jalaliDate(DateTime date) {
  final j = Jalali.fromDateTime(date.toLocal());
  return convertToPersianNumbers('${j.day} ${j.formatter.mN} ${j.year}');
}

/// The end premium would have after buying [months] now.
DateTime premiumEndAfter(DateTime? until, int months, DateTime now) {
  final from = until != null && until.isAfter(now) ? until : now;
  return DateTime(from.year, from.month + months, from.day, from.hour,
      from.minute, from.second);
}

// ---------------------------------------------------------------------------

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => ReText(text,
      fontSize: 17,
      fontWeight: FontWeight.w900,
      color: _ink,
      textAlign: TextAlign.right,
      overflow: TextOverflow.visible);
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.gradient});
  final Widget child;
  final List<Color>? gradient;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: gradient == null ? AppColors.whiteSec : null,
          gradient: gradient == null
              ? null
              : LinearGradient(
                  colors: gradient!,
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter),
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [
            BoxShadow(
                color: Color(0x0F23232B), blurRadius: 14, offset: Offset(0, 4))
          ],
        ),
        child: child,
      );
}

class _BenefitTitle extends StatelessWidget {
  const _BenefitTitle(
      {required this.icon,
      required this.iconBg,
      required this.iconColor,
      required this.title});
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;

  @override
  Widget build(BuildContext context) => Row(children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
              color: iconBg, borderRadius: BorderRadius.circular(11)),
          child: Icon(icon, size: 19, color: iconColor),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ReText(title,
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: _ink,
              textAlign: TextAlign.right,
              overflow: TextOverflow.visible),
        ),
      ]);
}

class _Body extends StatelessWidget {
  const _Body(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => ReText(text,
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: _muted,
      lineHeight: 1.9,
      textAlign: TextAlign.right,
      overflow: TextOverflow.visible);
}

class _Benefit extends StatelessWidget {
  const _Benefit(
      {required this.icon,
      required this.iconBg,
      required this.iconColor,
      required this.title,
      required this.body});
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => _Card(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _BenefitTitle(
              icon: icon, iconBg: iconBg, iconColor: iconColor, title: title),
          const SizedBox(height: 8),
          _Body(body),
        ]),
      );
}

class _Skin extends StatelessWidget {
  const _Skin(this.name, this.colors);
  final String name;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
              colors: colors,
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter),
          borderRadius: BorderRadius.circular(16),
        ),
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
        child: Image.asset('assets/images/premium/skin_$name.png',
            fit: BoxFit.contain, alignment: Alignment.bottomCenter),
      );
}

class _SkinsBenefit extends StatelessWidget {
  const _SkinsBenefit();

  @override
  Widget build(BuildContext context) => _Card(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _BenefitTitle(
            icon: SolarIconsBold.crown,
            iconBg: Color(0xFFF1ECFF),
            iconColor: Color(0xFF7A5AF0),
            title: 'اسکین‌ها و آیتم‌های ویژه برای موچی',
          ),
          const SizedBox(height: 8),
          const _Body(
              'جادوگر، سامورایی، گارد جاویدان، فضانورد و شخصیت‌های دیگر، هر کدام در دو نسخه. مو، لباس، کلاه، دستبند، تتو و همراه‌های ویژه را هم می‌توانید به دلخواه با هم ترکیب کنید. در هر دسته چند آیتم از همان ابتدا باز است و بقیه با ۵۰ تا ۱۰۰۰ ساعت مطالعه باز می‌شوند.'),
          const SizedBox(height: 12),
          SizedBox(
            height: 92,
            child: Row(children: [
              for (final (i, s) in const [
                ('north', [ThemeColor(0xFFDDE6EE, 0xFF223657), Color(0xFFB4C6D6)]),
                ('samurai', [ThemeColor(0xFFE2E6F7, 0xFF212B54), Color(0xFFB4BDE6)]),
                ('astronaut', [Color(0xFF1E2450), Color(0xFF0E1230)]),
                ('dragon', [ThemeColor(0xFFDFF3D8, 0xFF294439), Color(0xFFA9DC98)]),
              ].indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: _Skin(s.$1, s.$2)),
              ],
            ]),
          ),
        ]),
      );
}

class _LegendBenefit extends StatelessWidget {
  const _LegendBenefit();

  @override
  Widget build(BuildContext context) => const _Card(
        gradient: [ThemeColor(0xFFFFFBF0, 0xFF443936), ThemeColor(0xFFFFF3D6, 0xFF493C36)],
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _BenefitTitle(
            icon: SolarIconsBold.stars,
            iconBg: Color(0xFFFFE9A8),
            iconColor: ThemeColor(0xFFB07800, 0xFFF4CE7B),
            title: 'نسخهٔ افسانه‌ای، جایزهٔ ساعت‌های مطالعه',
          ),
          SizedBox(height: 10),
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            SizedBox(
              width: 92,
              height: 100,
              child: _Skin('legend', [Color(0xFF3A2A10), Color(0xFF1A1206)]),
            ),
            SizedBox(width: 12),
            Expanded(
              child: _Body(
                  'بعضی اسکین‌ها نسخهٔ طلایی دارند که فقط با ساعت مطالعه باز می‌شود. یعنی این نسخه را نمی‌توان فقط خرید؛ باید ساعت‌هایش را هم درس خوانده باشید.'),
            ),
          ]),
        ]),
      );
}

class _ReportBenefit extends StatelessWidget {
  const _ReportBenefit();

  static const _sample = sampleReportAsset;

  void _open(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => Scaffold(
        backgroundColor: const Color(0xFF15151B),
        appBar: AppBar(
          backgroundColor: const Color(0xFF15151B),
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          title: const ReText('نمونهٔ گزارش هفتگی',
              fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white),
        ),
        body: InteractiveViewer(
          maxScale: 5,
          child: Center(child: Image.asset(_sample)),
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Builder(
            builder: (context) => FilledButton.icon(
              key: const ValueKey('premium-sample-pdf-viewer'),
              onPressed: () => shareSampleReport(context),
              icon: const Icon(SolarIconsOutline.download, size: 20),
              label: const ReText(sampleReportLabel, fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) => _Card(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _BenefitTitle(
            icon: SolarIconsBold.chart,
            iconBg: Color(0xFFFFEDE6),
            iconColor: AppColors.primary,
            title: 'گزارش کامل از درس‌خواندنتان',
          ),
          const SizedBox(height: 8),
          const _Body(
              'ببینید در چه ساعت‌هایی درس می‌خوانید، هر درس چقدر وقت گرفته، دقت تست‌هایتان در هر درس چقدر است و هفته به هفته چقدر پیشرفت کرده‌اید. هر هفته هم یک گزارش PDF برایتان آماده می‌شود که می‌توانید برای پدر و مادر یا مشاورتان بفرستید.'),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => _open(context),
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 16, 10, 14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [ThemeColor(0xFFF1ECFF, 0xFF272651), ThemeColor(0xFFFFE9F2, 0xFF3A2643)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Center(
                child: Transform.rotate(
                  angle: 0.035,
                  child: Container(
                    width: 200,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: const [
                        BoxShadow(
                            color: Color(0x2E3B3552),
                            blurRadius: 16,
                            offset: Offset(0, 6))
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.asset(_sample, fit: BoxFit.cover),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: _OutlineButton(
                  label: 'دیدن نمونهٔ گزارش', onTap: () => _open(context)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _OutlineButton(
                  key: const ValueKey('premium-sample-pdf'),
                  label: sampleReportLabel,
                  icon: SolarIconsOutline.download,
                  onTap: () => shareSampleReport(context)),
            ),
          ]),
        ]),
      );
}

class _OutlineButton extends StatelessWidget {
  const _OutlineButton({super.key, required this.label, required this.onTap, this.icon});
  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const ThemeColor(0xFFE2E3EA, 0xFF2A3152), width: 1.5),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[
                Icon(icon, size: 17, color: AppColors.primary),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: ReText(label,
                    fontSize: 13.5, fontWeight: FontWeight.w800, color: _ink, maxLines: 1),
              ),
            ]),
          ),
        ),
      );
}

class _CompareTable extends StatelessWidget {
  const _CompareTable();

  static const _rows = <(String, String?, String?)>[
    ('تایمر، برنامهٔ روزانه، تسک‌ها و یادآور', '✓', '✓'),
    ('نوشتن جزوه و مرور جعبهٔ لایتنر', '✓', '✓'),
    ('کارت سؤال و جواب و جای خالی', '۵۰ تا', 'نامحدود'),
    ('کارت روی عکس', '۵ تا', 'نامحدود'),
    ('ویس در جزوه‌ها، چه بلاک چه وسط متن', '۱۰ تا', 'نامحدود'),
    ('عکس در جزوه‌ها، چه بلاک چه وسط متن', '۱۰ تا', 'نامحدود'),
    ('بلاک‌های جزوه به جز تیتر و متن', '۲۰ تا', 'نامحدود'),
    ('کمد موچی و آیتم‌های ساعت مطالعه', '✓', '✓'),
    ('اسکین‌های ویژه', null, '✓'),
    ('مو، لباس، کلاه و آیتم‌های ویژهٔ موچی', null, '✓'),
    ('نسخه‌های افسانه‌ای', null, '✓'),
    ('گزارش هفتگی PDF', null, '✓'),
    ('پاسخ تیم سایمو', 'عادی', 'سریع‌تر'),
  ];

  Widget _cell(String? v, {bool premium = false}) {
    if (v == null) {
      return Container(
          width: 12,
          height: 2.5,
          decoration: BoxDecoration(
              color: const ThemeColor(0xFFC9CBD4, 0xFF2A3152),
              borderRadius: BorderRadius.circular(2)));
    }
    if (v == '✓') {
      return Icon(Icons.check_rounded,
          size: 20, color: premium ? AppColors.primary : AppColors.success);
    }
    return ReText(v,
        fontSize: 12,
        fontWeight: FontWeight.w800,
        color: premium ? AppColors.primary : _muted,
        textAlign: TextAlign.center);
  }

  @override
  Widget build(BuildContext context) => _Card(
        child: Column(children: [
          const Row(children: [
            Expanded(child: SizedBox()),
            SizedBox(
                width: 62,
                child: ReText('رایگان',
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: _muted,
                    textAlign: TextAlign.center)),
            SizedBox(
                width: 62,
                child: ReText('ویژه',
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary,
                    textAlign: TextAlign.center)),
          ]),
          for (final r in _rows) ...[
            const Divider(height: 18, color: ThemeColor(0xFFF0F1F5, 0xFF141930)),
            Row(children: [
              Expanded(
                child: ReText(r.$1,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: _ink,
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.visible),
              ),
              SizedBox(width: 62, child: Center(child: _cell(r.$2))),
              SizedBox(
                  width: 62,
                  child: Center(child: _cell(r.$3, premium: true))),
            ]),
          ],
        ]),
      );
}

class _PlanTile extends StatelessWidget {
  const _PlanTile(
      {required this.plan, required this.selected, required this.onTap});
  final PremiumPlan plan;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final badge = plan.badge;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? const ThemeColor(0xFFFFF6F3, 0xFF382B39) : AppColors.whiteSec,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: selected ? AppColors.primary : const ThemeColor(0xFFE8E9EF, 0xFF2A3152),
                width: selected ? 2 : 1.5),
          ),
          child: Row(children: [
            _Radio(on: selected),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // A quiet line above the name, never a pill over the edge.
                    if (badge != null) ...[
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.star_rounded, size: 14, color: AppColors.primary),
                        const SizedBox(width: 3),
                        ReText(badge,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            color: AppColors.primary),
                      ]),
                      const SizedBox(height: 3),
                    ],
                    Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ReText(durationAdjective(plan.durationMonths),
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              color: _ink),
                          if (plan.discounted)
                            _DiscountChip(plan.discountPercent),
                        ]),
                    if (plan.durationMonths > 1) ...[
                      const SizedBox(height: 4),
                      Wrap(
                          spacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (plan.discounted)
                              ReText(formatToman(plan.basePrice),
                                  fontSize: 11.5,
                                  color: const Color(0xFFA0A3B0),
                                  decoration: TextDecoration.lineThrough),
                            ReText('${formatToman(plan.price)} تومان یکجا',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: _muted),
                          ]),
                    ],
                  ]),
            ),
            const SizedBox(width: 8),
            // The monthly price is the number to compare; the total is above.
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              ReText(formatToman(plan.perMonth),
                  fontSize: 19, fontWeight: FontWeight.w900, color: _ink),
              const ReText('تومان در ماه',
                  fontSize: 11, fontWeight: FontWeight.w700, color: _muted),
            ]),
          ]),
        ),
    );
  }
}

class _Radio extends StatelessWidget {
  const _Radio({required this.on});
  final bool on;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
              color: on ? AppColors.primary : const ThemeColor(0xFFCFD1DA, 0xFF4A5378),
              width: on ? 7 : 2),
        ),
      );
}

class _DiscountChip extends StatelessWidget {
  const _DiscountChip(this.percent);
  final int percent;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
        decoration: BoxDecoration(
          color: const ThemeColor(0xFFE3F8EC, 0xFF214145),
          borderRadius: BorderRadius.circular(8),
        ),
        child: ReText(convertToPersianNumbers('$percent٪ تخفیف'),
            fontSize: 11, fontWeight: FontWeight.w800, color: const ThemeColor(0xFF12924F, 0xFF80EFB5)),
      );
}

class _TrustLine extends StatelessWidget {
  const _TrustLine({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 17, color: _muted),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ReText(text,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: _muted,
                lineHeight: 1.8,
                textAlign: TextAlign.right,
                overflow: TextOverflow.visible),
          ),
        ]),
      );
}

class _Faq extends StatelessWidget {
  const _Faq({required this.q, required this.a});
  final String q;
  final String a;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: _Card(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ReText(q,
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                color: _ink,
                textAlign: TextAlign.right,
                overflow: TextOverflow.visible),
            const SizedBox(height: 6),
            _Body(a),
          ]),
        ),
      );
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const ThemeColor(0xFFFFF6E0, 0xFF473B36),
          borderRadius: BorderRadius.circular(16),
        ),
        child: ReText(text,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: _goldInk,
            textAlign: TextAlign.right,
            overflow: TextOverflow.visible),
      );
}

class _ActiveCard extends StatelessWidget {
  const _ActiveCard({required this.until});
  final DateTime? until;

  @override
  Widget build(BuildContext context) {
    final end = until;
    final days = end == null
        ? null
        : max(0, (end.difference(DateTime.now()).inHours / 24).ceil());
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            colors: [Color(0xFF2A2350), Color(0xFF161A2E)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(children: [
        Image.asset('assets/images/premium_crown.png', width: 44, height: 44),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const ReText('اشتراک ویژهٔ شما فعال است',
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                textAlign: TextAlign.right),
            const SizedBox(height: 4),
            ReText(
                end == null
                    ? 'اشتراک شما تاریخ پایان ندارد.'
                    : 'تا ${jalaliDate(end)}',
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xCCFFFFFF),
                textAlign: TextAlign.right),
          ]),
        ),
        if (days != null)
          Column(children: [
            ReText(convertToPersianNumbers('$days'),
                fontSize: 22, fontWeight: FontWeight.w900, color: _gold),
            const ReText('روز مانده',
                fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xCCFFFFFF)),
          ]),
      ]),
    );
  }
}

/// «اشتراک شما تمام شد»: a paid period is over; the page below renews it.
class _EndedCard extends StatelessWidget {
  const _EndedCard({required this.endedAt});
  final DateTime endedAt;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('premium-ended'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const ThemeColor(0xFFFFF4E5, 0xFF3A3539),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFF5C98A)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: const ThemeColor(0xFFFFE2B8, 0xFF433A39), borderRadius: BorderRadius.circular(14)),
          child: const Icon(Icons.hourglass_bottom_rounded, color: ThemeColor(0xFFB7791F, 0xFFEAC185)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ReText('اشتراک ویژهٔ شما ${jalaliDate(endedAt)} تمام شد',
                fontSize: 15, fontWeight: FontWeight.w900, color: _ink, textAlign: TextAlign.right),
            const SizedBox(height: 4),
            const ReText(
                'اسکین‌ها و آیتم‌های ویژهٔ موچی و گزارش هفتگی فعلاً بسته شده‌اند. با تمدید اشتراک، دوباره به همهٔ آن‌ها دسترسی خواهید داشت.',
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: _muted,
                lineHeight: 1.8,
                overflow: TextOverflow.visible,
                textAlign: TextAlign.right),
          ]),
        ),
      ]),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.wifi_off_rounded,
                size: 40, color: _muted),
            const SizedBox(height: 12),
            const ReText('اطلاعات اشتراک دریافت نشد.',
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: _ink,
                textAlign: TextAlign.center),
            const SizedBox(height: 16),
            SizedBox(
                width: 160,
                child: _OutlineButton(label: 'تلاش دوباره', onTap: onRetry)),
          ]),
        ),
      );
}

/// Sticky bar: pick a length and pay without scrolling to the plans.
class _QuickBuyBar extends StatelessWidget {
  Widget _payButton(String label) => SizedBox(
        height: 52,
        child: ElevatedButton(
          onPressed: buying || selected == null ? null : onBuy,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            disabledBackgroundColor: AppColors.primary.withAlpha(150),
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          child: buying
              ? const ReDotsLoader(dotRadius: 4)
              : ReText(label, fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white),
        ),
      );

  /// The code link, the applied code with «حذف», or «checking».
  Widget _codeLine() {
    final discount = this.discount;
    if (discount != null) {
      return Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: ReText('${formatToman(discount.discountAmount)} تومان تخفیف با کد \u2066${discount.code}\u2069',
              key: const ValueKey('premium-code-applied'),
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: const ThemeColor(0xFF0F8A4B, 0xFF7EF1B6)),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: onClearCode,
          child: const ReText('حذف', fontSize: 11.5, fontWeight: FontWeight.w800, color: _muted),
        ),
      ]);
    }
    if (checkingCode) {
      return const ReText('در حال بررسی کد تخفیف…', fontSize: 11.5, color: _muted);
    }
    if (onCode == null) return const SizedBox.shrink();
    return GestureDetector(
      key: const ValueKey('premium-code-open'),
      onTap: onCode,
      child: const ReText('کد تخفیف دارید؟', fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.primary),
    );
  }

  const _QuickBuyBar({
    required this.selected,
    required this.showPlan,
    required this.onPlanTap,
    required this.active,
    required this.until,
    required this.buying,
    required this.onBuy,
    this.discount,
    this.checkingCode = false,
    this.onCode,
    this.onClearCode,
  });

  final PremiumDiscount? discount;
  final bool checkingCode;

  /// Null hides «کد تخفیف دارید؟» (the preview).
  final VoidCallback? onCode;
  final VoidCallback? onClearCode;
  final PremiumPlan? selected;

  /// The plan cards are scrolled away: name the plan and its monthly price.
  final bool showPlan;
  final VoidCallback onPlanTap;
  final bool active;
  final DateTime? until;
  final bool buying;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final selected = this.selected;
    final end = selected == null
        ? null
        : premiumEndAfter(until, selected.durationMonths, DateTime.now());
    final total = selected == null ? null : discount?.finalPrice ?? selected.price;
    final monthly = selected == null
        ? null
        : discount == null
            ? selected.perMonth
            : (total! / selected.durationMonths.clamp(1, 1200)).round();
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.whiteSec,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: [
          BoxShadow(
              color: Color(0x1A23232B), blurRadius: 20, offset: Offset(0, -4))
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            // Cards in sight: just the button. Scrolled away: the plan and its
            // monthly price beside a short button; tapping it goes to the cards.
            if (showPlan && selected != null)
              Row(children: [
                Expanded(
                  child: GestureDetector(
                    key: const ValueKey('premium-bar-plan'),
                    onTap: onPlanTap,
                    child: Container(
                      height: 52,
                      padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 8, 0),
                      decoration: BoxDecoration(
                          color: const ThemeColor(0xFFF5F5F9, 0xFF141930), borderRadius: BorderRadius.circular(16)),
                      child: Row(children: [
                        Expanded(
                          child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ReText('${durationAdjective(selected.durationMonths)}، ${formatToman(total!)} تومان',
                                    fontSize: 11, fontWeight: FontWeight.w700, color: _muted),
                                ReText('ماهی ${formatToman(monthly!)} تومان',
                                    fontSize: 14.5, fontWeight: FontWeight.w900, color: _ink),
                              ]),
                        ),
                        Container(
                          width: 28,
                          height: 28,
                          decoration: const BoxDecoration(color: AppColors.whiteSec, shape: BoxShape.circle),
                          child: const Icon(Icons.keyboard_arrow_up_rounded, size: 20, color: _muted),
                        ),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(width: 132, child: _payButton(active ? 'تمدید' : 'پرداخت')),
              ])
            else
              SizedBox(
                width: double.infinity,
                child: _payButton(selected == null
                    ? 'یک دوره را انتخاب کنید'
                    : '${active ? 'تمدید' : 'پرداخت و فعال‌سازی'}، ${formatToman(total!)} تومان'),
              ),
            const SizedBox(height: 8),
            // One small row: the discount code, and until when premium lasts.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(children: [
                Expanded(
                  child: Align(alignment: AlignmentDirectional.centerStart, child: _codeLine()),
                ),
                if (end != null) ...[
                  const SizedBox(width: 8),
                  ReText('فعال تا ${jalaliDate(end)}',
                      fontSize: 11.5, fontWeight: FontWeight.w600, color: _muted),
                ],
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Typing a discount code; stays open with the reason when it cannot be used.
class _CodeSheet extends StatefulWidget {
  const _CodeSheet({required this.onApply});
  final Future<String?> Function(String code) onApply;

  @override
  State<_CodeSheet> createState() => _CodeSheetState();
}

class _CodeSheetState extends State<_CodeSheet> {
  final _field = TextEditingController();
  String? _error;
  bool _checking = false;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_field.text.trim().isEmpty || _checking) return;
    setState(() { _checking = true; _error = null; });
    final why = await widget.onApply(_field.text);
    if (!mounted) return;
    if (why == null) {
      Navigator.of(context).pop();
    } else {
      setState(() { _checking = false; _error = why; });
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
          child: SafeArea(
            top: false,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const ReText('کد تخفیف', fontSize: 16, fontWeight: FontWeight.w900, color: _ink),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('premium-code-field'),
                controller: _field,
                autofocus: true,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.characters,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  hintText: 'کد را اینجا بنویسید',
                  filled: true,
                  fillColor: const ThemeColor(0xFFF4F5F8, 0xFF141930),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                ReText(_error!,
                    key: const ValueKey('premium-code-error'),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: const ThemeColor(0xFFD14343, 0xFFE38C8C),
                    overflow: TextOverflow.visible),
              ],
              const SizedBox(height: 14),
              SizedBox(
                height: 50,
                child: FilledButton(
                  key: const ValueKey('premium-code-apply'),
                  onPressed: _checking ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _checking
                      ? const ReDotsLoader(dotRadius: 4)
                      : const ReText('اعمال کد', fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white),
                ),
              ),
            ]),
          ),
        ),
      );
}

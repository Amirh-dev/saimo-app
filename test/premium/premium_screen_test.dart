import 'dart:io';
import 'dart:ui' as ui;

import 'package:ferry/ferry.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gql_exec/gql_exec.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/data/auth/token_storage.dart';
import 'package:simo_learn/data/graphql/graphql_console_logger.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/premium/premium_repository.dart';
import 'package:simo_learn/presentation/screens/premium/index.dart';
import '../tasks/support/app_fonts.dart';

Map<String, dynamic> _plan(String id, int months, int base, int price,
        {String? badge, bool isDefault = false}) =>
    {
      'id': id,
      'durationMonths': months,
      'basePrice': base,
      'price': price,
      'discountPercent': base == price ? 0 : (base - price) * 100 ~/ base,
      'monthlyPrice': price ~/ months,
      'badge': badge,
      'isDefault': isDefault,
    };

class _Repo extends GraphQLRepository {
  _Repo(TokenStorage storage, {this.active = false})
      : super(
          Client(link: Link.function((request, [forward]) => const Stream<Response>.empty())),
          tokenStorage: storage,
          logger: GraphQLConsoleLogger(endpoint: 'https://example.invalid/graphql'),
        );

  bool active;
  DateTime? endedAt;
  final requests = <({String query, Map<String, dynamic> variables})>[];

  @override
  Future<Map<String, dynamic>> rawRequest({required String query, Map<String, dynamic> variables = const {}, bool requiresAuth = true}) async {
    requests.add((query: query, variables: variables));
    if (query.contains('previewPremiumDiscount')) {
      final code = (variables['code'] as String).toUpperCase();
      final planId = variables['planID'] as String;
      final price = {'m1': 500000, 'm6': 2700000, 'm12': 4800000}[planId]!;
      // NOWRUZ: 20% off, but not on the one-month plan.
      final status = code != 'NOWRUZ' ? 'NOT_FOUND' : planId == 'm1' ? 'DURATION_NOT_ELIGIBLE' : 'VALID';
      final off = status == 'VALID' ? price ~/ 5 : 0;
      return {
        'previewPremiumDiscount': {'status': status, 'code': code, 'listPrice': price, 'discountAmount': off, 'finalPrice': price - off, 'percentOff': 20},
      };
    }
    if (query.contains('purchasePremium')) {
      active = true;
      return {
        'purchasePremium': {'purchaseID': 'p1', 'status': 'SUCCEEDED', 'redirectURL': null, 'premiumUntil': '2027-06-06T10:00:00Z'},
      };
    }
    return {
      'premiumStatus': {
        'enabled': true,
        'active': active,
        'until': active ? DateTime.now().add(const Duration(days: 40)).toUtc().toIso8601String() : null,
        'endedAt': active || endedAt == null ? null : endedAt!.toUtc().toIso8601String(),
        'plans': [
          _plan('m1', 1, 500000, 500000),
          _plan('m6', 6, 3000000, 2700000, badge: 'محبوب‌ترین', isDefault: true),
          _plan('m12', 12, 6000000, 4800000, badge: 'به‌صرفه‌ترین'),
        ],
      },
    };
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  const dir = String.fromEnvironment('SHOT_DIR');
  if (dir.isEmpty) return;
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
  await tester.pump();
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const Key('shot')));
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  File('$dir/$name.png').writeAsBytesSync(bytes!);
}

void main() {
  setUpAll(loadAppFonts);

  Future<_Repo> pumpScreen(WidgetTester tester, {bool active = false, Size size = const Size(390, 844)}) async {
    SharedPreferences.setMockInitialValues({});
    final repo = (await tester.runAsync(() async => _Repo(await TokenStorage.create(), active: active)))!;
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: RepaintBoundary(
        key: const Key('shot'),
        child: PremiumPlansScreen(repository: PremiumRepository(repo)),
      ),
    ));
    await tester.pump();
    await tester.pump();
    return repo;
  }

  testWidgets('starts with the plans, then the benefits, and keeps a quick-buy bar with server prices', (tester) async {
    await pumpScreen(tester);
    // Plans come first, above the benefits.
    expect(find.text('یک دوره را انتخاب کنید'), findsOneWidget);
    // Each card leads with the monthly price; the total is the small line.
    expect(find.text('۴۵۰,۰۰۰'), findsOneWidget);
    expect(find.text('۲,۷۰۰,۰۰۰ تومان یکجا'), findsOneWidget);
    expect(find.text('تومان در ماه'), findsNWidgets(3));
    // With the cards in sight the bar is only the button.
    expect(find.byKey(const ValueKey('premium-bar-plan')), findsNothing);
    final plansY = tester.getTopLeft(find.text('یک دوره را انتخاب کنید')).dy;
    final benefits = find.text('با اشتراک ویژه چه چیزهایی به دست می‌آورید؟', skipOffstage: false);
    expect(benefits, findsOneWidget);
    expect(tester.getTopLeft(benefits).dy, greaterThan(plansY));
    expect(find.textContaining('اگر اشتراک تمام', skipOffstage: false), findsNothing);
    expect(find.textContaining('اگر اشتراکم تمام', skipOffstage: false), findsNothing);
    // Notes are the first benefits: unlimited cards, then blocks, voices and pictures.
    await tester.scrollUntilVisible(find.text('فلش‌کارت نامحدود'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('ویس و عکس نامحدود در جزوه'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('یک دوره را انتخاب کنید'), -300, scrollable: find.byType(Scrollable).first);
    // The default plan is picked and its price is on the button.
    expect(find.text('پرداخت و فعال‌سازی، ۲,۷۰۰,۰۰۰ تومان'), findsOneWidget);
    await _shot(tester, 'premium_top');
    // The weekly report can be seen and its sample PDF downloaded.
    await tester.scrollUntilVisible(find.byKey(const ValueKey('premium-sample-pdf')), 300, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('premium-sample-pdf')), findsOneWidget);
    // Scrolled past the cards: the bar names the plan and its monthly price.
    expect(find.byKey(const ValueKey('premium-bar-plan')), findsOneWidget);
    expect(find.text('ماهی ۴۵۰,۰۰۰ تومان'), findsOneWidget);
    await _shot(tester, 'premium_scrolled');
    await tester.tap(find.byKey(const ValueKey('premium-bar-plan')));
    await tester.pumpAndSettle();
    expect(find.text('یک دوره را انتخاب کنید'), findsOneWidget);
    expect(find.byKey(const ValueKey('premium-bar-plan')), findsNothing);

    await tester.tap(find.text('۱ ساله'));
    await tester.pump();
    expect(find.text('پرداخت و فعال‌سازی، ۴,۸۰۰,۰۰۰ تومان'), findsOneWidget);
    expect(find.text('۲۰٪ تخفیف'), findsWidgets);
  });

  testWidgets('shows the plans with the old price struck through', (tester) async {
    await pumpScreen(tester, size: const Size(390, 3600));
    expect(find.text('یک دوره را انتخاب کنید'), findsOneWidget);
    expect(find.text('۳,۰۰۰,۰۰۰'), findsOneWidget);
    expect(find.text('۴۰۰,۰۰۰'), findsOneWidget);
    expect(find.text('محبوب‌ترین'), findsOneWidget);
    await _shot(tester, 'premium_full');
  });

  testWidgets('buys the selected plan and shows premium as active', (tester) async {
    final repo = await pumpScreen(tester);
    await tester.tap(find.text('۱ ماهه'));
    await tester.pump();
    await tester.tap(find.text('پرداخت و فعال‌سازی، ۵۰۰,۰۰۰ تومان'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final buy = repo.requests.firstWhere((r) => r.query.contains('purchasePremium'));
    expect(buy.variables['planID'], 'm1');
    expect((buy.variables['key'] as String).isNotEmpty, isTrue);
    await tester.pumpAndSettle();
    // The welcome screen comes first; closing it shows the page as active.
    expect(find.text('اشتراک ویژهٔ شما فعال شد'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('welcome-done')));
    await tester.pumpAndSettle();
    expect(find.text('اشتراک ویژهٔ شما فعال است'), findsOneWidget);
    expect(find.text('تمدید، ۵۰۰,۰۰۰ تومان'), findsOneWidget);
    await _shot(tester, 'premium_active');
  });

  testWidgets('the preview shows sample plans and never pays', (tester) async {
    final repo = (await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      return _Repo(await TokenStorage.create());
    }))!;
    await tester.pumpWidget(MaterialApp(
      home: PremiumPlansScreen(
          repository: PremiumRepository(repo), initial: previewPremiumStatus, preview: true),
    ));
    await tester.pump();
    await tester.tap(find.text('پرداخت و فعال‌سازی، ۲,۷۰۰,۰۰۰ تومان'));
    await tester.pump();
    expect(repo.requests, isEmpty);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('after the end the page says so and offers renewal', (tester) async {
    tester.view.physicalSize = const Size(390, 844) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final repo = (await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      return _Repo(await TokenStorage.create())..endedAt = DateTime(2026, 11, 22, 12);
    }))!;
    await tester.pumpWidget(RepaintBoundary(
      key: const Key('shot'),
      child: MaterialApp(home: PremiumPlansScreen(repository: PremiumRepository(repo))),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('premium-ended')), findsOneWidget);
    expect(find.textContaining('۱ آذر ۱۴۰۵ تمام شد'), findsOneWidget);
    await _shot(tester, 'premium_ended');
  });

  testWidgets('a discount code lowers the price and goes with the purchase', (tester) async {
    final repo = await pumpScreen(tester);
    await tester.tap(find.byKey(const ValueKey('premium-code-open')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('premium-code-field')), 'wrong');
    await tester.tap(find.byKey(const ValueKey('premium-code-apply')));
    await tester.pumpAndSettle();
    expect(find.text('این کد تخفیف معتبر نیست.'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('premium-code-field')), 'nowruz');
    await tester.tap(find.byKey(const ValueKey('premium-code-apply')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('premium-code-field')), findsNothing);
    expect(find.text('پرداخت و فعال‌سازی، ۲,۱۶۰,۰۰۰ تومان'), findsOneWidget);
    expect(find.byKey(const ValueKey('premium-code-applied')), findsOneWidget);
    await _shot(tester, 'premium_code');

    // The one-month plan does not take the code: it is dropped with the reason.
    await tester.tap(find.text('۱ ماهه'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('premium-code-applied')), findsNothing);
    expect(find.text('پرداخت و فعال‌سازی، ۵۰۰,۰۰۰ تومان'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));

    // Back on six months with the code again, then pay.
    await tester.tap(find.text('۶ ماهه'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('premium-code-open')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('premium-code-field')), 'NOWRUZ');
    await tester.tap(find.byKey(const ValueKey('premium-code-apply')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('پرداخت و فعال‌سازی، ۲,۱۶۰,۰۰۰ تومان'));
    await tester.pumpAndSettle();
    final buy = repo.requests.lastWhere((r) => r.query.contains('purchasePremium'));
    expect(buy.variables['code'], 'NOWRUZ');
    expect(buy.variables['planID'], 'm6');
  });

  test('renewing early adds the months to the current end', () {
    final now = DateTime(2026, 12, 6, 10);
    expect(premiumEndAfter(null, 6, now), DateTime(2027, 6, 6, 10));
    expect(premiumEndAfter(now.subtract(const Duration(days: 3)), 1, now), DateTime(2027, 1, 6, 10));
    final later = DateTime(2027, 1, 20, 8);
    expect(premiumEndAfter(later, 1, now), DateTime(2027, 2, 20, 8));
  });
}

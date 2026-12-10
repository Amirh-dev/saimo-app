import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/presentation/screens/consultants/consultant_repository.dart';
import 'package:simo_learn/presentation/screens/consultants/counseling_screen.dart';
import 'package:simo_learn/presentation/screens/consultants/list_screen.dart';
import 'package:simo_learn/presentation/screens/consultants/plans_sheet.dart';
import 'package:simo_learn/presentation/screens/consultants/student_alert_store.dart';

import '../tasks/support/app_fonts.dart';

Map<String, dynamic> _counselor(String id, String name, String highlight,
        double rating) =>
    {
      'id': id,
      'title': 'مشاور کنکور ریاضی',
      'ratingAverage': rating,
      'ratingCount': 12,
      'resumeItems': [highlight],
      'user': {'fullName': name, 'username': id, 'avatarURL': null},
    };

Map<String, dynamic> _offer(String plan, int months, int total, int monthly,
        int discount) =>
    {
      'planType': plan,
      'durationMonths': months,
      'discountPercent': discount,
      'currency': 'TOMAN',
      'monthlyBasePrice': monthly,
      'displayMonthlyPrice': total ~/ months,
      'totalPrice': total,
    };

class _Fake {
  _Fake({
    this.counselors = const [],
    this.offers = const [],
    this.reviews = const [],
    this.alert,
  });

  final List<Map<String, dynamic>> counselors;
  final List<Map<String, dynamic>> offers;
  final List<Map<String, dynamic>> reviews;
  final Map<String, dynamic>? alert;
  final List<String> asked = [];

  Future<Map<String, dynamic>> call({
    required String query,
    Map<String, dynamic> variables = const {},
    bool requiresAuth = true,
  }) async {
    if (query.contains('markStudentAlertSeen')) {
      asked.add('seen:${variables['id']}');
      return {'markStudentAlertSeen': true};
    }
    if (query.contains('myStudentAlert')) {
      asked.add('alert');
      return {'myStudentAlert': alert};
    }
    if (query.contains('publicReviews')) {
      asked.add('reviews');
      return {'publicReviews': reviews};
    }
    if (query.contains('counselingOffers')) {
      asked.add('offers:${variables['counselorProfileID']}');
      return {'counselingOffers': offers};
    }
    if (query.contains('counselors(')) {
      asked.add('counselors');
      return {'counselors': counselors};
    }
    return {};
  }
}

final _sample = _Fake(
  counselors: [
    _counselor('c1', 'سارا احمدی', 'رتبهٔ ۲۱۴ کنکور', 4.8),
    _counselor('c2', 'علی محمدی', 'دانشجوی مهندسی شریف', 4.7),
    _counselor('c3', 'رضا نوری', 'رتبهٔ ۵۸۰ کنکور', 4.9),
  ],
  reviews: [
    {
      'id': 'r1',
      'authorName': 'مهسا ک.',
      'createdAt': '2026-12-01T10:00:00Z',
      'score': 5,
      'comment':
          'از وقتی برنامه‌ام را مشاور می‌چیند، دیگر روزی نیست که ندانم چه بخوانم.',
      'counselorName': 'سارا احمدی',
    },
    {
      'id': 'r2',
      'authorName': 'امیر ر.',
      'createdAt': '2026-11-28T10:00:00Z',
      'score': 4,
      'comment': 'تحلیل آزمون‌ها کمک کرد درصد شیمی‌ام بالا برود.',
      'counselorName': 'رضا نوری',
    },
  ],
);

Future<void> _pump(WidgetTester tester, _Fake fake,
    {double height = 3900}) async {
  tester.view
    ..physicalSize = Size(390 * 2, height * 2)
    ..devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  // The boundary sits above the navigator so sheets land in the shot too.
  await tester.pumpWidget(RepaintBoundary(
    key: const ValueKey('shot'),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      home: CounselingScreen(
          repository: ConsultantRepository.withRawRequest(fake.call)),
    ),
  ));
  await tester.pumpAndSettle();
}

/// The whole screen as a PNG in SHOT_DIR, when given.
Future<void> _barShot(WidgetTester tester, String name) async {
  const dir = String.fromEnvironment('SHOT_DIR');
  if (dir.isEmpty) return;
  final boundary =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
  final png = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    return (await image.toByteData(format: ImageByteFormat.png))!.buffer.asUint8List();
  });
  File('$dir/$name.png').writeAsBytesSync(png!);
}

String _summary(WidgetTester tester) =>
    (tester.widget(find.byKey(const ValueKey('counseling-summary'))) as dynamic)
        .text as String;

final _alert = {
  'id': 'a1',
  'status': 'SENT',
  'sentAt': '2026-12-07T10:00:00Z',
  'items': [
    {
      'kind': 'NO_PLAN',
      'problem': '۳ روز از این هفته برنامه نداشتید.',
      'action': 'مشاور برنامهٔ کل هفته را از قبل می‌چیند و برنامه در تقویم اپ قرار می‌گیرد.',
    },
    {
      'kind': 'SUBJECT_IDLE',
      'problem': '۵ روز است که فیزیک نخوانده‌اید.',
      'action': 'مشاور ساعت‌های هر درس را هر روز می‌بیند و درسی که عقب بماند، دوباره به برنامه برمی‌گردد.',
    },
    {
      'kind': 'UNFINISHED',
      'problem': '۴ تا از ۱۰ تسک ۷ روز گذشته نیمه‌کاره ماند.',
      'action': 'مشاور برنامه را با توان شما جور می‌کند و پیگیر کارهایتان است.',
    },
  ],
  'counselor': {
    'profileID': 'c1',
    'userID': 'u1',
    'name': 'سارا احمدی',
    'title': 'مشاور کنکور ریاضی',
    'avatarURL': null,
    'major': 'MATHEMATICS',
    'ratingAverage': 4.8,
    'ratingCount': 32,
    'highlight': 'رتبهٔ ۲۱۴ کنکور',
    'available': true,
  },
  'counselorReason': 'خودش فیزیک را از صفر جبران کرده و برنامه‌ریزی دقیقی دارد.',
};

void main() {
  setUp(() => StudentAlertStore.instance.debugReset());

  testWidgets('a sent team review shows on top and is marked seen',
      (tester) async {
    final fake = _Fake(counselors: _sample.counselors, alert: _alert);
    await _pump(tester, fake);
    expect(find.byKey(const ValueKey('counseling-team-review')), findsOneWidget);
    expect(find.text('تیم سایمو هفتهٔ شما را بررسی کرد'), findsOneWidget);
    expect(find.text('۵ روز است که فیزیک نخوانده‌اید.'), findsOneWidget);
    expect(find.text('پیشنهاد ما برای شما'), findsOneWidget);
    expect(fake.asked, contains('seen:a1'));
    expect(StudentAlertStore.instance.unseen, isFalse);
    // The card stays for this visit after it is marked seen.
    expect(find.byKey(const ValueKey('counseling-team-review')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('counseling-review-choose')));
    await tester.pumpAndSettle();
    final list =
        tester.widget<ConsultantListScreen>(find.byType(ConsultantListScreen));
    expect(list.startWith?.id, 'c1');
    // The full counselor from the list, not just the alert's brief copy.
    expect(list.startWith?.resume.first.title, 'رتبهٔ ۲۱۴ کنکور');
    expect(list.choice?.plan.planType, 'PROFESSIONAL');
  });

  testWidgets('no review: no card and nothing marked', (tester) async {
    final fake = _Fake();
    await _pump(tester, fake);
    expect(find.byKey(const ValueKey('counseling-team-review')), findsNothing);
    expect(fake.asked.where((a) => a.startsWith('seen:')), isEmpty);
  });

  testWidgets('review screenshot', (tester) async {
    await tester.runAsync(loadAppFonts);
    await _pump(tester, _Fake(counselors: _sample.counselors, alert: _alert),
        height: 1200);
    final boundary = tester
        .renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
    final png = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    const dir = '../design-previews/counselor-page/app';
    Directory(dir).createSync(recursive: true);
    File('$dir/team-review.png').writeAsBytesSync(png!);
  });

  testWidgets('starts on the recommended plan for 6 months, with the monthly price',
      (tester) async {
    await _pump(tester, _Fake());
    expect(find.text('در هر پلن چه چیزی هست؟'), findsOneWidget);
    expect(find.text('تنها خواندن یا با مشاور؟'), findsNothing);
    expect(_summary(tester), 'حرفه‌ای، ۶ ماهه، ${formatToman(8280000)} تومان');
    // 8,280,000 over 6 months.
    expect(find.byKey(const ValueKey('counseling-monthly-PROFESSIONAL')),
        findsOneWidget);
    expect(find.text('۱,۳۸۰,۰۰۰'), findsOneWidget);
    // No counselors or reviews from the server: those sections stay hidden.
    expect(find.text('مشاوران سایمو'), findsNothing);
    expect(find.text('دانش‌آموزان چه می‌گویند؟'), findsNothing);
  });

  testWidgets('length chips and plan cards change the choice', (tester) async {
    await _pump(tester, _Fake());
    await tester.tap(find.byKey(const ValueKey('counseling-months-12')));
    await tester.pumpAndSettle();
    expect(_summary(tester), 'حرفه‌ای، ۱ ساله، ${formatToman(13960000)} تومان');

    await tester.ensureVisible(
        find.byKey(const ValueKey('counseling-plan-NORMAL')));
    await tester.tap(find.byKey(const ValueKey('counseling-plan-NORMAL')));
    await tester.pumpAndSettle();
    expect(_summary(tester), 'پایه، ۱ ساله، ${formatToman(9480000)} تومان');
  });

  testWidgets('prices come first; once scrolled past, the bar shows the monthly price and leads back',
      (tester) async {
    await _pump(tester, _sample, height: 844);
    // The plans open the page, above the table: the bar is just the button.
    expect(
        tester.getTopLeft(find.text('مشاوره را انتخاب کنید')).dy,
        lessThan(tester.getTopLeft(find.text('در هر پلن چه چیزی هست؟', skipOffstage: false)).dy));
    expect(find.byKey(const ValueKey('counseling-bar-plan')), findsNothing);
    expect(find.text('انتخاب مشاور و ادامه'), findsOneWidget);
    await _barShot(tester, 'bar-plans');
    // Past the plans: the plan and its monthly price, pointing up.
    await tester.scrollUntilVisible(find.text('هفتهٔ اول شما با مشاور'), 400,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('counseling-bar-plan')), findsOneWidget);
    expect(find.text('ماهی ۱,۳۸۰,۰۰۰ تومان'), findsOneWidget);
    expect(find.byIcon(Icons.keyboard_arrow_up_rounded), findsOneWidget);
    await _barShot(tester, 'bar-away');
    await tester.tap(find.byKey(const ValueKey('counseling-bar-plan')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('counseling-bar-plan')), findsNothing);
    expect(find.byKey(const ValueKey('counseling-months-12')).hitTestable(), findsOneWidget);
  });

  testWidgets('server offers replace the prices; counselors and reviews show',
      (tester) async {
    final fake = _Fake(
      counselors: _sample.counselors,
      reviews: _sample.reviews,
      offers: [
        _offer('NORMAL', 3, 3000000, 1100000, 9),
        _offer('PROFESSIONAL', 3, 4500000, 1700000, 12),
      ],
    );
    await _pump(tester, fake);
    expect(fake.asked, containsAll(['counselors', 'offers:c1', 'reviews']));
    // Only 3 months is offered now, so the length moves there.
    expect(_summary(tester), 'حرفه‌ای، ۳ ماهه، ${formatToman(4500000)} تومان');
    expect(find.byKey(const ValueKey('counseling-months-6')), findsNothing);
    expect(find.byKey(const ValueKey('counseling-plan-ADVANCED')), findsNothing);
    expect(find.text('سارا احمدی'), findsOneWidget);
    expect(find.text('همه (۳)'), findsOneWidget);
    expect(find.text('مشاور: رضا نوری'), findsOneWidget);
  });

  testWidgets('«انتخاب مشاور و ادامه» opens the list with the choice',
      (tester) async {
    await _pump(tester, _Fake());
    await tester.tap(find.byKey(const ValueKey('counseling-continue')));
    await tester.pumpAndSettle();
    final list =
        tester.widget<ConsultantListScreen>(find.byType(ConsultantListScreen));
    expect(list.choice?.plan.planType, 'PROFESSIONAL');
    expect(list.choice?.months, 6);
    expect(list.startWith, isNull);
  });

  testWidgets('«سؤال دارم» opens a sheet with only a text box', (tester) async {
    await _pump(tester, _Fake());
    await tester.tap(find.byKey(const ValueKey('counseling-ask')));
    await tester.pumpAndSettle();
    expect(find.text('سؤالتان را بپرسید'), findsOneWidget);
    expect(find.byKey(const ValueKey('counseling-question')), findsOneWidget);
    final send = tester.widget<ElevatedButton>(
        find.byKey(const ValueKey('counseling-question-send')));
    expect(send.onPressed, isNull, reason: 'nothing typed yet');
  });

  testWidgets('screenshot', (tester) async {
    await tester.runAsync(loadAppFonts);
    await _pump(tester, _sample, height: 3900);
    await tester.tap(find.text('مشاوره چطور شروع می‌شود؟'));
    await tester.pumpAndSettle();
    final boundary =
        tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
    final png = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    const dir = '../design-previews/counselor-page/app';
    Directory(dir).createSync(recursive: true);
    File('$dir/counseling-page.png').writeAsBytesSync(png!);

    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('counseling-ask')));
    await tester.pumpAndSettle();
    final sheet = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    File('$dir/question-sheet.png').writeAsBytesSync(sheet!);
  });
}

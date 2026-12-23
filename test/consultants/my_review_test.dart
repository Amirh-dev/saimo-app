import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/presentation/screens/consultants/consultant_models.dart';
import 'package:simo_learn/presentation/screens/consultants/consultant_repository.dart';
import 'package:simo_learn/presentation/screens/consultants/details_screen.dart';
import 'package:simo_learn/presentation/screens/consultants/my_review.dart';

import '../tasks/support/app_fonts.dart';

const _profileID = 'profile-1';

Map<String, dynamic> _review(
        {int score = 5, String? comment, bool edited = false}) =>
    {
      'id': 'review-1',
      'authorName': 'امیر ب.',
      'authorAvatarURL': null,
      'createdAt': '2026-12-03T10:00:00Z',
      'score': score,
      'comment': comment,
      'edited': edited,
    };

class _Fake {
  _Fake(
      {this.mine = const {
        'canReview': true,
        'availableAt': null,
        'review': null
      }});

  Map<String, dynamic> mine;
  final List<Map<String, dynamic>> submitted = [];

  Future<Map<String, dynamic>> call({
    required String query,
    Map<String, dynamic> variables = const {},
    bool requiresAuth = true,
  }) async {
    if (query.contains('submitCounselorReview')) {
      final input = variables['input'] as Map<String, dynamic>;
      submitted.add(input);
      final comment = input['comment'] as String?;
      return {
        'submitCounselorReview': _review(
          score: input['score'] as int,
          comment: comment == null || comment.isEmpty ? null : comment,
          edited: mine['review'] != null,
        ),
      };
    }
    if (query.contains('myCounselorReview')) return {'myCounselorReview': mine};
    if (query.contains('counselorStudentCount'))
      return {'counselorStudentCount': 31};
    if (query.contains('counselorReviews')) {
      return {
        'counselorReviews': [
          {
            'id': 'other-1',
            'authorName': 'محمد ک.',
            'createdAt': '2026-11-02T10:00:00Z',
            'score': 5,
            'comment':
                'اولش فکر می‌کردم برنامه خیلی سنگینه، ولی هر هفته با گزارش‌هام تنظیمش کرد.',
          },
          {
            'id': 'review-1',
            'authorName': 'امیر ب.',
            'createdAt': '2026-12-03T10:00:00Z',
            'score': 5,
            'comment': 'متن قدیمی',
          },
        ],
      };
    }
    return {};
  }
}

MyReviewController _controller(_Fake fake) => MyReviewController(
      repository: ConsultantRepository.withRawRequest(fake.call),
      counselorProfileID: _profileID,
    );

/// A chat-like page: the header pill on top, the prompt card at the bottom.
Widget _chatHost(MyReviewController controller,
    {DateTime? start, DateTime? now}) {
  return RepaintBoundary(
    key: const ValueKey('shot'),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: const Color(0xFFF4F5F8),
          body: SafeArea(
            child: Column(
              children: [
                Container(
                  margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(28)),
                  child: Row(
                    textDirection: TextDirection.ltr,
                    children: [
                      MyReviewHeaderButton(
                          controller: controller, counselorName: 'سارا احمدی'),
                      const Spacer(),
                      const Text('سارا احمدی'),
                    ],
                  ),
                ),
                const Spacer(),
                MyReviewPromptCard(
                  controller: controller,
                  counselorName: 'سارا احمدی',
                  startDate: start ?? DateTime(2026, 12, 1),
                  endDate: DateTime(2027, 1, 8),
                  now: now ?? DateTime(2026, 12, 9),
                ),
                const SizedBox(height: 70),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

void _phone(WidgetTester tester, {double height = 844}) {
  tester.view
    ..physicalSize = Size(390 * 2, height * 2)
    ..devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

Future<void> _shot(WidgetTester tester, String name) async {
  const dir = String.fromEnvironment('SHOT_DIR');
  if (dir.isEmpty) return;
  final boundary = tester
      .renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
  final png = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    return (await image.toByteData(format: ImageByteFormat.png))!
        .buffer
        .asUint8List();
  });
  File('$dir/$name.png').writeAsBytesSync(png!);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('prompt stage: a week in, then the last 5 days', () {
    final start = DateTime(2026, 12, 1);
    final end = DateTime(2027, 1, 1);
    expect(
        reviewPromptStage(start: start, end: end, now: DateTime(2026, 12, 5)),
        isNull);
    expect(
        reviewPromptStage(start: start, end: end, now: DateTime(2026, 12, 8)),
        'week');
    expect(
        reviewPromptStage(start: start, end: end, now: DateTime(2026, 12, 28)),
        'end');
    expect(reviewPromptStage(start: start, end: end, now: DateTime(2027, 1, 2)),
        isNull);
  });

  testWidgets('a star on the chat card opens the sheet and saves a review',
      (tester) async {
    _phone(tester);
    await tester.runAsync(loadAppFonts);
    final fake = _Fake();
    final controller = _controller(fake);
    await tester.pumpWidget(_chatHost(controller));
    await controller.load();
    await tester.pumpAndSettle();

    expect(find.text('نظر بده'), findsOneWidget);
    expect(find.byKey(const ValueKey('chat-review-prompt')), findsOneWidget);
    await _shot(tester, '1-chat');

    await tester.tap(find.byKey(const ValueKey('review-star-5')).last);
    await tester.pumpAndSettle();
    expect(find.text('عالی بود'), findsOneWidget);
    await tester.enterText(
      find.descendant(
          of: find.byKey(const ValueKey('my-review-comment')),
          matching: find.byType(TextField)),
      'هر شب گزارشم رو نگاه می‌کنه و فرداش برنامه رو درست می‌کنه.',
    );
    await tester.pumpAndSettle();
    await _shot(tester, '2-sheet');

    await tester.tap(find.byKey(const ValueKey('my-review-save')));
    await tester.pumpAndSettle();
    expect(fake.submitted.single['score'], 5);
    expect(fake.submitted.single['counselorProfileID'], _profileID);
    expect(fake.submitted.single['comment'],
        'هر شب گزارشم رو نگاه می‌کنه و فرداش برنامه رو درست می‌کنه.');
    expect(fake.submitted.single.containsKey('issues'), isFalse);
    expect(find.byKey(const ValueKey('chat-review-prompt')), findsNothing);
    expect(find.text('نظر تو ۵'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a low score asks what to fix and sends it to the team only',
      (tester) async {
    _phone(tester);
    await tester.runAsync(loadAppFonts);
    final fake = _Fake();
    final controller = _controller(fake);
    await tester.pumpWidget(_chatHost(controller));
    await controller.load();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('review-star-2')).last);
    await tester.pumpAndSettle();
    expect(find.text('راضی نبودم'), findsOneWidget);
    expect(find.byKey(const ValueKey('my-review-comment')), findsNothing);
    await tester
        .tap(find.byKey(const ValueKey('my-review-issue-دیر جواب می‌ده')));
    await tester
        .tap(find.byKey(const ValueKey('my-review-issue-گزارشم رو نمی‌بینه')));
    await tester.pumpAndSettle();
    await _shot(tester, '3-low');

    await tester.tap(find.byKey(const ValueKey('my-review-save')));
    await tester.pumpAndSettle();
    expect(fake.submitted.single['score'], 2);
    expect(fake.submitted.single['issues'],
        ['دیر جواب می‌ده', 'گزارشم رو نمی‌بینه']);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('closing the chat card hides it for good', (tester) async {
    _phone(tester);
    final fake = _Fake();
    final controller = _controller(fake);
    await tester.pumpWidget(_chatHost(controller));
    await controller.load();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('chat-review-prompt-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('chat-review-prompt')), findsNothing);

    final again = _controller(fake);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_chatHost(again));
    await again.load();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('chat-review-prompt')), findsNothing);
    expect(find.text('نظر بده'), findsOneWidget);
  });

  testWidgets(
      'nothing shows before day 4 or for someone who never had the counselor',
      (tester) async {
    _phone(tester);
    final waiting = _Fake(mine: {
      'canReview': false,
      'availableAt': '2026-12-04T08:00:00Z',
      'review': null
    });
    final controller = _controller(waiting);
    await tester.pumpWidget(_chatHost(controller, now: DateTime(2026, 12, 2)));
    await controller.load();
    await tester.pumpAndSettle();
    expect(find.text('نظر بده'), findsNothing);
    expect(find.byKey(const ValueKey('chat-review-prompt')), findsNothing);
  });

  testWidgets('the counselor page shows «نظر تو» above the others and edits it',
      (tester) async {
    _phone(tester, height: 2400);
    await tester.runAsync(loadAppFonts);
    final fake = _Fake(mine: {
      'canReview': true,
      'availableAt': null,
      'review': _review(
          comment:
              'هر شب گزارشم رو نگاه می‌کنه و فرداش برنامه رو درست می‌کنه. تست‌زنی‌ام خیلی بهتر شده.',
          edited: true),
    });
    await tester.pumpWidget(RepaintBoundary(
      key: const ValueKey('shot'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: ConsultantDetailsScreen(
          repository: ConsultantRepository.withRawRequest(fake.call),
          consultant: const Consultant(
            id: _profileID,
            name: 'سارا احمدی',
            specialty: 'مشاور کنکور ریاضی',
            rating: '۴٫۸',
            maxRating: '۵',
            avatar: 'Assets.profilePlaceholder',
            resume: [],
            ratingCount: 32,
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('my-review-card')), findsOneWidget);
    expect(find.text('نظر تو'), findsOneWidget);
    expect(find.textContaining('ویرایش‌شده'), findsOneWidget);
    // The own review is not repeated in the preview list.
    expect(find.text('متن قدیمی'), findsNothing);
    await tester.ensureVisible(find.byKey(const ValueKey('my-review-card')));
    await tester.pumpAndSettle();
    await _shot(tester, '4-profile');

    await tester.tap(find.byKey(const ValueKey('my-review-edit')));
    await tester.pumpAndSettle();
    expect(find.text('ذخیرهٔ تغییرات'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('review-star-4')).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('my-review-save')));
    await tester.pumpAndSettle();
    expect(fake.submitted.single['score'], 4);
    expect(fake.submitted.single['comment'], startsWith('هر شب'));
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a student still waiting sees when they can review',
      (tester) async {
    _phone(tester);
    final fake = _Fake(mine: {
      'canReview': false,
      'availableAt': '2026-12-04T08:00:00Z',
      'review': null
    });
    final controller = _controller(fake);
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
            body: MyReviewCard(
                controller: controller, counselorName: 'سارا احمدی')),
      ),
    ));
    await controller.load();
    await tester.pumpAndSettle();
    expect(find.textContaining('آذر می‌تونی نظر بدی'), findsOneWidget);

    final none = _controller(
        _Fake(mine: {'canReview': false, 'availableAt': null, 'review': null}));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: MyReviewCard(controller: none, counselorName: 'سارا'))));
    await none.load();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('my-review-card')), findsNothing);
  });
}

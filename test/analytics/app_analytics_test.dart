import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/data/analytics/analytics_events.dart';
import 'package:simo_learn/data/analytics/app_analytics.dart';

class _FakeBackend implements AnalyticsBackend {
  final events = <(String, Map<String, Object>)>[];
  final screens = <String>[];
  final users = <String?>[];
  final properties = <String, String?>{};
  bool fail = false;

  @override
  Future<void> logEvent(String name, Map<String, Object> parameters) async {
    if (fail) throw StateError('backend down');
    events.add((name, parameters));
  }

  @override
  Future<void> logScreenView(String screenName) async =>
      screens.add(screenName);

  @override
  Future<void> setUserId(String? id) async => users.add(id);

  @override
  Future<void> setUserProperty(String name, String? value) async =>
      properties[name] = value;
}

enum _Kind { pretest }

void main() {
  late AppAnalytics analytics;
  late _FakeBackend backend;

  setUp(() {
    analytics = AppAnalytics(maxQueued: 3);
    backend = _FakeBackend();
  });

  test('calls before Firebase is ready wait, then go out in order', () async {
    analytics
      ..login()
      ..screen('home')
      ..setUser('u1');
    expect(backend.events, isEmpty);
    expect(analytics.queued, 3);

    analytics.attach(backend);
    await Future<void>.delayed(Duration.zero);

    expect(backend.events.single.$1, 'login');
    expect(backend.screens, ['home']);
    expect(backend.users, ['u1']);
    expect(analytics.queued, 0);
  });

  test('the queue keeps only the newest calls', () async {
    for (var i = 0; i < 5; i++) {
      analytics.log('e$i');
    }
    analytics.attach(backend);
    await Future<void>.delayed(Duration.zero);
    expect(backend.events.map((e) => e.$1), ['e2', 'e3', 'e4']);
  });

  test('disable drops the queue and ignores later calls', () async {
    analytics.log('early');
    analytics.disable();
    analytics.log('late');
    analytics.attach(backend);
    await Future<void>.delayed(Duration.zero);
    expect(backend.events, isEmpty);
    expect(analytics.queued, 0);
  });

  test('parameters are cleaned for Google Analytics', () async {
    analytics.attach(backend);
    analytics.log('x', {
      'flag': true,
      'off': false,
      'none': null,
      'kind': _Kind.pretest,
      'long': 'a' * 150,
      'n': 3,
      'bad key!': 1,
      'list': [1, 2],
    });
    await Future<void>.delayed(Duration.zero);
    final params = backend.events.single.$2;
    expect(params['flag'], 1);
    expect(params['off'], 0);
    expect(params.containsKey('none'), isFalse);
    expect(params['kind'], 'pretest');
    expect((params['long']! as String).length, 100);
    expect(params['n'], 3);
    expect(params.containsKey('bad key!'), isFalse);
    expect(params.containsKey('list'), isFalse);
  });

  test('reserved or invalid event names are not sent', () async {
    analytics.attach(backend);
    analytics.screen('firebase_x');
    analytics.screen('has space');
    await Future<void>.delayed(Duration.zero);
    expect(backend.screens, isEmpty);
  });

  test('a failing backend never reaches the caller', () async {
    backend.fail = true;
    analytics.attach(backend);
    expect(() => analytics.login(), returnsNormally);
    await Future<void>.delayed(Duration.zero);
  });

  test('traits: empty values clear, counselor is yes or no', () async {
    analytics.attach(backend);
    analytics.studentTraits(major: 'SCIENCE', hasCounselor: true);
    analytics.studentTraits(major: '');
    await Future<void>.delayed(Duration.zero);
    expect(backend.properties['major'], isNull);
    expect(backend.properties['has_counselor'], 'yes');
    expect(backend.properties.containsKey('study_time'), isFalse);
  });

  group('events', () {
    setUp(() => analytics.attach(backend));

    Future<Map<String, Object>> only(String name) async {
      await Future<void>.delayed(Duration.zero);
      return backend.events.singleWhere((e) => e.$1 == name).$2;
    }

    test('task_created describes the task without its title', () async {
      analytics.taskCreated(
        timed: true,
        source: 'quick_add',
        weekdays: 3,
        reminder: false,
        plannedMinutes: 45,
        tagCount: 2,
      );
      expect(await only('task_created'), {
        'task_type': 'timed',
        'source': 'quick_add',
        'repeat': 'weekly',
        'weekdays': 3,
        'has_reminder': 0,
        'planned_min': 45,
        'tag_count': 2,
        'has_goal': 0,
      });
    });

    test('task_completed says whether the plan was finished', () async {
      analytics.taskCompleted(
          timed: true, via: 'timer', plannedMinutes: 30, studiedMinutes: 31);
      final params = await only('task_completed');
      expect(params['finished_plan'], 1);
      expect(params['studied_min'], 31);
    });

    test('purchase sends rial value and the toman amount', () async {
      analytics.purchased(
          transactionId: 'a1', plan: 'GOLD', months: 3, amountToman: 1500000);
      final params = await only('purchase');
      expect(params['value'], 15000000);
      expect(params['currency'], 'IRR');
      expect(params['amount_toman'], 1500000);
      expect(params['transaction_id'], 'a1');
    });

    test('a free note is not a purchase', () async {
      analytics.notePurchased('n1', priceToman: 0);
      await Future<void>.delayed(Duration.zero);
      expect(backend.events.map((e) => e.$1), ['note_purchased']);
    });

    test('note test score is a percentage of all questions', () async {
      analytics.noteTestSubmitted(
          noteId: 'n1',
          kind: 'EXAM',
          correct: 6,
          wrong: 2,
          skipped: 2,
          seconds: 300);
      expect((await only('note_test_submitted'))['score_pct'], 60);
    });
  });

  test('premium events: checkout and purchase in rial, tagged premium', () async {
    analytics.attach(backend);
    analytics
      ..premiumViewed(source: 'wardrobe', active: false)
      ..premiumCheckoutBegan(months: 6, amountToman: 2700000, renewal: false)
      ..premiumPurchased(transactionId: 'p1', months: 6, amountToman: 2700000, renewal: false)
      ..premiumCheckoutEnded('failed')
      ..premiumGateShown('report');
    await Future<void>.delayed(Duration.zero);
    expect([for (final e in backend.events) e.$1],
        ['premium_viewed', 'begin_checkout', 'purchase', 'checkout_result', 'premium_gate']);
    final purchase = backend.events[2].$2;
    expect(purchase['item_category'], 'premium');
    expect(purchase['value'], 27000000);
    expect(purchase['currency'], 'IRR');
    expect(backend.events[3].$2, {'item_category': 'premium', 'outcome': 'failed'});
  });
}

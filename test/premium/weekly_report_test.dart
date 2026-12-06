import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/premium/image_pdf.dart';
import 'package:simo_learn/features/premium/premium_repository.dart';
import 'package:simo_learn/features/premium/weekly_report.dart';
import 'package:simo_learn/features/study_hall/hall_mochi.dart';
import 'package:simo_learn/presentation/screens/premium/weekly_report_entry.dart';
import 'package:simo_learn/presentation/screens/premium/weekly_report_screen.dart';
import 'package:simo_learn/presentation/screens/premium/weekly_report_sheet.dart';

import '../tasks/support/app_fonts.dart';

/// A full week: Saturday 22 Nov 2025 (1 Azar 1404).
Map<String, dynamic> _json({int seconds = 14 * 3600, int previous = 11 * 3600}) {
  final start = DateTime(2025, 11, 22);
  final hours = List.filled(7 * 24, 0);
  for (var d = 0; d < 7; d++) {
    hours[d * 24 + 16] = 50;
    hours[d * 24 + 17] = 40;
    hours[d * 24 + 9] = d.isEven ? 30 : 0;
  }
  return {
    'start': start.toUtc().toIso8601String(),
    'fullName': 'سارا رضایی',
    'major': 'SCIENCE',
    'studySeconds': seconds,
    'previousStudySeconds': previous,
    'plannedSeconds': 16 * 3600,
    'hourMinutes': hours,
    'days': [
      for (var d = 0; d < 7; d++)
        {
          'start': start.add(Duration(days: d)).toUtc().toIso8601String(),
          'studySeconds': seconds ~/ 7,
          'taskCount': 3,
          'completedTasks': d == 6 ? 1 : 3,
          'totalQuestions': 20,
          'correctAnswers': 14,
          'averagePerformanceRating': 4,
        },
    ],
    'subjects': [
      {'tagName': 'متفرقه', 'isMiscellaneous': true, 'studySeconds': 3600, 'totalQuestions': 0, 'correctAnswers': 0},
      {'tagName': 'فیزیک', 'isMiscellaneous': false, 'studySeconds': 5 * 3600, 'totalQuestions': 60, 'correctAnswers': 48},
      {'tagName': 'زیست', 'isMiscellaneous': false, 'studySeconds': 6 * 3600, 'totalQuestions': 80, 'correctAnswers': 44},
      {'tagName': 'عربی', 'isMiscellaneous': false, 'studySeconds': 0, 'totalQuestions': 0, 'correctAnswers': 0},
    ],
    'weeks': [
      for (var w = 3; w >= 0; w--)
        {'start': start.subtract(Duration(days: 7 * w)).toUtc().toIso8601String(), 'studySeconds': (9 + 3 - w) * 3600},
    ],
  };
}

class _FakeRepo implements WeeklyReportRepository {
  _FakeRepo(this.answer);
  final Future<WeeklyReport> Function(DateTime start) answer;
  final asked = <DateTime>[];

  @override
  Future<WeeklyReport> load(DateTime start) {
    asked.add(start);
    return answer(start);
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  const dir = String.fromEnvironment('SHOT_DIR');
  if (dir.isEmpty) return;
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
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('weekly report data', () {
    test('subjects: busiest first, misc last, empty dropped', () {
      final r = WeeklyReport.fromJson(_json());
      expect([for (final s in r.subjects) s.name], ['زیست', 'فیزیک', 'متفرقه']);
      expect(r.subjects.first.accuracy, 55);
      expect(r.taskCount, 21);
      expect(r.completedTasks, 19);
      expect(r.activeDays, 7);
      expect(r.rating, 4);
      expect(r.minutesAt(0, 16), 50);
      expect(r.minutesAt(9, 0), 0);
      expect(r.weeks.length, 4);
    });

    test('weekStartOf gives the Saturday', () {
      // Wed 26 Nov 2025 → Sat 22 Nov.
      expect(weekStartOf(DateTime(2025, 11, 26, 15)), DateTime(2025, 11, 22));
      expect(weekStartOf(DateTime(2025, 11, 22, 0, 1)), DateTime(2025, 11, 22));
      expect(weekStartOf(DateTime(2025, 11, 28)), DateTime(2025, 11, 22)); // Friday
      expect(weekStartOf(DateTime(2025, 11, 29)), DateTime(2025, 11, 29));
    });

    test('range text', () {
      expect(weeklyReportRange(DateTime(2025, 11, 22)), '1 تا 7 آذر');
      expect(weeklyReportRange(DateTime(2025, 11, 15)), contains('تا'));
    });

    test('notes', () {
      final notes = weeklyReportNotes(WeeklyReport.fromJson(_json()));
      expect(notes.length, 3);
      expect(notes[0], 'سارا این هفته 3 ساعت بیشتر از هفتهٔ قبل درس خوانده است و بیشترین زمان را به زیست داده است.');
      expect(notes[1], 'بیشتر مطالعهٔ او بین ساعت 16 تا 20 بوده است.');
      expect(notes[2], 'دقت تست‌های زیست (55٪) از درس‌های دیگر کمتر است و 2 تسک انجام نشد.');

      final empty = _json(seconds: 0, previous: 0)
        ..['days'] = [
          for (final d in _json()['days'] as List) {...d as Map<String, dynamic>, 'studySeconds': 0, 'taskCount': 0, 'completedTasks': 0},
        ];
      expect(weeklyReportNotes(WeeklyReport.fromJson(empty)), ['این هفته مطالعه یا تسکی برای سارا ثبت نشده است.']);
    });

    test('imagePdf writes a valid one-page PDF', () {
      final jpeg = Uint8List.fromList([0xFF, 0xD8, 1, 2, 3, 0xFF, 0xD9]);
      final pdf = imagePdf(jpeg, pixelWidth: 1588, pixelHeight: 2246);
      final text = latin1.decode(pdf);
      expect(text, startsWith('%PDF-1.4'));
      expect(text, contains('/Width 1588 /Height 2246'));
      expect(text, contains('/Filter /DCTDecode /Length 7'));
      expect(text.trimRight(), endsWith('%%EOF'));
      // Each xref offset points at its object.
      final xref = int.parse(RegExp(r'startxref\n(\d+)').firstMatch(text)!.group(1)!);
      expect(text.substring(xref), startsWith('xref'));
      final offsets = RegExp(r'(\d{10}) 00000 n').allMatches(text).map((m) => int.parse(m.group(1)!)).toList();
      expect(offsets.length, 5);
      for (var i = 0; i < offsets.length; i++) {
        expect(text.substring(offsets[i]), startsWith('${i + 1} 0 obj'));
      }
    });
  });

  group('weekly report screen', () {
    Future<void> pump(WidgetTester tester, WeeklyReportRepository repo) async {
      tester.view.physicalSize = const Size(390, 844) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(RepaintBoundary(
        key: const Key('shot'),
        child: MaterialApp(
          key: UniqueKey(),
          home: WeeklyReportScreen(repository: repo, now: DateTime(2025, 12, 3, 10)),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('opens on the last full week and pages back', (tester) async {
      final repo = _FakeRepo((start) async => WeeklyReport.fromJson(_json()));
      await pump(tester, repo);
      // Wed 3 Dec → this week starts Sat 29 Nov; the last full one on 22 Nov.
      expect(repo.asked, [DateTime(2025, 11, 22)]);
      expect(find.byType(WeeklyReportSheet), findsOneWidget);
      expect(find.byKey(const ValueKey('report-pdf')), findsOneWidget);
      await _shot(tester, 'weekly_report_screen');

      await tester.tap(find.byKey(const ValueKey('report-prev')));
      await tester.pumpAndSettle();
      expect(repo.asked.last, DateTime(2025, 11, 15));
      await tester.tap(find.byKey(const ValueKey('report-next')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('report-next')));
      await tester.pumpAndSettle();
      expect(repo.asked.last, DateTime(2025, 11, 29));
      expect(find.text('این هفته، تا امروز'), findsOneWidget);
      // No week after this one.
      final next = tester.widget<IconButton>(find.byKey(const ValueKey('report-next')));
      expect(next.onPressed, isNull);
    });

    testWidgets('without premium shows the premium message', (tester) async {
      await pump(tester, _FakeRepo((_) async => throw Exception('گزارش هفتگی مخصوص اشتراک ویژه است.')));
      expect(find.text('دیدن اشتراک ویژه'), findsOneWidget);
      expect(find.byKey(const ValueKey('report-pdf')), findsNothing);
      // A sample PDF instead; this test device can't share files, so it says so.
      await tester.tap(find.byKey(const ValueKey('report-sample-pdf')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump();
      expect(find.text('دریافت فایل روی این دستگاه ممکن نیست.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await _shot(tester, 'weekly_report_locked');
    });

    testWidgets('a network error offers a retry', (tester) async {
      var fail = true;
      await pump(tester, _FakeRepo((_) async {
        if (fail) throw Exception('timeout');
        return WeeklyReport.fromJson(_json());
      }));
      expect(find.text('تلاش دوباره'), findsOneWidget);
      fail = false;
      await tester.tap(find.text('تلاش دوباره'));
      await tester.pumpAndSettle();
      expect(find.byType(WeeklyReportSheet), findsOneWidget);
    });
  });

  testWidgets('statistics entry only while premium is on sale', (tester) async {
    Future<void> pump(PremiumStatus status) async {
      await tester.pumpWidget(MaterialApp(
        key: UniqueKey(),
        home: Scaffold(body: WeeklyReportEntry(loadStatus: () async => status)),
      ));
      await tester.pumpAndSettle();
    }

    await pump(const PremiumStatus(enabled: false, active: false, plans: []));
    expect(find.byKey(const ValueKey('weekly-report-entry')), findsNothing);
    await pump(const PremiumStatus(enabled: true, active: true, plans: []));
    expect(find.byKey(const ValueKey('weekly-report-entry')), findsOneWidget);
  });

  testWidgets('the sheet renders a busy week', (tester) async {
    tester.view.physicalSize = WeeklyReportSheet.size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(RepaintBoundary(
      key: const Key('shot'),
      child: MaterialApp(
        home: WeeklyReportSheet(report: WeeklyReport.fromJson(_json()), look: const HallMochi(acc: 'glasses')),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _shot(tester, 'weekly_report_sheet');
  });
}

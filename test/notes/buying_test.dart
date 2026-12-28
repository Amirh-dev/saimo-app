import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/consultants/payment_webview_screen.dart';
import 'package:simo_learn/presentation/screens/notes/box_art.dart';
import 'package:simo_learn/presentation/screens/notes/note_detail_screen.dart';

import '../tasks/support/app_fonts.dart';

/// What the product page does after the bank page closes.

class _FakeRepo implements NotesRepository {
  _FakeRepo(this.statuses);

  /// The server's answers, one per question; the last one repeats.
  final List<String> statuses;
  int asked = 0;
  int purchases = 0;
  Object? purchaseError;
  bool owned = false;

  NotePurchaseResult _result(String status) {
    if (status == 'SUCCEEDED') owned = true;
    return NotePurchaseResult(purchaseId: 'b1', status: status, owned: status == 'SUCCEEDED', redirectUrl: 'https://bank.test');
  }

  @override
  Future<NotePurchaseResult> purchase(String noteId, String idempotencyKey) async {
    purchases++;
    if (purchaseError != null) throw purchaseError!;
    return _result('PENDING');
  }

  @override
  Future<NotePurchaseResult> purchaseStatus(String purchaseId) async =>
      _result(statuses[asked++ < statuses.length ? asked - 1 : statuses.length - 1]);

  @override
  Future<NoteDetail> detail(String noteId) async => NoteDetail.fromJson({
        'note': {
          'id': noteId,
          'code': 'N-1',
          'kind': 'PACKAGE',
          'title': 'فلش‌کارت زیست دهم',
          'subject': 'زیست‌شناسی',
          'grade': 10,
          'priceToman': 290000,
          'owned': owned,
          'package': {'notes': 0, 'exams': 0, 'decks': 1, 'sections': 0, 'questions': 0, 'cards': 81, 'separateToman': 0},
        },
        'sections': [],
        'items': [
          {'id': 'd1', 'kind': 'DECK', 'title': 'فلش‌کارت زیست دهم | فصل ۱ | غشای یاخته', 'subject': 'زیست‌شناسی', 'cardCount': 81, 'owned': owned, 'progress': {'cardsInBox': 0}},
        ],
      });

  @override
  Future<ReviewBox> box() async => ReviewBox.empty;

  @override
  Future<List<StoreNote>> myNotes({bool exams = false}) async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(loadAppFonts);
  setUpAll(() => BoxArt.skipRise = true);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  var id = 0;

  Future<void> buy(WidgetTester tester, _FakeRepo repo, PaymentWebViewResult ended) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    NotesStore.instance.attach(repo);
    await tester.pumpWidget(RepaintBoundary(
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        // A new note each time: pages are kept between openings.
        home: NoteDetailScreen(noteId: 'buy${id++}', openPayment: () async => ended),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('خرید بسته'));
    await tester.pump();
    await tester.pump();
  }

  /// Lets the toast finish, so no timer is left at the end.
  Future<void> rest(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  testWidgets('leaving the bank page is not called «در حال تأیید», and buying works again at once', (tester) async {
    final repo = _FakeRepo(['PENDING']);
    await buy(tester, repo, PaymentWebViewResult.cancelled);
    await tester.pump(const Duration(milliseconds: 500));
    expect(repo.asked, 1);
    expect(find.textContaining('پرداخت کامل نشد'), findsOneWidget);
    expect(find.text('پرداخت در حال تأیید است'), findsNothing);
    expect(find.text('خرید بسته'), findsOneWidget);
    await rest(tester);
  });

  testWidgets('paid but closed early: the server knows, the first review opens', (tester) async {
    final repo = _FakeRepo(['SUCCEEDED']);
    await buy(tester, repo, PaymentWebViewResult.cancelled);
    await tester.pumpAndSettle();
    expect(find.text('هر روز چند کارت تازه؟'), findsOneWidget);
    await rest(tester);
  });

  testWidgets('a late confirmation opens the cards by itself, without a second payment', (tester) async {
    final repo = _FakeRepo(['PENDING', 'PENDING', 'PENDING', 'PENDING', 'PENDING', 'SUCCEEDED']);
    await buy(tester, repo, PaymentWebViewResult.completed);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(seconds: 2));
    }
    expect(find.text('پرداخت در حال تأیید است'), findsOneWidget);
    expect(find.text('خرید بسته'), findsNothing);
    const dir = String.fromEnvironment('SHOT_DIR');
    if (dir.isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 400));
      final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
      final bytes = await tester.runAsync(() async => (await (await boundary.toImage(pixelRatio: 2)).toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      File('$dir/buy-confirming.png').writeAsBytesSync(bytes!);
    }
    await tester.pump(const Duration(seconds: 20));
    await tester.pump(const Duration(seconds: 20));
    await tester.pumpAndSettle();
    expect(find.text('هر روز چند کارت تازه؟'), findsOneWidget);
    expect(repo.purchases, 1);
    await rest(tester);
  });

  testWidgets('the bank refuses: says so, the button stays', (tester) async {
    final repo = _FakeRepo(['FAILED']);
    await buy(tester, repo, PaymentWebViewResult.completed);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('پرداخت انجام نشد'), findsOneWidget);
    expect(find.text('خرید بسته'), findsOneWidget);
    await rest(tester);
  });

  testWidgets('a payment still open on the server is explained, not called a failure', (tester) async {
    final repo = _FakeRepo(['PENDING'])..purchaseError = Exception('a payment for this note is already being confirmed');
    await buy(tester, repo, PaymentWebViewResult.completed);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('لازم نیست دوباره بپردازید'), findsOneWidget);
    expect(find.textContaining('خرید ناموفق بود'), findsNothing);
    await rest(tester);
  });
}

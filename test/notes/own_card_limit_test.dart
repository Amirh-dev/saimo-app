import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/notes/card_limits.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/notes/card_limit_sheet.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_note_screen.dart';

import '../tasks/support/app_fonts.dart';

/// Own-note cards count toward the free-card limit: putting one in the box
/// while reading is refused at the limit, and a save the server refuses
/// takes back only the new cards.

class _Repo implements NotesRepository {
  _Repo(this.limits);
  Map<String, FreeCardLimit> limits;

  @override
  Future<Map<String, FreeCardLimit>> freeCardLimits() async => limits;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Own implements OwnNotesRepository {
  final List<String> saves = [];
  bool refuse = false;

  @override
  Future<void> save(OwnNote note, {List<String> reset = const [], List<String> unbox = const []}) async {
    if (refuse && note.blocks.any((b) => b.cards.isNotEmpty)) throw const GraphQLRawException('free card limit reached: basic 50');
    saves.add(note.blocksJson());
  }

  @override
  Future<void> syncDrafts({Set<String> skip = const {}}) async {}

  @override
  Future<Map<String, OwnCardState>> cardStates(String id) async => throw Exception('no such field');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, FreeCardLimit> _limits(int basic) => {
      'basic': FreeCardLimit(used: basic, limit: 50),
      'cloze': const FreeCardLimit(used: 0, limit: 50),
      'occlusion': const FreeCardLimit(used: 0, limit: 5),
    };

void main() {
  setUpAll(loadAppFonts);
  setUp(() => SharedPreferences.setMockInitialValues({'own_card_swipe_hint_seen': true}));

  late OwnBlock def;
  late _Own own;

  Future<void> show(WidgetTester tester, _Repo repo) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    def = OwnBlock(type: OwnBlockType.def, term: 'گلیکولیز', text: 'شکستن گلوکز تو سیتوپلاسم');
    final note = OwnNote(id: 'l1', title: 'تنفس', blocks: [OwnBlock(type: OwnBlockType.p, text: 'متن اول'), def]);
    own = _Own();
    NotesStore.instance.attach(repo, own: own);
    NotesStore.instance.set(const ReviewBox(dueToday: 0, total: 0, levels: [0, 0, 0, 0, 0], streakDays: 0, reviewedToday: 0, notes: []));
    await tester.pumpWidget(MaterialApp(home: OwnNoteScreen(noteId: note.id, initial: note, startEditing: false)));
    await tester.pumpAndSettle();
  }

  Future<void> toggleDef(WidgetTester tester) async {
    final y = tester.getTopLeft(find.textContaining('گلیکولیز', findRichText: true).first).dy;
    final spots = find.bySemanticsLabel('کارت از این بخش').evaluate().map((e) => tester.getCenter(find.byWidget(e.widget))).where((c) => c.dy > y).toList()
      ..sort((a, b) => a.dy.compareTo(b.dy));
    await tester.tapAt(spots.first);
    await tester.pumpAndSettle();
  }

  testWidgets('at the limit the toggle shows the lock and adds nothing', (tester) async {
    await show(tester, _Repo(_limits(50)));
    await toggleDef(tester);
    expect(def.cards, isEmpty);
    expect(find.byType(CardLimitSheet), findsOneWidget);
    expect(find.text('کارت‌های رایگان سوال و جواب تموم شد'), findsOneWidget);
    expect(find.text('۵۰ از ۵۰'), findsOneWidget);
    await tester.tap(find.text('باشه'));
    await tester.pumpAndSettle();
  });

  testWidgets('one left: the card goes in and saves', (tester) async {
    await show(tester, _Repo(_limits(49)));
    await toggleDef(tester);
    expect(find.byType(CardLimitSheet), findsNothing);
    expect(def.cards, hasLength(1));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(own.saves.last, contains('cards'));
  });

  testWidgets('the server refuses: only the new card comes out, and the lock shows', (tester) async {
    final repo = _Repo(_limits(10));
    await show(tester, repo);
    own.refuse = true;
    repo.limits = _limits(50);
    await toggleDef(tester);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(def.cards, isEmpty);
    expect(find.byType(CardLimitSheet), findsOneWidget);
    await tester.tap(find.text('باشه'));
    await tester.pumpAndSettle();
    // The note without the card saves.
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(own.saves, isNotEmpty);
  });
}

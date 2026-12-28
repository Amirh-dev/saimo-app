import 'dart:convert';
import 'dart:io';

import 'package:ferry/ferry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// gql_exec is a transitive test fixture API exposed through Ferry's link stack.
// ignore: depend_on_referenced_packages
import 'package:gql_exec/gql_exec.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/data/auth/token_storage.dart';
import 'package:simo_learn/data/graphql/graphql_console_logger.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/notes/notes_cache.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/app_tabs_shell.dart';
import 'package:simo_learn/presentation/screens/notes/box_art.dart';
import 'package:simo_learn/presentation/screens/notes/notes_tab.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_note_screen.dart';

import '../tasks/support/app_fonts.dart';

/// Notes kept on the phone: the shelf and an unchanged note open without
/// asking the server, a change here refetches, and offline everything kept can
/// be read but not edited.

class _Server extends GraphQLRepository {
  _Server(TokenStorage storage)
      : super(
          Client(link: Link.function((request, [forward]) => const Stream<Response>.empty())),
          tokenStorage: storage,
          logger: GraphQLConsoleLogger(endpoint: 'https://example.invalid/graphql'),
        );

  /// Operation names asked, in order.
  final asked = <String>[];
  bool offline = false;
  String updatedAt = '2026-11-26T10:00:00Z';
  String title = 'تنفس یاخته‌ای';

  Map<String, dynamic> get _note => {
        'id': 'o1',
        'title': title,
        'subject': '', // no subject: the shelf shows the note itself, not a binder
        'cover': 'preset:stars',
        'coverURL': null,
        'blockCount': 1,
        'cardCount': 0,
        'updatedAt': updatedAt,
      };

  @override
  Future<Map<String, dynamic>> rawRequest({required String query, Map<String, dynamic> variables = const {}, bool requiresAuth = true}) async {
    final name = RegExp(r'(query|mutation) (\w+)').firstMatch(query)?.group(2) ?? '?';
    asked.add(name);
    if (offline) throw const SocketException('Failed host lookup');
    switch (name) {
      case 'MyNotes':
        return {'myNotes': <Object>[]};
      case 'OwnNotes':
        return {
          'ownNotes': [_note]
        };
      case 'OwnNote':
        return {
          'ownNote': {
            ..._note,
            'blocksJSON': jsonEncode([
              {'id': 'b1', 'type': 'p', 'text': 'متن جزوه'}
            ]),
          }
        };
      case 'SaveOwnNote':
        updatedAt = '2026-11-26T11:00:00Z';
        return {
          'saveOwnNote': {'id': 'o1', 'updatedAt': updatedAt}
        };
      case 'ReviewBox':
        return {
          'reviewBox': {
            'dueToday': 0,
            'total': 0,
            'levels': [0, 0, 0, 0, 0],
            'streakDays': 0,
            'reviewedToday': 0,
            'forecast': <int>[],
            'spread': 0,
            'spreadDays': 0,
            'notes': <Object>[],
          }
        };
    }
    throw GraphQLRawException('unexpected $name');
  }

  int count(String name) => asked.where((n) => n == name).length;
}

Object? _signedIn;

void main() {
  setUpAll(loadAppFonts);
  setUpAll(() => BoxArt.skipRise = true);

  late _Server server;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    server = _Server(await TokenStorage.create());
  });

  Future<void> openShelf(WidgetTester tester) async {
    // Signed in inside the test's own clock.
    if (!identical(_signedIn, server)) {
      _signedIn = server;
      NotesStore.instance.clear();
      NotesCache.instance.reset();
      NotesStore.instance.attach(NotesRepository(server), own: OwnNotesRepository(server));
    }
    tester.view.physicalSize = const Size(390 * 2, 1000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    // A new tree each time, like coming back to the tab.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(const MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: AppTabsShell(tabs: [NotesScreen()], titles: null))));
    await tester.pumpAndSettle();
  }

  testWidgets('the shelf opens from what is kept, without asking again', (tester) async {
    await openShelf(tester);
    expect(server.count('MyNotes'), 2);
    expect(server.count('OwnNotes'), 1);
    expect(find.text('تنفس یاخته‌ای'), findsWidgets);

    await openShelf(tester);
    expect(server.count('MyNotes'), 2);
    expect(server.count('OwnNotes'), 1);
    expect(find.text('تنفس یاخته‌ای'), findsWidgets);
  });

  testWidgets('an unchanged note opens without a request; a changed one asks', (tester) async {
    await openShelf(tester);
    await tester.tap(find.text('تنفس یاخته‌ای').last);
    await tester.pumpAndSettle();
    expect(server.count('OwnNote'), 1);
    expect(find.text('متن جزوه'), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator).last).pop();
    await tester.pumpAndSettle();

    // Same note, nothing changed: straight from the phone.
    await tester.tap(find.text('تنفس یاخته‌ای').last);
    await tester.pumpAndSettle();
    expect(server.count('OwnNote'), 1);
    expect(find.text('متن جزوه'), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator).last).pop();
    await tester.pumpAndSettle();

    // Written on another phone: the shelf (pulled to refresh) shows a newer
    // time, so the note is fetched again.
    server.updatedAt = '2026-11-26T12:00:00Z';
    await tester.fling(find.byType(Scrollable).first, const Offset(0, 400), 1200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('تنفس یاخته‌ای').last);
    await tester.pumpAndSettle();
    expect(server.count('OwnNote'), 2);
  });

  testWidgets('saving a note refetches the shelf list', (tester) async {
    await openShelf(tester);
    final repo = NotesStore.instance.own!;
    final note = await repo.open('o1');
    note.title = 'تنفس، نسخه دوم';
    await repo.save(note);
    // The note itself is kept as saved.
    expect(OwnNotesRepository.cached('o1')!.title, 'تنفس، نسخه دوم');
    expect(OwnNotesRepository.cached('o1')!.updatedAt, '2026-11-26T11:00:00Z');

    server.title = 'تنفس، نسخه دوم';
    await openShelf(tester);
    expect(server.count('OwnNotes'), 2);
    expect(server.count('MyNotes'), 2);
    expect(find.text('تنفس، نسخه دوم'), findsWidgets);
  });

  testWidgets('offline, kept notes open and stay editable', (tester) async {
    await openShelf(tester);
    await tester.tap(find.text('تنفس یاخته‌ای').last);
    await tester.pumpAndSettle();
    tester.state<NavigatorState>(find.byType(Navigator).last).pop();
    await tester.pumpAndSettle();

    server.offline = true;
    await tester.fling(find.byType(Scrollable).first, const Offset(0, 400), 1200);
    await tester.pumpAndSettle();
    expect(NotesStore.instance.offline, isTrue);
    expect(find.text('آفلاین؛ فقط خوندن'), findsOneWidget);
    expect(find.text('تنفس یاخته‌ای'), findsWidgets);

    // Writing a new note is held back.
    await tester.tap(find.text('جزوه جدید'));
    await tester.pump();
    expect(find.text('آفلاین هستید؛ فعلاً فقط می‌توانید جزوه‌هایتان را بخوانید.'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));

    // The kept note opens, and can still be edited: changes stay on the
    // phone until the connection is back.
    await tester.tap(find.text('تنفس یاخته‌ای').last);
    await tester.pumpAndSettle();
    expect(find.text('متن جزوه'), findsOneWidget);
    expect(find.bySemanticsLabel('ویرایش'), findsOneWidget);
    expect(find.byType(OwnNoteScreen), findsOneWidget);
  });
}


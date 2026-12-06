import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/notes/own/formula_sheet.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_note_screen.dart';
import 'package:simo_learn/presentation/widgets/math_text.dart';
import 'package:simo_learn/presentation/widgets/re_button.dart';

import '../tasks/support/app_fonts.dart';

class _NoRepo implements NotesRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Own implements OwnNotesRepository {
  @override
  Future<void> save(OwnNote note, {List<String> reset = const [], List<String> unbox = const []}) async {}

  @override
  Future<void> syncDrafts({Set<String> skip = const {}}) async {}

  @override
  Future<Map<String, OwnCardState>> cardStates(String id) async => {};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _shot(WidgetTester tester, String name) async {
  const dir = String.fromEnvironment('SHOT_DIR');
  if (dir.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(loadAppFonts);

  OwnNote note() => OwnNote(id: 'f1', title: 'حرکت‌شناسی', blocks: [
        OwnBlock(type: OwnBlockType.p, text: 'سرعت متوسط یعنی جابه‌جایی تقسیم بر زمان.'),
        OwnBlock(type: OwnBlockType.key, text: r'$v_{\mathrm{av}}=\frac{\Delta x}{\Delta t}$', sub: 'سرعت متوسط'),
        OwnBlock(type: OwnBlockType.key, text: ''),
      ]);

  Future<void> show(WidgetTester tester, OwnNote n, {required bool editing}) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    NotesStore.instance.attach(_NoRepo(), own: _Own());
    NotesStore.instance.set(const ReviewBox(dueToday: 0, total: 1, levels: [1, 0, 0, 0, 0], streakDays: 0, reviewedToday: 0, notes: []));
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => RepaintBoundary(child: child),
      home: OwnNoteScreen(noteId: n.id, initial: n, startEditing: editing),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('reading a note typesets its formula', (tester) async {
    await show(tester, note(), editing: false);
    expect(find.byType(MathText), findsWidgets);
    expect(find.textContaining(r'\frac'), findsNothing);
    await _shot(tester, 'formula-note-read');
  });

  testWidgets('the formula tool writes a formula into the block and the sheet reopens it', (tester) async {
    final handle = tester.ensureSemantics();
    final n = note();
    await show(tester, n, editing: true);
    await _shot(tester, 'formula-note-edit');
    // The empty formula block: focus its text, then the tool.
    final empty = find.byType(TextField).at(3);
    await tester.tap(empty);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.functions_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(FormulaSheet), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('کسر'));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('بعدی'));
    await tester.pump();
    final field = tester.widget<TextField>(find.descendant(of: find.byType(FormulaSheet), matching: find.byType(TextField)));
    field.controller!.value = const TextEditingValue(text: 'F = m * a', selection: TextSelection.collapsed(offset: 9));
    await tester.pump();
    await tester.tap(find.descendant(of: find.byType(FormulaSheet), matching: find.byType(ReButton)));
    await tester.pumpAndSettle();
    expect(find.byType(FormulaSheet), findsNothing);
    expect(n.blocks[2].text.replaceAll(' ', ''), r'$F=m\timesa$');
    await _shot(tester, 'formula-note-written');
    handle.dispose();
  });
}

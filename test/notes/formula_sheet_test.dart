import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/presentation/screens/notes/own/formula_sheet.dart';

import '../tasks/support/app_fonts.dart';

// Keep pictures with --dart-define=SHOT_DIR=<dir>.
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

Future<void> _open(WidgetTester tester, {String tex = '', void Function(FormulaEdit?)? done}) async {
  tester.view.physicalSize = const Size(390 * 2, 844 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    builder: (context, child) => RepaintBoundary(child: child),
    home: Builder(
      builder: (context) => Scaffold(
        backgroundColor: const Color(0xFFF5F5F9),
        body: Center(
          child: TextButton(
            onPressed: () async => done?.call(await showFormulaSheet(context, tex: tex)),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

String _source(WidgetTester tester) => tester.widget<TextField>(find.byType(TextField)).controller!.text;

Finder _t(String text) => find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText().replaceAll(RegExp(r"[‌-‏‪-‮]"), "") == text, description: text);

// The suggestion chip (a text widget), not the same letter drawn in the preview.
Finder _chip(String text) => find.byWidgetPredicate((w) => w is RichText && w.textAlign == TextAlign.right && w.text.toPlainText() == text);

Future<void> _key(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label));
  await tester.pump();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('structure keys write the source and the preview follows', (tester) async {
    final handle = tester.ensureSemantics();
    FormulaEdit? got;
    await _open(tester, done: (r) => got = r);
    expect(_source(tester), '');

    await _key(tester, 'کسر');
    expect(_source(tester), '▢/▢');
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.selection, const TextSelection(baseOffset: 0, extentOffset: 1));
    await tester.tap(_t('۷'));
    await tester.pump();
    expect(_source(tester), '7/▢');
    await _key(tester, 'بعدی');
    await _key(tester, 'بعدی');
    await tester.tap(_t('۳'));
    await tester.pump();
    expect(_source(tester), '7/3');
    await _shot(tester, 'formula-1-keys');

    await tester.tap(_t('بذارش تو جزوه'));
    await tester.pumpAndSettle();
    expect(got?.tex?.replaceAll(' ', ''), r'\frac{7}{3}');
    handle.dispose();
  });

  testWidgets('an empty slot blocks saving', (tester) async {
    final handle = tester.ensureSemantics();
    FormulaEdit? got;
    await _open(tester, done: (r) => got = r);
    await _key(tester, 'ریشه');
    expect(_source(tester), 'sqrt(▢)');
    await tester.tap(_t('بذارش تو جزوه'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(FormulaSheet), findsOneWidget);
    expect(got, isNull);
    await _key(tester, 'پاک');
    await _key(tester, 'پاک');
    expect(_source(tester), '');
    handle.dispose();
  });

  testWidgets('an existing formula opens as source and can be removed', (tester) async {
    FormulaEdit? got;
    var called = false;
    await _open(tester, tex: r'v_{\mathrm{av}}=\frac{\Delta x}{\Delta t}', done: (r) {
      got = r;
      called = true;
    });
    expect(_source(tester), 'v_av = Δx / Δt');
    await _shot(tester, 'formula-2-edit');
    await tester.tap(_t('پاک'));
    await tester.pumpAndSettle();
    expect(called, isTrue);
    expect(got?.tex, isNull);
  });

  testWidgets('the phone keyboard side suggests the Greek letter', (tester) async {
    await _open(tester, tex: r'\frac{a}{b}', done: (_) {});
    await tester.tap(find.byKey(const ValueKey('formula-letters')));
    await tester.pumpAndSettle();
    final c = tester.widget<TextField>(find.byType(TextField)).controller!;
    c.value = const TextEditingValue(text: 'a = 2 theta', selection: TextSelection.collapsed(offset: 11));
    await tester.pump();
    expect(_chip('theta'), findsOneWidget);
    await _shot(tester, 'formula-3-letters');
    await tester.tap(_chip('theta'));
    await tester.pump();
    expect(c.text, 'a = 2 θ');
  });
}

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/presentation/screens/notes/store_soon_screen.dart';

import '../tasks/support/app_fonts.dart';

/// The «coming soon» page that stands in for the store while it is built.
void main() {
  setUpAll(loadAppFonts);

  testWidgets('the store is closed for now and the page says what is coming', (tester) async {
    expect(kStoreOpen, isFalse);
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      builder: (_, child) => RepaintBoundary(child: child!),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StoreSoonScreen(animate: false))),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('فروشگاه به‌زودی باز می‌شود'), findsOneWidget);
    expect(find.text('جزوه‌های هوشمند'), findsOneWidget);

    const dir = String.fromEnvironment('SHOT_DIR');
    if (dir.isNotEmpty) {
      final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
      final bytes = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      });
      File('$dir/store-soon.png').writeAsBytesSync(bytes!);
    }

    await tester.tap(find.text('منتظر می‌مانم'));
    await tester.pumpAndSettle();
    expect(find.byType(StoreSoonScreen), findsNothing);
  });
}

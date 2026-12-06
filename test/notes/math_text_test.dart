import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/widgets/math_text.dart';

import '../tasks/support/app_fonts.dart';

// Run with --dart-define=SHOT_DIR=<dir> to keep a picture of the samples.
const _samples = [
  r'سرعت متوسط از رابطهٔ $v_{av} = \frac{\Delta x}{\Delta t}$ به دست می‌آید.',
  r'جابه‌جایی $\Delta x = x_2 - x_1 = 10 - (-6) = 16\,\mathrm{m}$ است.',
  r'اندازهٔ بردار $\vec{d} = 3\hat{i} - 4\hat{j}$ برابر $|\vec{d}| = \sqrt{3^2 + 4^2} = 5$ است.',
  r'از رابطهٔ مستقل از زمان $v^2 - v_0^2 = 2a\Delta x$ داریم $a = \frac{30^2 - 10^2}{2 \times 50} = 8\,\mathrm{m/s^2}$.',
  r'ارتفاع $h = \frac{1}{2}gt^2 = 5 \times 2.5^2$ و $\pi \approx 3$.',
  r'گزینهٔ $\frac{3\sqrt{2}}{4}$ درست است؛ $t = 2 + \sqrt{2}\,\mathrm{s}$.',
  r'فرمول نادرست $\frac{1$ به صورت متن دیده می‌شود.',
  r'چون $a > 0$ و $v < 0$ است، حرکت کندشونده است؛ $t_1 = 3\,\mathrm{s}$.',
  r'زمان سقوط از $5t_1^2 = 360(3.125 - t_1)$ به دست می‌آید، یعنی $t_1^2 + 72t_1 - 225 = 0$ و $(t_1 - 3)(t_1 + 75) = 0$؛ پس $t_1 = 3\,\mathrm{s}$.',
  r'فاصله برابر $\frac{v^2}{2g} = \frac{900}{20} = 45\,\mathrm{m} = \frac{1}{2} \times 10 \times 3^2 = 5 \times 9 = 45\,\mathrm{m}$ است.',
  r'اگر زمان واکنش $t_r$ و شتاب $a$ باشد: $60 = 20t_r + \frac{400}{2a}$ و $20 = 10t_r + \frac{100}{2a}$. رابطهٔ دوم را دو برابر می‌کنیم: $40 = 20t_r + \frac{200}{2a}$. با کم کردن، $\frac{200}{2a} = 20$ و $a = 5\,\mathrm{m/s^2}$؛ سپس $t_r = \frac{20 - 10}{10} = 1\,\mathrm{s}$.',
  r'محیط $2 \times 3 \times 30 = 180\,\mathrm{m}$ است و دونده در ۱۰ ثانیه ۶۰ متر، یعنی یک‌سوم دایره، می‌دود؛ زاویهٔ مرکزی $120^{\circ}$ است. وتر این کمان $2R\sin 60^{\circ} = 30\sqrt{3}\,\mathrm{m}$ است و سرعت متوسط $\frac{30\sqrt{3}}{10} = 3\sqrt{3}\,\mathrm{m/s}$. عدد ۶ تندی متوسط است.',
];

void main() {
  setUpAll(loadAppFonts);

  test('splitMath follows the server rules', () {
    final parts = splitMath(r'قیمت \$۵ و $x^2$ و $ تنها');
    expect(parts.map((p) => '${p.math}:${p.text}').toList(), [r'false:قیمت $۵ و ', 'true:x^2', r'false: و $ تنها']);
    expect(MathText.hasMath('بدون فرمول'), isFalse);
    expect(MathText.hasMath(r'$\frac{a}{b}$'), isTrue);
  });

  test('digits become Persian and bad TeX gives null', () {
    expect(parseMath(r'2.5 + \frac{1}{2}'), isNotNull);
    expect(parseMath(r'\frac{1'), isNull);
  });


  test('plainMath turns formulas into plain text for search', () {
    expect(plainMath(r'سرعت $v_{av} = \frac{\Delta x}{\Delta t}$ است'), 'سرعت v_av = Δx/Δt است');
    expect(plainMath(r'$\sqrt{8^2 + 6^2} = 10\,\mathrm{m}$'), '√(8² + 6²) = 10 m');
    expect(plainMath(r'$\vec{d} = 3\hat{i} - 4\hat{j}$'), 'd = 3î − 4ĵ');
    expect(plainMath('بدون فرمول'), 'بدون فرمول');
  });

  testWidgets('formulas are typeset inside Persian text', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 1500 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: RepaintBoundary(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: Colors.white,
            body: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [for (final s in _samples) Padding(padding: const EdgeInsets.only(bottom: 14), child: NText(s, size: 15, weight: 700, height: 1.9))],
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(MathText), findsNWidgets(_samples.length));
    // Right to left: in «چون $a > 0$ و $v < 0$ …» the first formula is to the
    // right of the second, and inside a formula its parts run left to right.
    final row = find.byType(MathText).at(7);
    final parts = find.descendant(of: row, matching: find.byType(Math));
    final first = tester.getTopLeft(parts.at(0)).dx, second = tester.getTopLeft(parts.at(1)).dx;
    expect(first, isNot(second));
    const dir = String.fromEnvironment('SHOT_DIR');
    if (dir.isEmpty) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    File('$dir/math-text.png').writeAsBytesSync(bytes!);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/features/notes/formula_source.dart';
import 'package:simo_learn/presentation/widgets/math_text.dart';

String tex(String s) => FormulaSource.toTex(s).replaceAll(' ', '');

void main() {
  test('fractions take the run beside the slash', () {
    expect(tex('v_av = dv / dt'), r'v_{\mathrm{av}}=\frac{dv}{dt}');
    expect(tex('a_av = Δv / Δt'), r'a_{\mathrm{av}}=\frac{\Deltav}{\Deltat}');
    expect(tex('(a+b)/(c)'), r'\frac{a+b}{c}');
    expect(tex('x = 1/2 a t^2'), r'x=\frac{1}{2}at^{2}');
    expect(tex('v^2/2g'), r'\frac{v^{2}}{2g}');
    expect(tex('a/b/c'), r'\frac{\frac{a}{b}}{c}');
  });

  test('scripts', () {
    expect(tex('x_0 + v_0t'), r'x_{0}+v_{0}t');
    expect(tex('v^2 - v_0^2 = 2aΔx'), r'v^{2}-v_{0}^{2}=2a\Deltax');
    expect(tex('x^-1'), r'x^{-1}');
    expect(tex('x_(ab)'), r'x_{ab}');
    expect(tex('t_1^2'), r't_{1}^{2}');
  });

  test('roots, vectors, names', () {
    expect(tex('sqrt(a^2 + b^2)'), r'\sqrt{a^{2}+b^{2}}');
    expect(tex('√x'), r'\sqrt{x}');
    expect(tex('vec(v)'), r'\vec{v}');
    expect(tex('delta x'), r'\Deltax');
    expect(tex('2 pi r'), r'2\pir');
    expect(tex('F = m * a'), r'F=m\timesa');
    expect(tex('120°'), r'120^{\circ}');
    expect(tex('a <= b'), r'a\leb');
    expect(tex('۲٫۵ × ۳'), r'2.5\times3');
    expect(tex('"m/s"'), r'\mathrm{m/s}');
  });

  test('slots', () {
    expect(FormulaSource.toTex('a / ▢', previewSlots: true), contains('square'));
    expect(FormulaSource.hasSlot('▢^2'), isTrue);
    expect(tex('▢/▢'), r'\frac{}{}');
  });

  test('TeX passes through', () {
    expect(tex(r'\frac{a}{b}'), r'\frac{a}{b}');
    expect(tex(r'x = 3\,\mathrm{m}'), r'x=3\,\mathrm{m}');
  });

  test('every converted formula parses', () {
    for (final s in ['v_av = dv / dt', 'sqrt(a^2+b^2)', '(a+b)/(c d)', 'x = 1/2 a t^2', 'a_(i j)', 'sin(theta)', 'abs(x)', 'a/', '/b', '(a', 'sqrt', '^2', 'ضریب = ۲']) {
      expect(parseMath(FormulaSource.toTex(s, previewSlots: true)), isNotNull, reason: '$s -> ${FormulaSource.toTex(s, previewSlots: true)}');
    }
  });

  test('a saved formula opens again as source', () {
    for (final t in [
      r'v_{\mathrm{av}}=\frac{\Delta x}{\Delta t}',
      r'x=x_0+v_0t+\frac{1}{2}at^2',
      r'v^2-v_0^2=2a\Delta x',
      r'\vec{a}_{\mathrm{av}}=\frac{\Delta\vec{v}}{\Delta t}',
      r'a=\frac{30^2-10^2}{2\times50}',
      r'\sqrt{3^2+4^2}=5',
      r'h=\frac{1}{2}gt_1^2',
      r'F=\frac{kq_1q_2}{r^2}',
    ]) {
      final src = FormulaSource.fromTex(t);
      String flat(String x) => x.replaceAll(RegExp(r'[ {}]'), ''); expect(flat(FormulaSource.toTex(src)), flat(t), reason: '$t -> $src');
    }
  });
}

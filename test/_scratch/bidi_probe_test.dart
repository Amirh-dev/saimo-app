import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('placeholder order, two formulas', (tester) async {
    String c(int x) => String.fromCharCode(x);
    final modes = {'plain': [0x200C, 0x200C], 'lri': [0x2066, 0x2069], 'lro': [0x202D, 0x202C], 'lre': [0x202A, 0x202C]};
    for (final sep in ['zwsp', 'none', 'wj']) {
      for (final m in modes.entries) {
        final keys = List.generate(3, (i) => GlobalKey());
        List<InlineSpan> f(List<GlobalKey> ks) => [
              TextSpan(text: c(m.value[0])),
              for (var i = 0; i < ks.length; i++) ...[
                if (i > 0 && sep == 'zwsp') TextSpan(text: c(0x200b)),
                if (i > 0 && sep == 'wj') TextSpan(text: c(0x2060)),
                WidgetSpan(child: SizedBox(key: ks[i], width: 20, height: 10)),
              ],
              TextSpan(text: c(m.value[1])),
            ];
        await tester.pumpWidget(MaterialApp(
            home: Directionality(
                textDirection: TextDirection.rtl,
                child: Center(
                    child: Text.rich(TextSpan(children: [const TextSpan(text: 'ارتفاع '), ...f(keys.sublist(0, 1)), const TextSpan(text: ' و '), ...f(keys.sublist(1, 2)), const TextSpan(text: ' تا '), ...f(keys.sublist(2)), const TextSpan(text: '.')]),
                        textDirection: TextDirection.rtl)))));
        final xs = keys.map((k) => tester.getTopLeft(find.byKey(k)).dx.round()).toList();
        final ok = xs[0] > xs[1] && xs[1] > xs[2];
        // ignore: avoid_print
        print('$sep ${m.key}: $xs ${ok ? "OK" : "WRONG"}');
      }
    }
  });
}

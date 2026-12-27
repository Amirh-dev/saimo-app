import 'package:flutter_test/flutter_test.dart';
import 'package:simo_learn/presentation/screens/notes/lesson/lesson_url.dart';
import 'package:simo_learn/utils/theme_color.dart';

void main() {
  final was = ThemeColor.isDark;
  tearDown(() => ThemeColor.isDark = was);

  test('a lesson opens at night with #night, by day untouched', () {
    const url = 'https://x.test/lesson/a?t=1&s=2';
    ThemeColor.isDark = false;
    expect(lessonUrl(url), url);
    ThemeColor.isDark = true;
    expect(lessonUrl(url), '$url#night');
    expect(lessonUrl('$url#night'), '$url#night');
  });
}

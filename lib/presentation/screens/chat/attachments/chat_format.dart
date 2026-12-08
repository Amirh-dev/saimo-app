/// Persian digits and labels for chat attachments.
String faDigits(Object value) =>
    value.toString().replaceAllMapped(RegExp(r'\d'), (m) => '۰۱۲۳۴۵۶۷۸۹'[int.parse(m[0]!)]);

/// «۰:۴۲» or «۱:۰۵:۰۳».
String voiceTimeLabel(Duration d) {
  final s = d.inSeconds.clamp(0, 99 * 3600);
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
  final two = sec.toString().padLeft(2, '0');
  return faDigits(h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$two' : '$m:$two');
}

/// «۸۴۰ کیلوبایت»، «۱٫۲ مگابایت». The Persian decimal mark is «٫».
String fileSizeLabel(int bytes) {
  if (bytes < 1024) return '${faDigits(bytes)} بایت';
  if (bytes < 1024 * 1024) return '${faDigits((bytes / 1024).round())} کیلوبایت';
  final mb = bytes / (1024 * 1024);
  final text = mb >= 10 ? mb.round().toString() : mb.toStringAsFixed(1).replaceAll('.0', '');
  return '${faDigits(text).replaceAll('.', '٫')} مگابایت';
}

/// «۱×»، «۱٫۵×»، «۲×».
String speedLabel(double speed) {
  final text = speed == speed.roundToDouble() ? speed.toInt().toString() : speed.toString();
  return '${faDigits(text).replaceAll('.', '٫')}×';
}

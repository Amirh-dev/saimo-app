// How many cards a student may make through «کارت تازه» without premium:
// 50 question cards, 50 blank cards and 5 picture cards. The server holds
// the numbers and refuses more; the app asks first so nothing half-made
// lands in the box. Bought cards and own-note cards don't count.

/// One kind's use. [limit] null: as many as the student likes (premium, or
/// premium not switched on).
class FreeCardLimit {
  const FreeCardLimit({required this.used, this.limit});
  final int used;
  final int? limit;

  /// Cards still free to make; null without a limit.
  int? get left => limit == null ? null : (limit! - used).clamp(0, limit!);

  FreeCardLimit plus(int n) => FreeCardLimit(used: (used + n).clamp(0, 1 << 30), limit: limit);
}

/// The server's error when a card would pass the limit.
bool isFreeCardLimitError(Object error) => error.toString().contains('free card limit reached');

/// The server's error when a note would keep more voices or pictures than
/// the student may (10 each without premium, across all own notes).
bool isFreeMediaLimitError(Object error) => error.toString().contains('free media limit reached');

/// Voices and pictures in own notes, as the server counts them, and
/// [block]: every block other than a heading or plain text (20 without
/// premium; a voice or picture counts there too).
enum OwnMediaKind {
  voice('voice', 'ویس'),
  image('image', 'عکس'),
  block('block', 'بلاک');

  const OwnMediaKind(this.serverKind, this.label);
  final String serverKind;
  final String label;
}

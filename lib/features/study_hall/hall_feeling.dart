import 'package:simo_learn/features/study_hall/hall_feelings.dart';

/// How the student feels today («مود روز», Dec 2026): Mochi wears it as its
/// face until the hall day ends, also while the timer runs, and everybody in
/// the hall sees it. Free for all. Saved inside the character
/// (HallMochi.feeling and feelingDay), so the server needs nothing new and
/// yesterday's feeling is simply not drawn.
class HallFeeling {
  const HallFeeling(this.id, this.name, this.line, this.top, this.bottom,
      {required this.eyes, required this.cheeks, required this.mouth, this.ownBrows = false});
  final String id;
  final String name;

  /// What Mochi says once it is picked.
  final String line;

  /// The tile's colours in the sheet.
  final int top, bottom;

  /// SVG in Mochi's 200×200 box, in place of its own eyes, cheeks and mouth.
  final String eyes, cheeks, mouth;

  /// Draws its own brows, so the brow add-on is left out.
  final bool ownBrows;
}

/// The mood called [id], or null (also for one from a newer app).
HallFeeling? hallFeeling(String id) {
  for (final f in hallFeelings) {
    if (f.id == id) return f;
  }
  return null;
}

/// The hall day of [now], yyyy-mm-dd; it starts at 05:00 Tehran.
String hallDayKey(DateTime now) =>
    now.toUtc().add(const Duration(hours: 3, minutes: 30) - const Duration(hours: 5)).toIso8601String().substring(0, 10);

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/notes/reading_spots.dart';

/// Where the student stopped reading stays on the phone across launches.
void main() {
  test('the note read last and each note\'s block survive a restart', () async {
    SharedPreferences.setMockInitialValues({});
    final spots = ReadingSpots.instance..reset();
    await spots.load();
    spots.opened('n1');
    spots.setSpot('n1', 'b7');
    spots.setSpot('n2', 'b2');
    // Back at the top of n2: nothing to remember there.
    spots.setSpot('n2', null);

    spots.reset();
    expect(spots.lastNote.value, isNull);
    await spots.load();
    expect(spots.lastNote.value, 'n1');
    expect(spots.spot('n1'), 'b7');
    expect(spots.spot('n2'), isNull);
  });
}

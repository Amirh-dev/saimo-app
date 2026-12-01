import 'dart:convert';
import 'dart:io';

/// The fish kinds the server sends (a copy of simo-backend's hall_fish.json).
final List<dynamic> fishKindsJson = jsonDecode(File('test/study_hall/fixtures/hall_fish.json').readAsStringSync()) as List;

/// A hallAquarium answer. Kinds open like on the server: the first, and each
/// one whose previous kind is in [fish].
Map<String, dynamic> aquariumJson({
  String? current = 'betta',
  int day = 5,
  bool fedToday = true,
  int todaySeconds = 4 * 3600 + 10 * 60,
  int goalSeconds = 2 * 3600,
  int reserve = 1,
  int lastChange = 0,
  String countedUntil = '2026-11-26T01:30:00Z',
  List<Map<String, dynamic>>? fish,
}) =>
    _withUnlocked({
      'kinds': fishKindsJson,
      'current': current,
      'day': day,
      'fedToday': fedToday,
      'goalSeconds': goalSeconds,
      'todaySeconds': todaySeconds,
      'reserve': reserve,
      'lastChange': lastChange,
      'countedUntil': countedUntil,
      'fish': fish ??
          [
            {'id': 'f1', 'kind': 'goldfish', 'name': 'نارنجی', 'completedAt': '2026-10-20T01:30:00Z'},
            {'id': 'f2', 'kind': 'clown', 'name': '', 'completedAt': '2026-11-19T01:30:00Z'},
            {'id': 'f3', 'kind': 'puffer', 'name': '', 'completedAt': '2026-11-25T01:30:00Z'},
          ],
    });

Map<String, dynamic> _withUnlocked(Map<String, dynamic> aq) {
  final owned = {for (final f in aq['fish'] as List) (f as Map)['kind']};
  final kinds = aq['kinds'] as List;
  return {
    ...aq,
    'kinds': [
      for (var i = 0; i < kinds.length; i++) {...(kinds[i] as Map<String, dynamic>), 'unlocked': i == 0 || owned.contains((kinds[i - 1] as Map)['id'])},
    ],
  };
}
